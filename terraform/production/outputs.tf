# Prefer HTTPS CloudFront when configured; otherwise expose the study ALB URL.
output "application_url" {
  description = "HTTPS CloudFront URL when custom DNS is configured, otherwise the ALB URL."
  value       = local.cloudfront_enabled ? "https://${aws_cloudfront_distribution.app[0].domain_name}" : module.service.application_url
}

# Custom vanity URL, omitted when shared DNS/TLS is not configured.
output "custom_domain_url" {
  description = "Custom HTTPS frontend URL at the apex domain when configured."
  value       = local.cloudfront_enabled ? "https://${local.domain_name}" : null
}

# WWW hostname served by the same CloudFront frontend distribution.
output "www_domain_url" {
  description = "Custom HTTPS frontend URL at the www hostname when configured."
  value       = local.cloudfront_enabled ? "https://www.${local.domain_name}" : null
}

# Shared bucket used by the frontend publishing workflow.
output "frontend_bucket_name" {
  description = "Private S3 bucket name receiving static frontend files."
  value       = data.terraform_remote_state.shared.outputs.frontend_bucket_name
}

# Distribution receiving invalidations after frontend uploads.
output "cloudfront_distribution_id" {
  description = "CloudFront distribution ID when the custom domain is configured."
  value       = local.cloudfront_enabled ? aws_cloudfront_distribution.app[0].id : null
}

# Registry URI consumed by the image build/push workflow.
output "ecr_repository_url" {
  description = "Shared ECR repository URI for the application image."
  value       = data.terraform_remote_state.shared.outputs.ecr_repository_url
}

# ECS cluster identifier for deployment automation and operations.
output "ecs_cluster_name" {
  description = "ECS cluster name."
  value       = module.service.ecs_cluster_name
}

# ECS service identifier for deployment automation and operations.
output "ecs_service_name" {
  description = "ECS service name."
  value       = module.service.ecs_service_name
}

# Production VPC identifier for troubleshooting and integrations.
output "vpc_id" {
  description = "Production VPC ID."
  value       = module.network.vpc_id
}

# Per-AZ egress gateways for network inspection and cost analysis.
output "nat_gateway_ids" {
  description = "NAT Gateway IDs, one per AZ."
  value       = module.network.nat_gateway_ids
}

# Private database endpoint is absent unless RDS was enabled.
output "database_endpoint" {
  description = "Private PostgreSQL endpoint when RDS is enabled."
  value       = var.enable_database ? module.database[0].endpoint : null
}

# Secret ARN for RDS-managed credentials; not the secret value itself.
output "database_secret_arn" {
  description = "RDS-managed credentials secret ARN when RDS is enabled."
  value       = var.enable_database ? module.database[0].secret_arn : null
}
