# ─────────────────────────────────────────────────────────────────────────────
# backend.tf — Remote state backend for KubePilot AI Terraform.
#
# State is stored in S3 with DynamoDB locking and KMS encryption.
# The `key` (state file path) is environment-specific and is injected at
# terraform init time via -backend-config so this file stays static.
#
# ── Bootstrap (run once before the first terraform init) ──────────────────────
#   cd terraform/modules/backend
#   terraform init
#   terraform apply -var="environment=shared"
#
# ── Per-environment init ──────────────────────────────────────────────────────
#   terraform init -backend-config=environments/dev-backend.hcl   # dev
#   terraform init -backend-config=environments/prod-backend.hcl  # prod
# ─────────────────────────────────────────────────────────────────────────────
terraform {
  backend "s3" {
    # Created by modules/backend — do NOT create manually.
    bucket = "kubepilot-terraform-state"
    region = "us-east-1"

    # Encryption in transit (HTTPS) and at rest (KMS).
    encrypt    = true
    kms_key_id = "alias/kubepilot-terraform-state"

    # Prevents concurrent applies from corrupting state.
    dynamodb_table = "kubepilot-terraform-lock"

    # `key` is not set here — it is injected via -backend-config per environment.
    # dev:  kubepilot/dev/terraform.tfstate
    # prod: kubepilot/prod/terraform.tfstate
  }
}
