# Region for shared resources and the ALB certificate.
variable "aws_region" {
  description = "Primary AWS region for shared resources and the production application."
  type        = string
  default     = "us-east-1"
}

# Name prefix used for shared resources such as the GitHub deploy role.
variable "project_name" {
  description = "Prefix used to name shared AWS resources."
  type        = string
  default     = "hello-saas"
}

# ECR repository used by CI to publish immutable app image tags.
variable "ecr_repository_name" {
  description = "Shared ECR repository name for the application image."
  type        = string
  default     = "hello-saas"
}

# Apex domain; empty disables custom DNS, ACM certificates, and CloudFront.
variable "domain_name" {
  description = "Apex domain for the application, such as example.com. Leave empty to defer DNS and TLS."
  type        = string
  default     = ""
}

# Existing Route 53 zone ID; use instead of creating a zone in this root.
variable "route53_zone_id" {
  description = "Existing Route 53 hosted-zone ID. Leave empty when create_route53_zone is true."
  type        = string
  default     = ""
}

# Optionally create a zone; registrar nameserver delegation is still manual.
variable "create_route53_zone" {
  description = "Create a Route 53 hosted zone for domain_name. Registrar delegation remains a manual prerequisite."
  type        = bool
  default     = false
}

# Repository whose protected production environment may assume the deploy role.
variable "github_repository" {
  description = "GitHub repository allowed to deploy, in owner/repository format."
  type        = string
}

# Branch restricted by the GitHub environment's deployment policy.
variable "github_branch" {
  description = "Branch whose production GitHub environment may assume the deployment role."
  type        = string
  default     = "main"
}

# Reuse an account OIDC provider when one already exists.
variable "github_oidc_provider_arn" {
  description = "Existing GitHub OIDC provider ARN; leave empty to create one."
  type        = string
  default     = ""
}

# Pre-created S3 bucket containing independent shared and production state files.
variable "terraform_state_bucket" {
  description = "Pre-created S3 bucket used for Terraform state."
  type        = string
}

# Separate remote-state object key for shared resources.
variable "shared_state_key" {
  description = "S3 object key for shared Terraform state."
  type        = string
  default     = "hello-saas/shared/terraform.tfstate"
}

# Production-state key is included in the deploy role's state permissions.
variable "production_state_key" {
  description = "S3 object key for production Terraform state."
  type        = string
  default     = "hello-saas/production/terraform.tfstate"
}
