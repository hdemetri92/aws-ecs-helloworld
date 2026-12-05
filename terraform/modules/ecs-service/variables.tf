# Prefix for the ECS service and supporting resources.
variable "name" {
  description = "Application and resource name prefix."
  type        = string
}

# Region passed to the task log configuration.
variable "aws_region" {
  description = "Region used for the application logs."
  type        = string
}

# Network boundary in which the load balancer and tasks are created.
variable "vpc_id" {
  description = "ID of the VPC for the load balancer and service."
  type        = string
}

# Public tier subnet IDs assigned to the internet-facing ALB.
variable "public_subnet_ids" {
  description = "Public subnets for the internet-facing load balancer."
  type        = list(string)
}

# Private tier subnet IDs assigned to Fargate tasks.
variable "private_subnet_ids" {
  description = "Private subnets for ECS tasks."
  type        = list(string)
}

# ECR image repository used by the task definition.
variable "ecr_repository_url" {
  description = "ECR repository URI for the application."
  type        = string
}

# Restricts ALB HTTPS ingress to CloudFront when the distribution is enabled.
variable "cloudfront_enabled" {
  description = "Restrict ALB HTTPS ingress to CloudFront's origin-facing prefix list."
  type        = bool
}

# Enables TLS directly on the ALB using its regional ACM certificate.
variable "alb_https_enabled" {
  description = "Enable HTTPS and HTTP-to-HTTPS redirects on the ALB."
  type        = bool
}

# Regional ACM certificate attached to the ALB when HTTPS is enabled.
variable "alb_certificate_arn" {
  description = "Regional ACM certificate ARN used by the ALB when HTTPS is enabled."
  type        = string
}

# Require an explicit change before production ALB deletion.
variable "alb_deletion_protection" {
  description = "Protect the application load balancer from accidental deletion."
  type        = bool
  default     = true
}

# Immutable image tag that identifies the exact application release.
variable "image_tag" {
  description = "Immutable container image tag to deploy."
  type        = string
}

# Minimum and initial tasks; two allows AZ distribution and rolling updates.
variable "desired_count" {
  description = "Initial and minimum ECS task count."
  type        = number

  # Ensure deployments retain capacity while replacement tasks start.
  validation {
    condition     = var.desired_count >= 2
    error_message = "Use at least two tasks to keep one available during a deployment."
  }
}

# Upper bound for CPU-based ECS service scaling.
variable "max_task_count" {
  description = "Maximum task count for CPU-based service autoscaling."
  type        = number

  # Prevent an autoscaling ceiling below the configured minimum.
  validation {
    condition     = var.max_task_count >= var.desired_count
    error_message = "max_task_count must be greater than or equal to desired_count."
  }
}

# Fargate CPU allocation in CPU units.
variable "task_cpu" {
  description = "Fargate task CPU units."
  type        = number
}

# Fargate memory allocation in MiB.
variable "task_memory" {
  description = "Fargate task memory in MiB."
  type        = number
}
