# ─────────────────────────────────────────────────────────────────────────────
# versions.tf — Terraform + provider version constraints for KubePilot AI.
#
# Pinned versions ensure reproducible builds across team members and CI/CD.
# WAF WebACLs for CloudFront MUST reside in us-east-1, so this config
# targets us-east-1 exclusively (enforced via variable validation).
# ─────────────────────────────────────────────────────────────────────────────
terraform {
  # for_each on modules, optional() in variables, and moved blocks require >= 1.3.
  # Sensitive outputs require >= 0.15. Minimum is pinned to 1.9.0 for
  # provider-defined functions and improved error messages.
  required_version = ">= 1.9.0"

  required_providers {
    # AWS — manages all resources: VPC, EKS, IAM, KMS, ECR, CloudWatch, SNS, etc.
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.50"
    }
    # TLS — generates a self-signed cert to extract EKS OIDC thumbprint.
    # Required because aws_eks_cluster does not expose the thumbprint directly.
    tls = {
      source  = "hashicorp/tls"
      version = "~> 4.0"
    }
    # Random — produces unique suffixes for globally-scoped names (S3 buckets, IAM).
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }
}
