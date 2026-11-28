# Private DNS endpoint for applications allowed by the database security group.
output "endpoint" {
  description = "Private PostgreSQL endpoint."
  value       = aws_db_instance.this.address
}

# PostgreSQL's listening port, normally 5432.
output "port" {
  description = "PostgreSQL port."
  value       = aws_db_instance.this.port
}

# RDS-managed master credential secret; applications should use a least-privileged account.
output "secret_arn" {
  description = "Secrets Manager ARN for the RDS-managed master credentials."
  value       = aws_db_instance.this.master_user_secret[0].secret_arn
}
