# GitHub Actions authenticates with access keys belonging to these dedicated
# IAM users.
# Access keys are intentionally NOT managed by Terraform so the secrets never
# enter state; create them in the console and store them as GitHub secrets.
resource "aws_iam_user" "github_actions" {
  name = "${var.project_name}-github-actions"

  tags = {
    Name = "${var.project_name}-github-actions"
  }
}

# Read-only identity for pull request plans; it cannot change infrastructure.
resource "aws_iam_user" "github_plan" {
  name = "${var.project_name}-github-plan"

  tags = {
    Name = "${var.project_name}-github-plan"
  }
}

# Restrict PR plans to read-only discovery for resources managed by this stack.
resource "aws_iam_user_policy" "github_plan_read" {
  name = "${var.project_name}-github-plan-read"
  user = aws_iam_user.github_plan.name

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Action = [
        "acm:DescribeCertificate",
        "acm:ListCertificates",
        "acm:ListTagsForCertificate",
        "application-autoscaling:Describe*",
        "cloudfront:Get*",
        "cloudfront:List*",
        "ec2:Describe*",
        "ecr:Describe*",
        "ecr:GetAuthorizationToken",
        "ecr:List*",
        "ecs:Describe*",
        "ecs:List*",
        "elasticloadbalancing:Describe*",
        "iam:Get*",
        "iam:List*",
        "logs:Describe*",
        "logs:Get*",
        "rds:Describe*",
        "route53:Get*",
        "route53:List*",
        "s3:GetBucketLocation",
        "s3:GetBucket*",
        "s3:ListBucket",
        "sts:GetCallerIdentity"
      ]
      Resource = "*"
    }]
  })
}
# State is read-only: PR plans run with -lock=false, so no write access is granted.
resource "aws_iam_user_policy" "github_plan_state" {
  name = "${var.project_name}-github-plan-state"
  user = aws_iam_user.github_plan.name

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = ["s3:GetObject"]
        Resource = [
          "arn:aws:s3:::${var.terraform_state_bucket}/${var.shared_state_key}",
          "arn:aws:s3:::${var.terraform_state_bucket}/${var.production_state_key}"
        ]
      },
      {
        Effect   = "Allow"
        Action   = ["s3:ListBucket"]
        Resource = "arn:aws:s3:::${var.terraform_state_bucket}"
      }
    ]
  })
}
