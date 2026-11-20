# The account's service control policies block GitHub OIDC, so the workflows
# authenticate with access keys that belong to these two dedicated IAM users.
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

# Deployment policy used by the workflow to push images and apply both roots.
resource "aws_iam_user_policy" "github_actions" {
  name = "${var.project_name}-github-actions-deploy"
  user = aws_iam_user.github_actions.name

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      # The build publishes images to ECR; these broad permissions should be
      # narrowed to the application repository for a stricter deployment user.
      {
        Effect   = "Allow"
        Action   = ["ecr:*"]
        Resource = aws_ecr_repository.app.arn
      },
      # ECR authorization tokens are account-scoped rather than repository-scoped.
      {
        Effect   = "Allow"
        Action   = ["ecr:GetAuthorizationToken"]
        Resource = "*"
      },
      # Terraform needs VPC, subnet, route, EIP, NAT, and security-group access.
      {
        Effect = "Allow"
        Action = [
          "ec2:AllocateAddress",
          "ec2:AssociateAddress",
          "ec2:AssociateRouteTable",
          "ec2:AttachInternetGateway",
          "ec2:AuthorizeSecurityGroupEgress",
          "ec2:AuthorizeSecurityGroupIngress",
          "ec2:CreateInternetGateway",
          "ec2:CreateNatGateway",
          "ec2:CreateRoute",
          "ec2:CreateRouteTable",
          "ec2:CreateSecurityGroup",
          "ec2:CreateSubnet",
          "ec2:CreateTags",
          "ec2:CreateVpc",
          "ec2:DeleteInternetGateway",
          "ec2:DeleteNatGateway",
          "ec2:DeleteRoute",
          "ec2:DeleteRouteTable",
          "ec2:DeleteSecurityGroup",
          "ec2:DeleteSubnet",
          "ec2:DeleteTags",
          "ec2:DeleteVpc",
          "ec2:Describe*",
          "ec2:DetachInternetGateway",
          "ec2:DisassociateAddress",
          "ec2:DisassociateRouteTable",
          "ec2:ModifySubnetAttribute",
          "ec2:ModifyVpcAttribute",
          "ec2:ReleaseAddress",
          "ec2:RevokeSecurityGroupEgress",
          "ec2:RevokeSecurityGroupIngress"
        ]
        Resource = "*"
      },
      # These services back the application ingress, compute, logs, database,
      # CDN, certificates, and DNS managed by the shared and production roots.
      {
        Effect = "Allow"
        Action = [
          "elasticloadbalancing:*",
          "application-autoscaling:*",
          "ecs:*",
          "logs:*",
          "rds:*",
          "cloudfront:*",
          "acm:*",
          "route53:ChangeResourceRecordSets",
          "route53:CreateHostedZone",
          "route53:DeleteHostedZone",
          "route53:GetChange",
          "route53:GetHostedZone",
          "route53:ListHostedZones",
          "route53:ListResourceRecordSets",
          "route53:ListTagsForResource"
        ]
        Resource = "*"
      },
      # Allow Terraform to create and pass only the application task roles.
      {
        Effect = "Allow"
        Action = [
          "iam:AttachRolePolicy",
          "iam:CreateRole",
          "iam:DeleteRole",
          "iam:DeleteRolePolicy",
          "iam:DetachRolePolicy",
          "iam:GetPolicy",
          "iam:GetRole",
          "iam:GetRolePolicy",
          "iam:ListAttachedRolePolicies",
          "iam:ListRolePolicies",
          "iam:PassRole",
          "iam:PutRolePolicy",
          "iam:TagRole",
          "iam:UntagRole",
          "iam:UpdateAssumeRolePolicy"
        ]
        Resource = "arn:aws:iam::*:role/${var.project_name}-task*"
      },
      # Read-only on the pipeline users so shared plans can refresh them. The
      # pipeline cannot edit its own permissions; change them with a local apply.
      {
        Effect = "Allow"
        Action = [
          "iam:GetUser",
          "iam:GetUserPolicy",
          "iam:ListAccessKeys",
          "iam:ListAttachedUserPolicies",
          "iam:ListGroupsForUser",
          "iam:ListUserPolicies",
          "iam:ListUserTags"
        ]
        Resource = [
          aws_iam_user.github_actions.arn,
          aws_iam_user.github_plan.arn
        ]
      },
      # AWS creates service-linked roles for ECS, scaling, ALB, and RDS services.
      {
        Effect = "Allow"
        Action = [
          "iam:CreateServiceLinkedRole"
        ]
        Resource = "*"
        Condition = {
          StringEquals = {
            "iam:AWSServiceName" = [
              "application-autoscaling.amazonaws.com",
              "ecs.amazonaws.com",
              "elasticloadbalancing.amazonaws.com",
              "rds.amazonaws.com"
            ]
          }
        }
      },
      # Terraform manages frontend bucket configuration and access controls.
      {
        Effect = "Allow"
        Action = [
          "s3:CreateBucket",
          "s3:DeleteBucket",
          "s3:DeleteBucketPolicy",
          "s3:GetBucket*",
          "s3:ListBucket",
          "s3:PutBucket*",
          "s3:PutEncryptionConfiguration",
          "s3:PutLifecycleConfiguration",
          "s3:PutPublicAccessBlock",
          "s3:PutTagging",
          "s3:PutVersioning"
        ]
        Resource = "*"
      },
      # Allow the deployment workflow to publish frontend objects to the shared bucket.
      {
        Effect = "Allow"
        Action = [
          "s3:DeleteObject",
          "s3:GetObject",
          "s3:ListBucket",
          "s3:PutObject"
        ]
        Resource = [
          aws_s3_bucket.frontend.arn,
          "${aws_s3_bucket.frontend.arn}/*"
        ]
      },
      # Limit state object reads/writes to the two configured Terraform keys.
      {
        Effect = "Allow"
        Action = [
          "s3:DeleteObject",
          "s3:GetObject",
          "s3:PutObject"
        ]
        Resource = [
          "arn:aws:s3:::${var.terraform_state_bucket}/${var.shared_state_key}*",
          "arn:aws:s3:::${var.terraform_state_bucket}/${var.production_state_key}*"
        ]
      },
      # The S3 backend performs bucket-level location and listing checks.
      {
        Effect = "Allow"
        Action = [
          "s3:GetBucketLocation",
          "s3:ListBucket"
        ]
        Resource = "arn:aws:s3:::${var.terraform_state_bucket}"
      }
    ]
  })
}
