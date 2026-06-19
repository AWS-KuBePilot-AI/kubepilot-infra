# ─────────────────────────────────────────────────────────────────────────────
# modules/tagging/main.tf
#
# Produces the canonical tag map and naming prefix used across every resource.
# Callers merge their own tags on top: merge(module.tagging.tags, { Name = "..." })
# ─────────────────────────────────────────────────────────────────────────────
locals {
  base_tags = {
    Project     = var.project
    Environment = var.environment
    Team        = var.team
    ManagedBy   = "Terraform"
    Repository  = "AWS-KuBePilot-AI/kubepilot-infra"
  }

  tags = merge(local.base_tags, var.additional_tags)

  # Naming prefix used in all resource names: {project}-{environment}
  name_prefix = "${var.project}-${var.environment}"
}
