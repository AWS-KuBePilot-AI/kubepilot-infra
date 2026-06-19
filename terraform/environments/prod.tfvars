# ─────────────────────────────────────────────────────────────────────────────
# environments/prod.tfvars — Production environment configuration.
#
# Usage:
#   terraform init -backend-config=environments/prod-backend.hcl
#   terraform plan  -var-file=environments/prod.tfvars
#   terraform apply -var-file=environments/prod.tfvars
#
# IMPORTANT: Production changes require peer review and approved PR.
#            Never apply prod directly from a local machine — use CI/CD.
# ─────────────────────────────────────────────────────────────────────────────

# ── Core ──────────────────────────────────────────────────────────────────────
project     = "kubepilot"
environment = "prod"
aws_region  = "us-east-1"
team        = "platform"

# ── Networking ────────────────────────────────────────────────────────────────
vpc_cidr                 = "10.0.0.0/16"
availability_zones       = ["us-east-1a", "us-east-1b"]
public_subnet_cidrs      = ["10.0.1.0/24", "10.0.2.0/24"]
private_app_subnet_cidrs = ["10.0.11.0/24", "10.0.12.0/24"]
private_db_subnet_cidrs  = ["10.0.21.0/24", "10.0.22.0/24"]
enable_vpc_endpoints     = true

# ── EKS ───────────────────────────────────────────────────────────────────────
eks_cluster_version = "1.30"

# Production: same baseline, more autoscaling headroom.
eks_node_instance_types = ["t3.medium"]
eks_node_desired_size   = 2
eks_node_min_size       = 2
eks_node_max_size       = 6
eks_node_disk_size_gb   = 20

# IMPORTANT: Replace with your office/VPN CIDR before going live.
# Leaving as 0.0.0.0/0 exposes the API server — acceptable for Phase 2
# initial testing; tighten before customer traffic.
eks_public_access_cidrs    = ["0.0.0.0/0"]
eks_enable_public_endpoint = true

# ── ECR ───────────────────────────────────────────────────────────────────────
ecr_repositories = [
  "infragui/kubepilot-ui",
  "infragui/kubepilot-api",
  "infragui/kubepilot-agent",
  "infragui/kubepilot-observability-agent",
]
ecr_image_tag_mutability   = "MUTABLE"
ecr_lifecycle_tagged_count = 10

# ── KMS ───────────────────────────────────────────────────────────────────────
# 30-day deletion window — prevents accidental key destruction in production.
kms_deletion_window_in_days = 30

# ── DNS / TLS ─────────────────────────────────────────────────────────────────
# Fill in your domain before applying prod. Leave empty until DNS is ready.
domain_name        = ""
subdomain          = "kubepilot"
create_hosted_zone = false

# ── CloudFront / ALB ──────────────────────────────────────────────────────────
# Phase 2: empty. After Phase 3, set alb_dns_name to the ALB DNS name from:
#   kubectl get ingress -n kubepilot-system
alb_dns_name           = ""
enable_cloudfront      = false
cloudfront_price_class = "PriceClass_100"

# ── SNS ───────────────────────────────────────────────────────────────────────
alarm_email = "harshithasrinivask@gmail.com"

# ── Secrets Manager ───────────────────────────────────────────────────────────
bedrock_model_id = "anthropic.claude-3-5-sonnet-20241022-v2:0"

# ── GitHub ────────────────────────────────────────────────────────────────────
github_org = "AWS-KuBePilot-AI"
github_repositories = [
  "kubepilot-ui",
  "kubepilot-api",
  "kubepilot-agent",
  "kubepilot-infra",
]

# ── Observability ─────────────────────────────────────────────────────────────
# CloudTrail is mandatory in prod for compliance and incident forensics.
enable_cloudtrail  = true
log_retention_days = 90
