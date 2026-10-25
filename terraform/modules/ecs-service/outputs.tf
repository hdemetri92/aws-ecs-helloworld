# Study-mode endpoint; production with a domain should use the CloudFront output.
output "application_url" {
  description = "Public HTTP URL for the application."
  value       = "http://${aws_lb.app.dns_name}"
}

# Cluster name used by ECS tooling and deployment automation.
output "ecs_cluster_name" {
  description = "Name of the ECS cluster."
  value       = aws_ecs_cluster.app.name
}

# Service name used by ECS tooling and deployment automation.
output "ecs_service_name" {
  description = "Name of the ECS service."
  value       = aws_ecs_service.app.name
}

# Task security group ID for the optional database ingress rule.
output "application_sg_id" {
  description = "Security group attached to the application tasks."
  value       = aws_security_group.tasks.id
}

# ALB hostname used as the CloudFront HTTPS origin DNS target.
output "load_balancer_dns_name" {
  description = "ALB DNS name used by the CloudFront origin DNS record."
  value       = aws_lb.app.dns_name
}

# AWS canonical hosted-zone ID required for an ALB Route 53 alias record.
output "load_balancer_zone_id" {
  description = "Canonical Route 53 zone ID for the ALB alias."
  value       = aws_lb.app.zone_id
}
