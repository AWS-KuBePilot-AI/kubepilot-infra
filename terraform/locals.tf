# ─────────────────────────────────────────────────────────────────────────────
# locals.tf — Computed values and data lookups shared across all modules.
# ─────────────────────────────────────────────────────────────────────────────

# Runtime lookups — resolve account ID and region from the caller's credentials.
data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

locals {
  # ── Naming convention ────────────────────────────────────────────────────────
  # All resource names follow: {project}-{environment}-{module}-{descriptor}
  name_prefix = "${var.project}-${var.environment}"

  # ── Identity ─────────────────────────────────────────────────────────────────
  account_id = data.aws_caller_identity.current.account_id
  region     = data.aws_region.current.name

  # ── Common tags ───────────────────────────────────────────────────────────────
  # Merged into every module's tags map on top of provider default_tags.
  common_tags = {
    Project     = var.project
    Environment = var.environment
    Team        = var.team
    ManagedBy   = "Terraform"
    Repository  = "AWS-KuBePilot-AI/kubepilot-infra"
  }

  # ── EKS ──────────────────────────────────────────────────────────────────────
  eks_cluster_name = "${local.name_prefix}-eks-cluster"

  # ── Kubernetes ───────────────────────────────────────────────────────────────
  # Namespace where all KubePilot pods run (created via Helm, not Terraform).
  k8s_namespace = "kubepilot-system"

  # IRSA: the Kubernetes ServiceAccount that the agent pod uses.
  agent_service_account = "kubepilot-agent"

  # ── ECR ──────────────────────────────────────────────────────────────────────
  ecr_base_url = "${local.account_id}.dkr.ecr.${local.region}.amazonaws.com"

  # ── GitHub OIDC subject claims ────────────────────────────────────────────────
  # Each repo in var.github_repositories may trigger CI on any ref (*).
  github_oidc_subjects = [
    for repo in var.github_repositories :
    "repo:${var.github_org}/${repo}:*"
  ]

  # ── Conditional flags ─────────────────────────────────────────────────────────
  has_domain        = var.domain_name != ""
  has_alb           = var.alb_dns_name != ""
  deploy_cloudfront = var.enable_cloudfront && local.has_alb
}
