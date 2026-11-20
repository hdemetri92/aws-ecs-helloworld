# URI used by CI to tag and push app images into ECR.
output "ecr_repository_url" {
  description = "Shared ECR repository URI for production builds."
  value       = aws_ecr_repository.app.repository_url
}

# Bucket receiving static frontend files for the CloudFront distribution.
output "frontend_bucket_name" {
  description = "Private S3 bucket name used as the CloudFront frontend origin."
  value       = aws_s3_bucket.frontend.bucket
}

# Regional S3 endpoint used as the CloudFront frontend origin.
output "frontend_bucket_regional_domain_name" {
  description = "Regional S3 origin hostname for the frontend."
  value       = aws_s3_bucket.frontend.bucket_regional_domain_name
}

# Domain value used to conditionally configure the production distribution.
output "domain_name" {
  description = "Configured apex domain, or empty if custom DNS is not configured."
  value       = var.domain_name
}

# Hosted zone for CloudFront app/origin aliases, if DNS is configured.
output "route53_zone_id" {
  description = "Hosted-zone ID for application DNS and ACM validation, or empty if not configured."
  value       = local.route53_zone_id
}

# Nameservers that must be delegated at the domain registrar for a new zone.
output "route53_name_servers" {
  description = "Route 53 authoritative nameservers to configure at the registrar."
  value       = try(aws_route53_zone.main[0].name_servers, [])
}

# Validated us-east-1 certificate for CloudFront viewers.
output "cloudfront_certificate_arn" {
  description = "Validated ACM certificate ARN in us-east-1, or empty if custom DNS is disabled."
  value       = try(aws_acm_certificate_validation.cloudfront[0].certificate_arn, "")
}

# Validated regional certificate for CloudFront-to-ALB TLS.
output "alb_certificate_arn" {
  description = "Validated regional ACM certificate ARN, or empty if custom DNS is disabled."
  value       = try(aws_acm_certificate_validation.alb[0].certificate_arn, "")
}

# Signals whether production should create CloudFront and custom DNS records.
output "cloudfront_enabled" {
  description = "Whether production can create a custom-domain HTTPS CloudFront distribution."
  value       = local.domain_enabled
}

# Create an access key for this user in the console for the AWS_ACCESS_KEY_ID secret.
output "github_actions_user_name" {
  description = "IAM user whose access key the deployment workflows use."
  value       = aws_iam_user.github_actions.name
}

# Create an access key for this user in the console for the AWS_PLAN_* secrets.
output "github_plan_user_name" {
  description = "Read-only IAM user whose access key the pull request plan job uses."
  value       = aws_iam_user.github_plan.name
}
