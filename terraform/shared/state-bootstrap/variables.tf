# Region where the dedicated remote-state bucket is created.
variable "aws_region" {
  description = "Region for the Terraform state bucket."
  type        = string
  default     = "us-east-2"
}

# Globally unique name of the Terraform backend bucket.
variable "terraform_state_bucket" {
  description = "Globally unique S3 bucket name for Terraform state."
  type        = string
}
