# Deployment Workflows

GitHub Actions validates pull requests and deploys changes from `main`. The
workflows authenticate to AWS with access keys for two dedicated IAM users
created by the shared Terraform root. GitHub OIDC is not used because the AWS
account's service control policies block creating OIDC providers. Keep the keys
in GitHub secrets only, rotate them regularly, and never commit them.

## Workflow files

- [`terraform-checks.yml`](../.github/workflows/terraform-checks.yml) runs on
  pull requests. It selects application, Terraform, and plan jobs based on
  changed paths. Terraform plans are read-only and posted to a sticky PR
  comment.
- [`deploy.yml`](../.github/workflows/deploy.yml) runs on pushes to `main` and
  manual dispatches from `main`. It plans and applies only the affected
  infrastructure and deployable application changes.
- [`deploy-frontend.yml`](../.github/workflows/deploy-frontend.yml) provides a
  manual-only path to republish the static frontend.

## Change selection

| Change | Checks or deployment |
| --- | --- |
| `terraform/shared/**` (excluding state bootstrap) | Validate and plan shared and production on PR. On `main`, plan/apply shared first, then plan and gate production. |
| `terraform/production/**` or `terraform/modules/**` | Validate and plan production. On `main`, deploy production without applying shared. |
| `python_service/**`, Dockerfile, `.dockerignore`, or runtime dependencies | Run app tests and build the container. On `main`, push an immutable image and deploy it through the production plan. |
| `tests/**` or development-only dependencies | Run app tests and build checks on pull requests; these changes alone do not publish a new application image on `main`. |
| `frontend/**` only | No Terraform plan or ECS image build. On `main`, publish the frontend to S3 and invalidate CloudFront. |
| `terraform/shared/state-bootstrap/**` | Validate the bootstrap root; it is not automatically applied. |

Production consumes outputs from shared Terraform state, so shared changes
also trigger production validation and planning. If infrastructure changes
without an application change, the workflow reuses the image currently active
on ECS instead of rebuilding it. A manual dispatch runs the full deployment
path.

## Production approval and plan artifacts

Production plans are saved as one-day GitHub Actions artifacts. The production
apply job uses the exact saved binary plan rather than creating a new plan
after approval. Configure a GitHub Actions environment named `production`,
restrict it to `main`, and require reviewers to enable the approval gate.
Access to plan artifacts should be limited because Terraform plans can contain
sensitive infrastructure data.

The deploy workflow serializes its runs using a GitHub Actions concurrency
group. Terraform's S3 native lock files also serialize operations against each
state. If the state changes after a plan is created, Terraform rejects the
stale plan; create and review a new plan.

## GitHub configuration

Add these repository Actions variables:

| Variable | Purpose |
| --- | --- |
| `AWS_REGION` | Deployment region |
| `TF_STATE_BUCKET` | S3 bucket created by the state-bootstrap root |
| `DOMAIN_NAME` | Optional apex domain; leave unset for ALB HTTP mode |
| `ROUTE53_ZONE_ID` | Optional existing Route 53 hosted-zone ID |
| `CREATE_ROUTE53_ZONE` | Set to `true` when shared Terraform creates the zone |
| `PRODUCTION_SUBDOMAIN` | Production hostname label; defaults to `prod` |
| `AWS_PLAN_ENABLED` | Set to `true` to run read-only plans on pull requests |
| `ENABLE_DATABASE` | Optional `true` to enable PostgreSQL |
| `DATABASE_MULTI_AZ` | Optional `true` to enable Multi-AZ RDS |
| `DATABASE_DELETION_PROTECTION` | Optional `true` to protect RDS from deletion |

Add these repository Actions secrets. Create each access key in the IAM
console (Users, the user, Security credentials, Create access key) so the
secret never enters Terraform state:

| Secret | Purpose |
| --- | --- |
| `AWS_ACCESS_KEY_ID` / `AWS_SECRET_ACCESS_KEY` | Access key for the `hello-saas-github-actions` deployment user |
| `AWS_PLAN_ACCESS_KEY_ID` / `AWS_PLAN_SECRET_ACCESS_KEY` | Access key for the read-only `hello-saas-github-plan` user (only needed when `AWS_PLAN_ENABLED` is `true`) |

The shared Terraform root creates the two users and their policies. The
deployment user can plan and apply both roots, push images, and publish the
frontend, but it can only read its own IAM user definition. Changes to the
pipeline users' permissions therefore need a local `terraform apply` of the
shared root by an administrator. The plan user is read-only and intended for
same-repository pull requests; fork PRs do not receive secrets.

## First deployment and manual publishing

The state-bootstrap and shared roots must be initialized before automated
deployments can use the remote states or the pipeline IAM users. Follow the
[Terraform infrastructure guide](./terraform-infrastructure.md) to bootstrap
those prerequisites.

The standalone frontend workflow is for manually republishing existing
frontend assets. It requires the shared bucket and production CloudFront
distribution to exist. Normal frontend-only pushes are published by
`deploy.yml`; infrastructure changes that affect frontend delivery publish
after the protected production apply.
