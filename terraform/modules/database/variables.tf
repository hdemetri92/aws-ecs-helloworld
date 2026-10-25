# Prefix applied to the database resources created by this module.
variable "name" {
  description = "Database resource name prefix."
  type        = string
}

# VPC in which the isolated database subnets and security group exist.
variable "vpc_id" {
  description = "ID of the application VPC."
  type        = string
}

# Isolated subnets used to form the RDS subnet group.
variable "database_subnet_ids" {
  description = "Subnet IDs for the isolated database subnet group."
  type        = list(string)
}

# Only this application security group may initiate PostgreSQL connections.
variable "application_sg_id" {
  description = "Security group allowed to connect to PostgreSQL."
  type        = string
}

# Initial database created when the RDS instance is provisioned.
variable "database_name" {
  description = "Initial PostgreSQL database name."
  type        = string
}

# Instance size controls the database's compute and memory capacity.
variable "instance_class" {
  description = "RDS PostgreSQL instance class."
  type        = string
}

# PostgreSQL engine version to install.
variable "engine_version" {
  description = "PostgreSQL major/minor version."
  type        = string
  default     = "16.4"
}

# Master account name; RDS creates and stores its password in Secrets Manager.
variable "master_username" {
  description = "RDS master username. Password is generated and managed by RDS in Secrets Manager."
  type        = string
  default     = "appadmin"
}

# Multi-AZ mode adds a standby in another AZ and increases cost.
variable "multi_az" {
  description = "Whether to provision a Multi-AZ DB instance."
  type        = bool
  default     = false
}

# Protect the database from accidental Terraform/API deletion when enabled.
variable "deletion_protection" {
  description = "Whether to prevent deletion of the DB instance."
  type        = bool
  default     = false
}

# Study environments can skip a final snapshot; production should normally retain one.
variable "skip_final_snapshot" {
  description = "Skip the final snapshot when destroying this study database."
  type        = bool
  default     = true
}
