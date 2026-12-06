# AWS region for all production resources and the regional ALB certificate.
variable "aws_region" {
  description = "AWS region for production resources."
  type        = string
  default     = "us-east-2"
}

# Prefix that keeps production resource names grouped together.
variable "name" {
  description = "Application resource name prefix."
  type        = string
  default     = "hello-saas"
}

# Subdomain label used for the production application URL.
variable "production_subdomain" {
  description = "Production hostname label under the configured domain."
  type        = string
  default     = "prod"

  validation {
    condition = (
      can(regex("^[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?$", var.production_subdomain)) &&
      !contains(["app", "www"], var.production_subdomain)
    )
    error_message = "production_subdomain must be a valid lowercase DNS label distinct from app and www."
  }
}

# Commit-specific immutable image tag selected for this deployment.
variable "image_tag" {
  description = "Immutable image tag deployed to ECS."
  type        = string
  default     = "bootstrap"
}

# Baseline number of service tasks, distributed across AZs.
variable "desired_count" {
  description = "Minimum ECS task count across Availability Zones."
  type        = number
  default     = 1
}

# Autoscaling ceiling for the ECS service.
variable "max_task_count" {
  description = "Maximum CPU-autoscaled ECS task count."
  type        = number
  default     = 6
}

# Fargate CPU units allocated to each task.
variable "task_cpu" {
  description = "Fargate task CPU units."
  type        = number
  default     = 256
}

# Memory in MiB allocated to each Fargate task.
variable "task_memory" {
  description = "Fargate task memory in MiB."
  type        = number
  default     = 512
}

# Non-overlapping IPv4 range reserved for the production VPC.
variable "vpc_cidr" {
  description = "Production VPC IPv4 CIDR."
  type        = string
  default     = "10.0.0.0/16"
}

# AZ count used to build redundant subnet tiers and NAT gateways.
variable "availability_zone_count" {
  description = "Number of AZs for application and network resources."
  type        = number
  default     = 2
}

# RDS is opt-in because database instances have ongoing charges.
variable "enable_database" {
  description = "Provision private PostgreSQL RDS; this incurs ongoing AWS cost."
  type        = bool
  default     = false
}

# Initial database name when the RDS module is enabled.
variable "database_name" {
  description = "Initial database name when RDS is enabled."
  type        = string
  default     = "hellosaas"
}

# RDS compute size, used only when the optional database is enabled.
variable "database_instance_class" {
  description = "RDS instance size when enabled."
  type        = string
  default     = "db.t4g.micro"
}

# Add a standby database in another AZ when availability needs justify cost.
variable "database_multi_az" {
  description = "Enable Multi-AZ RDS availability."
  type        = bool
  default     = false
}

# Protect production database from accidental destroy when enabled.
variable "database_deletion_protection" {
  description = "Prevent accidental RDS deletion."
  type        = bool
  default     = false
}

# Choose the CloudFront edge-location price/cost footprint.
variable "cloudfront_price_class" {
  description = "CloudFront edge-location price class."
  type        = string
  default     = "PriceClass_100"
}

# Default to protecting the production ALB; disable only for intentional cleanup.
variable "alb_deletion_protection" {
  description = "Prevent accidental deletion of the production application load balancer."
  type        = bool
  default     = true
}

# Shared state bucket is used to retrieve cross-root resource outputs.
variable "terraform_state_bucket" {
  description = "S3 bucket used by shared and production Terraform states."
  type        = string
}

# S3 state object key for reading the shared root outputs.
variable "shared_state_key" {
  description = "S3 key containing the shared Terraform state."
  type        = string
  default     = "hello-saas/shared/terraform.tfstate"
}
