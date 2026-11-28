# Report the bucket name needed in backend initialization commands.
output "terraform_state_bucket" {
  description = "Name of the encrypted, versioned Terraform state bucket."
  value       = aws_s3_bucket.terraform_state.bucket
}
