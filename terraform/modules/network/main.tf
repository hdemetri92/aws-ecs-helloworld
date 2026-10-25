# Discover regional AZs so the module can distribute subnet tiers across them.
data "aws_availability_zones" "available" {
  state = "available"
}

# Give each selected AZ a stable numeric subnet index for CIDR derivation.
locals {
  availability_zones = slice(data.aws_availability_zones.available.names, 0, var.availability_zone_count)
  subnet_indexes = {
    for index, zone in local.availability_zones : tostring(index) => {
      availability_zone = zone
      index             = index
    }
  }
}

# Create the isolated address space shared by all subnet tiers.
resource "aws_vpc" "this" {
  cidr_block           = var.vpc_cidr
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = {
    Name = "${var.name}-vpc"
  }
}

# Attach an internet gateway for public-subnet ingress and NAT egress.
resource "aws_internet_gateway" "this" {
  vpc_id = aws_vpc.this.id

  tags = {
    Name = "${var.name}-igw"
  }
}

# Place public load balancers and NAT gateways in one public subnet per AZ.
resource "aws_subnet" "public" {
  for_each = local.subnet_indexes

  vpc_id                  = aws_vpc.this.id
  cidr_block              = cidrsubnet(var.vpc_cidr, 8, each.value.index + 1)
  availability_zone       = each.value.availability_zone
  map_public_ip_on_launch = true

  tags = {
    Name = "${var.name}-public-${each.value.availability_zone}"
    Tier = "public"
  }
}

# Run ECS tasks without public IPs; their default route exits through same-AZ NAT.
resource "aws_subnet" "private" {
  for_each = local.subnet_indexes

  vpc_id                  = aws_vpc.this.id
  cidr_block              = cidrsubnet(var.vpc_cidr, 8, each.value.index + 10)
  availability_zone       = each.value.availability_zone
  map_public_ip_on_launch = false

  tags = {
    Name = "${var.name}-private-${each.value.availability_zone}"
    Tier = "application"
  }
}

# Reserve separate isolated subnets for RDS network interfaces.
resource "aws_subnet" "database" {
  for_each = local.subnet_indexes

  vpc_id                  = aws_vpc.this.id
  cidr_block              = cidrsubnet(var.vpc_cidr, 8, each.value.index + 20)
  availability_zone       = each.value.availability_zone
  map_public_ip_on_launch = false

  tags = {
    Name = "${var.name}-database-${each.value.availability_zone}"
    Tier = "database"
  }
}

# Public subnet default route sends internet-bound traffic to the IGW.
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.this.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.this.id
  }

  tags = {
    Name = "${var.name}-public"
  }
}

# Associate every public subnet with its internet-facing route table.
resource "aws_route_table_association" "public" {
  for_each = aws_subnet.public

  subnet_id      = each.value.id
  route_table_id = aws_route_table.public.id
}

# Allocate one stable public IPv4 address for each per-AZ NAT gateway.
resource "aws_eip" "nat" {
  for_each = aws_subnet.public

  domain = "vpc"

  depends_on = [
    aws_internet_gateway.this,
    aws_route_table_association.public,
  ]

  tags = {
    Name = "${var.name}-nat-${each.value.availability_zone}"
  }
}

# NAT gateways live in public subnets and provide outbound-only private egress.
resource "aws_nat_gateway" "this" {
  for_each = aws_subnet.public

  allocation_id = aws_eip.nat[each.key].id
  subnet_id     = each.value.id

  depends_on = [aws_internet_gateway.this]

  tags = {
    Name = "${var.name}-nat-${each.value.availability_zone}"
  }
}

# Create an independent private route table for each AZ's same-AZ NAT path.
resource "aws_route_table" "private" {
  for_each = local.subnet_indexes

  vpc_id = aws_vpc.this.id

  tags = {
    Name = "${var.name}-private-${each.key}"
  }
}

# Route private subnet internet-bound traffic through the NAT in the same AZ.
resource "aws_route" "private_default" {
  for_each = local.subnet_indexes

  route_table_id         = aws_route_table.private[each.key].id
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id         = aws_nat_gateway.this[each.key].id
  depends_on             = [aws_route_table_association.public]
}

# Associate application subnets with their matching AZ-specific route tables.
resource "aws_route_table_association" "private" {
  for_each = aws_subnet.private

  subnet_id      = each.value.id
  route_table_id = aws_route_table.private[each.key].id

  depends_on = [aws_route.private_default]
}

# Database subnets intentionally have no default internet route.
resource "aws_route_table" "database" {
  vpc_id = aws_vpc.this.id

  tags = {
    Name = "${var.name}-database"
    Tier = "isolated"
  }
}

# Attach all isolated database subnets to the no-internet route table.
resource "aws_route_table_association" "database" {
  for_each = aws_subnet.database

  subnet_id      = each.value.id
  route_table_id = aws_route_table.database.id
}
