# ─────────────────────────────────────────────────────────────────────────────
# provider.tf — AWS provider configuration for KubePilot AI.
#
# Single provider, single region (us-east-1).
# WAF WebACLs attached to CloudFront distributions MUST be created in us-east-1.
# Because this is already the primary region, no provider alias is needed.
#
# default_tags applies to every AWS resource managed by this configuration.
# Module-level tags are merged on top of these defaults.
# ─────────────────────────────────────────────────────────────────────────────
provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project     = var.project
      Environment = var.environment
      ManagedBy   = "Terraform"
      Repository  = "AWS-KuBePilot-AI/kubepilot-infra"
    }
  }
}
