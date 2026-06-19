# ─────────────────────────────────────────────────────────────────────────────
# environments/dev.tfvars — Development environment configuration.
#
# Usage:
#   terraform init -backend-config=environments/dev-backend.hcl
#   terraform plan  -var-file=environments/dev.tfvars
#   terraform apply -var-file=environments/dev.tfvars
# ─────────────────────────────────────────────────────────────────────────────

# ── Core ──────────────────────────────────────────────────────────────────────
project     = "kubepilot"
environment = "dev"
aws_region  = "us-east-1"
team        = "platform"

# ── Networking ────────────────────────────────────────────────────────────────
vpc_cidr                 = "10.0.0.0/16"
availability_zones       = ["us-east-1a", "us-east-1b"]
public_subnet_cidrs      = ["10.0.1.0/24", "10.0.2.0/24"]
private_app_subnet_cidrs = ["10.0.11.0/24", "10.0.12.0/24"]
private_db_subnet_cidrs  = ["10.0.21.0/24", "10.0.22.0/24"]

# VPC endpoints save NAT costs — keep enabled even in dev.
enable_vpc_endpoints = true

# ── EKS ───────────────────────────────────────────────────────────────────────
eks_cluster_version = "1.30"

# t3.medium = 2 vCPU / 4 GB. Minimum viable for running all 4 KubePilot services.
eks_node_instance_types = ["t3.medium"]
eks_node_desired_size   = 2
eks_node_min_size       = 2
eks_node_max_size       = 4
eks_node_disk_size_gb   = 20

# Dev: allow all CIDRs to reach EKS API (restrict to VPN IPs in prod).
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
ecr_lifecycle_tagged_count = 5

# ── KMS ───────────────────────────────────────────────────────────────────────
# 7-day deletion window for dev — allows faster cleanup during development.
kms_deletion_window_in_days = 7

# ── DNS / TLS (optional — leave empty to skip Route53 + ACM + CloudFront) ────
domain_name        = ""
subdomain          = "kubepilot"
create_hosted_zone = false

# ── CloudFront / ALB ──────────────────────────────────────────────────────────
# Phase 2: Leave empty. After Phase 3 (EKS + Helm), set alb_dns_name and
# re-apply with enable_cloudfront = true to wire up CloudFront.
alb_dns_name      = ""
enable_cloudfront = false
cloudfront_price_class = "PriceClass_100"

# ── SNS ───────────────────────────────────────────────────────────────────────
# Set your email to receive incident notifications from KubePilot.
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
# CloudTrail is optional in dev — set true if auditing is required.
enable_cloudtrail  = false
log_retention_days = 14
