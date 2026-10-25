# VPC identifier for services and security groups that consume this module.
output "vpc_id" {
  description = "ID of the application VPC."
  value       = aws_vpc.this.id
}

# AZ names selected for the subnet layout.
output "availability_zones" {
  description = "Availability Zones used by the network."
  value       = local.availability_zones
}

# Public subnet IDs for internet-facing load balancers and NAT gateways.
output "public_subnet_ids" {
  description = "Public subnet IDs for internet-facing load balancers."
  value       = [for index in range(var.availability_zone_count) : aws_subnet.public[tostring(index)].id]
}

# Private subnet IDs for ECS tasks with same-AZ NAT routing.
output "private_subnet_ids" {
  description = "Private application subnet IDs routed through same-AZ NAT gateways."
  value       = [for index in range(var.availability_zone_count) : aws_subnet.private[tostring(index)].id]
}

# Isolated subnet IDs for RDS subnet groups.
output "database_subnet_ids" {
  description = "Isolated database subnet IDs with no internet default route."
  value       = [for index in range(var.availability_zone_count) : aws_subnet.database[tostring(index)].id]
}

# Per-AZ NAT identifiers, useful for outputs and operational inspection.
output "nat_gateway_ids" {
  description = "NAT Gateway IDs, one in each public subnet/AZ."
  value       = [for index in range(var.availability_zone_count) : aws_nat_gateway.this[tostring(index)].id]
}
