# Prefix applied to all network resource names and tags.
variable "name" {
  description = "Prefix used to name network resources."
  type        = string
}

# Parent VPC range; the module allocates /24 subnets from this CIDR.
variable "vpc_cidr" {
  description = "IPv4 CIDR for the VPC. Subnets are derived as /24 ranges."
  type        = string
  default     = "10.0.0.0/16"
}

# Use multiple AZs for availability; module supports two or three AZs.
variable "availability_zone_count" {
  description = "Number of Availability Zones for public, application, and database subnets."
  type        = number
  default     = 2

  # Keep subnet indexing within the CIDR ranges reserved by this module.
  validation {
    condition     = var.availability_zone_count >= 2 && var.availability_zone_count <= 3
    error_message = "Use two or three Availability Zones."
  }
}
