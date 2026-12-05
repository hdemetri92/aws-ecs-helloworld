# Production root uses isolated remote state and shared Terraform modules.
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

# Application resources deploy to this AWS region.
provider "aws" {
  region = var.aws_region
}

# Read IDs and optional domain settings managed in the separate shared state.
data "terraform_remote_state" "shared" {
  backend = "s3"

  config = {
    bucket = var.terraform_state_bucket
    key    = var.shared_state_key
    region = var.aws_region
  }
}

# Normalize shared-state values for conditional DNS and CloudFront resources.
locals {
  cloudfront_enabled = data.terraform_remote_state.shared.outputs.cloudfront_enabled
  domain_name        = data.terraform_remote_state.shared.outputs.domain_name
  zone_id            = data.terraform_remote_state.shared.outputs.route53_zone_id
  domain_enabled     = local.domain_name != "" && local.zone_id != ""
  alb_https_enabled  = local.domain_enabled
}

# Provision public, private, and isolated subnet tiers with per-AZ NAT.
module "network" {
  source = "../modules/network"

  name                    = var.name
  vpc_cidr                = var.vpc_cidr
  availability_zone_count = var.availability_zone_count
}

# Run the stateless HTTP service privately behind the public load balancer.
module "service" {
  source = "../modules/ecs-service"

  # Ensure private route tables and NAT routes are ready before ECS creation.
  depends_on = [module.network]

  name                    = var.name
  aws_region              = var.aws_region
  vpc_id                  = module.network.vpc_id
  public_subnet_ids       = module.network.public_subnet_ids
  private_subnet_ids      = module.network.private_subnet_ids
  ecr_repository_url      = data.terraform_remote_state.shared.outputs.ecr_repository_url
  image_tag               = var.image_tag
  desired_count           = var.desired_count
  max_task_count          = var.max_task_count
  task_cpu                = var.task_cpu
  task_memory             = var.task_memory
  cloudfront_enabled      = local.cloudfront_enabled
  alb_https_enabled       = local.alb_https_enabled
  alb_certificate_arn     = data.terraform_remote_state.shared.outputs.alb_certificate_arn
  alb_deletion_protection = var.alb_deletion_protection
}

# Add PostgreSQL only when explicitly enabled; it remains in isolated subnets.
module "database" {
  count  = var.enable_database ? 1 : 0
  source = "../modules/database"

  name                = var.name
  vpc_id              = module.network.vpc_id
  database_subnet_ids = module.network.database_subnet_ids
  application_sg_id   = module.service.application_sg_id
  database_name       = var.database_name
  instance_class      = var.database_instance_class
  multi_az            = var.database_multi_az
  deletion_protection = var.database_deletion_protection
}

# Disable caching for dynamic app/API responses.
data "aws_cloudfront_cache_policy" "disabled" {
  name = "Managed-CachingDisabled"
}

# Use AWS's optimized cache policy for static frontend files.
data "aws_cloudfront_cache_policy" "optimized" {
  name = "Managed-CachingOptimized"
}

# Forward viewer headers/cookies/query strings to the dynamic app origin.
data "aws_cloudfront_origin_request_policy" "all_viewer_except_host" {
  name = "Managed-AllViewerExceptHostHeader"
}

# Add AWS-managed browser security headers to frontend and API responses.
data "aws_cloudfront_response_headers_policy" "security" {
  name = "Managed-SecurityHeadersPolicy"
}

# Sign CloudFront requests to the private shared S3 frontend bucket using OAC.
resource "aws_cloudfront_origin_access_control" "frontend" {
  count = local.cloudfront_enabled ? 1 : 0

  name                              = "${var.name}-frontend-oac"
  description                       = "CloudFront access to the private frontend bucket"
  origin_access_control_origin_type = "s3"
  signing_behavior                  = "always"
  signing_protocol                  = "sigv4"
}

# Distribute the static frontend and API over HTTPS when a domain is configured.
resource "aws_cloudfront_distribution" "app" {
  count = local.cloudfront_enabled ? 1 : 0

  enabled         = true
  is_ipv6_enabled = true
  comment         = "${var.name} production application"
  aliases = [
    local.domain_name,
    "www.${local.domain_name}",
    "app.${local.domain_name}",
    "${var.production_subdomain}.${local.domain_name}",
  ]
  price_class         = var.cloudfront_price_class
  default_root_object = "index.html"

  # Serve the frontend from a private S3 origin.
  origin {
    domain_name              = data.terraform_remote_state.shared.outputs.frontend_bucket_regional_domain_name
    origin_id                = "frontend-origin"
    origin_access_control_id = aws_cloudfront_origin_access_control.frontend[0].id

    s3_origin_config {
      origin_access_identity = ""
    }
  }

  # Use a controlled Route 53 origin name so the ALB certificate can match TLS.
  origin {
    domain_name = "origin.${local.domain_name}"
    origin_id   = "alb-origin"

    custom_origin_config {
      http_port                = 80
      https_port               = 443
      origin_protocol_policy   = "https-only"
      origin_ssl_protocols     = ["TLSv1.2"]
      origin_read_timeout      = 60
      origin_keepalive_timeout = 60
    }
  }

  # Cache the static HTML and CSS files at CloudFront edge locations.
  default_cache_behavior {
    target_origin_id           = "frontend-origin"
    viewer_protocol_policy     = "redirect-to-https"
    allowed_methods            = ["GET", "HEAD", "OPTIONS"]
    cached_methods             = ["GET", "HEAD"]
    cache_policy_id            = data.aws_cloudfront_cache_policy.optimized.id
    response_headers_policy_id = data.aws_cloudfront_response_headers_policy.security.id
    compress                   = true
  }

  # Send API calls to the ALB and never cache dynamic application responses.
  ordered_cache_behavior {
    path_pattern               = "/api/*"
    target_origin_id           = "alb-origin"
    viewer_protocol_policy     = "redirect-to-https"
    allowed_methods            = ["DELETE", "GET", "HEAD", "OPTIONS", "PATCH", "POST", "PUT"]
    cached_methods             = ["GET", "HEAD"]
    cache_policy_id            = data.aws_cloudfront_cache_policy.disabled.id
    origin_request_policy_id   = data.aws_cloudfront_origin_request_policy.all_viewer_except_host.id
    response_headers_policy_id = data.aws_cloudfront_response_headers_policy.security.id
    compress                   = true
  }

  # Send ALB health probes through the load balancer, not to S3.
  ordered_cache_behavior {
    path_pattern               = "/health"
    target_origin_id           = "alb-origin"
    viewer_protocol_policy     = "redirect-to-https"
    allowed_methods            = ["GET", "HEAD", "OPTIONS"]
    cached_methods             = ["GET", "HEAD"]
    cache_policy_id            = data.aws_cloudfront_cache_policy.disabled.id
    origin_request_policy_id   = data.aws_cloudfront_origin_request_policy.all_viewer_except_host.id
    response_headers_policy_id = data.aws_cloudfront_response_headers_policy.security.id
    compress                   = true
  }

  restrictions {
    geo_restriction {
      restriction_type = "none"
    }
  }

  # CloudFront viewer certificates must be provisioned in us-east-1.
  viewer_certificate {
    acm_certificate_arn      = data.terraform_remote_state.shared.outputs.cloudfront_certificate_arn
    ssl_support_method       = "sni-only"
    minimum_protocol_version = "TLSv1.2_2021"
  }

  depends_on = [
    aws_route53_record.origin,
    module.service,
  ]

  tags = {
    Name        = "${var.name}-cloudfront"
    Environment = "production"
  }
}

# Permit only this CloudFront distribution to read frontend objects.
resource "aws_s3_bucket_policy" "frontend_cloudfront" {
  count = local.cloudfront_enabled ? 1 : 0

  bucket = data.terraform_remote_state.shared.outputs.frontend_bucket_name

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid    = "AllowCloudFrontReadOnly"
      Effect = "Allow"
      Principal = {
        Service = "cloudfront.amazonaws.com"
      }
      Action   = ["s3:GetObject"]
      Resource = "arn:aws:s3:::${data.terraform_remote_state.shared.outputs.frontend_bucket_name}/*"
      Condition = {
        StringEquals = {
          "AWS:SourceArn" = aws_cloudfront_distribution.app[0].arn
        }
      }
    }]
  })
}

# Resolve the HTTPS origin hostname to the production ALB.
resource "aws_route53_record" "origin" {
  count = local.cloudfront_enabled ? 1 : 0

  zone_id = local.zone_id
  name    = "origin.${local.domain_name}"
  type    = "A"

  alias {
    name                   = module.service.load_balancer_dns_name
    zone_id                = module.service.load_balancer_zone_id
    evaluate_target_health = true
  }
}

# Publish the app hostname to CloudFront or directly to the ALB.
resource "aws_route53_record" "application" {
  count = local.domain_enabled ? 1 : 0

  zone_id = local.zone_id
  name    = "app.${local.domain_name}"
  type    = "A"

  alias {
    name                   = local.cloudfront_enabled ? aws_cloudfront_distribution.app[0].domain_name : module.service.load_balancer_dns_name
    zone_id                = local.cloudfront_enabled ? aws_cloudfront_distribution.app[0].hosted_zone_id : module.service.load_balancer_zone_id
    evaluate_target_health = !local.cloudfront_enabled
  }
}

# Publish the production hostname to CloudFront or directly to the ALB.
resource "aws_route53_record" "production" {
  count = local.domain_enabled ? 1 : 0

  zone_id = local.zone_id
  name    = "${var.production_subdomain}.${local.domain_name}"
  type    = "A"

  alias {
    name                   = local.cloudfront_enabled ? aws_cloudfront_distribution.app[0].domain_name : module.service.load_balancer_dns_name
    zone_id                = local.cloudfront_enabled ? aws_cloudfront_distribution.app[0].hosted_zone_id : module.service.load_balancer_zone_id
    evaluate_target_health = !local.cloudfront_enabled
  }
}

# Publish the apex hostname to CloudFront or directly to the ALB.
resource "aws_route53_record" "apex" {
  count = local.domain_enabled ? 1 : 0

  zone_id = local.zone_id
  name    = local.domain_name
  type    = "A"

  alias {
    name                   = local.cloudfront_enabled ? aws_cloudfront_distribution.app[0].domain_name : module.service.load_balancer_dns_name
    zone_id                = local.cloudfront_enabled ? aws_cloudfront_distribution.app[0].hosted_zone_id : module.service.load_balancer_zone_id
    evaluate_target_health = !local.cloudfront_enabled
  }
}

# Publish the www hostname to CloudFront or directly to the ALB.
resource "aws_route53_record" "www" {
  count = local.domain_enabled ? 1 : 0

  zone_id = local.zone_id
  name    = "www.${local.domain_name}"
  type    = "A"

  alias {
    name                   = local.cloudfront_enabled ? aws_cloudfront_distribution.app[0].domain_name : module.service.load_balancer_dns_name
    zone_id                = local.cloudfront_enabled ? aws_cloudfront_distribution.app[0].hosted_zone_id : module.service.load_balancer_zone_id
    evaluate_target_health = !local.cloudfront_enabled
  }
}

# Enable IPv6 resolution for the CloudFront app hostname.
resource "aws_route53_record" "application_ipv6" {
  count = local.cloudfront_enabled ? 1 : 0

  zone_id = local.zone_id
  name    = "app.${local.domain_name}"
  type    = "AAAA"

  alias {
    name                   = aws_cloudfront_distribution.app[0].domain_name
    zone_id                = aws_cloudfront_distribution.app[0].hosted_zone_id
    evaluate_target_health = false
  }
}

# Enable IPv6 resolution for the production hostname.
resource "aws_route53_record" "production_ipv6" {
  count = local.cloudfront_enabled ? 1 : 0

  zone_id = local.zone_id
  name    = "${var.production_subdomain}.${local.domain_name}"
  type    = "AAAA"

  alias {
    name                   = aws_cloudfront_distribution.app[0].domain_name
    zone_id                = aws_cloudfront_distribution.app[0].hosted_zone_id
    evaluate_target_health = false
  }
}

# Enable IPv6 resolution for the apex frontend hostname.
resource "aws_route53_record" "apex_ipv6" {
  count = local.cloudfront_enabled ? 1 : 0

  zone_id = local.zone_id
  name    = local.domain_name
  type    = "AAAA"

  alias {
    name                   = aws_cloudfront_distribution.app[0].domain_name
    zone_id                = aws_cloudfront_distribution.app[0].hosted_zone_id
    evaluate_target_health = false
  }
}

# Enable IPv6 resolution for the www frontend hostname.
resource "aws_route53_record" "www_ipv6" {
  count = local.cloudfront_enabled ? 1 : 0

  zone_id = local.zone_id
  name    = "www.${local.domain_name}"
  type    = "AAAA"

  alias {
    name                   = aws_cloudfront_distribution.app[0].domain_name
    zone_id                = aws_cloudfront_distribution.app[0].hosted_zone_id
    evaluate_target_health = false
  }
}
