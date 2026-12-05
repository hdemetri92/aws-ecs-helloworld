# Shared root owns resources consumed across application deployments.
terraform {
  required_version = ">= 1.10.0"

  backend "s3" {}

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

# Primary region for shared S3, DNS, and regional certificate resources.
provider "aws" {
  region = var.aws_region
}

# CloudFront viewer certificates are required to live in us-east-1.
provider "aws" {
  alias  = "us_east_1"
  region = "us-east-1"
}

# Shared immutable image registry used by production deployments.
resource "aws_ecr_repository" "app" {
  name                 = var.ecr_repository_name
  image_tag_mutability = "IMMUTABLE"

  image_scanning_configuration {
    scan_on_push = true
  }

  encryption_configuration {
    encryption_type = "AES256"
  }

  tags = {
    Name        = var.ecr_repository_name
    Environment = "shared"
  }
}

# Retain a bounded set of commit-tagged images to control registry storage.
resource "aws_ecr_lifecycle_policy" "app" {
  repository = aws_ecr_repository.app.name

  policy = jsonencode({
    rules = [{
      rulePriority = 1
      description  = "Retain the most recent 30 release images"
      selection = {
        tagStatus     = "tagged"
        tagPrefixList = ["sha-"]
        countType     = "imageCountMoreThan"
        countNumber   = 30
      }
      action = {
        type = "expire"
      }
    }]
  })
}

# Keep frontend objects in a private bucket; CloudFront reads through OAC.
resource "aws_s3_bucket" "frontend" {
  bucket_prefix = "${var.project_name}-frontend-"

  lifecycle {
    prevent_destroy = true
  }

  tags = {
    Name        = "${var.project_name}-frontend"
    Environment = "shared"
    Purpose     = "CloudFront frontend origin"
  }
}

# Retain prior frontend object versions so accidental overwrites can be recovered.
resource "aws_s3_bucket_versioning" "frontend" {
  bucket = aws_s3_bucket.frontend.id

  versioning_configuration {
    status = "Enabled"
  }
}

# Expire old frontend versions and incomplete uploads to bound storage costs.
resource "aws_s3_bucket_lifecycle_configuration" "frontend" {
  bucket = aws_s3_bucket.frontend.id

  rule {
    id     = "expire-old-frontend-versions"
    status = "Enabled"

    filter {}

    noncurrent_version_expiration {
      noncurrent_days = 90
    }

    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }
}

# Encrypt frontend objects at rest using S3-managed keys.
resource "aws_s3_bucket_server_side_encryption_configuration" "frontend" {
  bucket = aws_s3_bucket.frontend.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# Prevent public access; CloudFront receives access through an OAC policy.
resource "aws_s3_bucket_public_access_block" "frontend" {
  bucket                  = aws_s3_bucket.frontend.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Create the hosted zone only when requested; registrar delegation is separate.
resource "aws_route53_zone" "main" {
  count = var.create_route53_zone && var.domain_name != "" ? 1 : 0

  name = var.domain_name

  tags = {
    Name        = var.domain_name
    Environment = "shared"
  }
}

# Reuse an existing zone if supplied, otherwise use the newly created zone.
locals {
  route53_zone_id    = var.route53_zone_id != "" ? var.route53_zone_id : try(aws_route53_zone.main[0].zone_id, "")
  domain_enabled     = var.domain_name != "" && (var.route53_zone_id != "" || var.create_route53_zone)
  cloudfront_enabled = local.domain_enabled && var.enable_cloudfront
}

# Request a wildcard certificate for CloudFront in its required region.
resource "aws_acm_certificate" "cloudfront" {
  provider = aws.us_east_1
  count    = local.cloudfront_enabled ? 1 : 0

  domain_name               = var.domain_name
  subject_alternative_names = ["*.${var.domain_name}"]
  validation_method         = "DNS"

  # Keep the old certificate valid while Terraform replaces it.
  lifecycle {
    create_before_destroy = true
  }

  tags = {
    Name        = "${var.domain_name}-cloudfront"
    Environment = "shared"
  }
}

# Request the matching certificate in the ALB's regional AWS region.
resource "aws_acm_certificate" "alb" {
  count = local.domain_enabled ? 1 : 0

  domain_name               = var.domain_name
  subject_alternative_names = ["*.${var.domain_name}"]
  validation_method         = "DNS"

  lifecycle {
    create_before_destroy = true
  }

  tags = {
    Name        = "${var.domain_name}-alb"
    Environment = "shared"
  }
}

# Use CloudFront validation options when enabled; otherwise validate the ALB certificate.
locals {
  certificate_validation_options = local.domain_enabled ? {
    (var.domain_name) = one([
      for option in(
        local.cloudfront_enabled
        ? aws_acm_certificate.cloudfront[0].domain_validation_options
        : aws_acm_certificate.alb[0].domain_validation_options
      ) :
      option if option.domain_name == var.domain_name
    ])
  } : {}
}

# Publish DNS records that prove control of the certificate domain names.
resource "aws_route53_record" "certificate_validation" {
  for_each = local.certificate_validation_options

  zone_id         = local.route53_zone_id
  name            = each.value.resource_record_name
  type            = each.value.resource_record_type
  records         = [each.value.resource_record_value]
  ttl             = 60
  allow_overwrite = true
}

# Wait for Route 53 validation before exposing the CloudFront certificate ARN.
resource "aws_acm_certificate_validation" "cloudfront" {
  provider = aws.us_east_1
  count    = local.cloudfront_enabled ? 1 : 0

  certificate_arn         = aws_acm_certificate.cloudfront[0].arn
  validation_record_fqdns = [for record in aws_route53_record.certificate_validation : record.fqdn]
}

# Validate the regional certificate before production attaches it to the ALB.
resource "aws_acm_certificate_validation" "alb" {
  count = local.domain_enabled ? 1 : 0

  certificate_arn         = aws_acm_certificate.alb[0].arn
  validation_record_fqdns = [for record in aws_route53_record.certificate_validation : record.fqdn]
}
