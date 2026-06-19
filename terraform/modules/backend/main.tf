# ─────────────────────────────────────────────────────────────────────────────
# modules/backend/main.tf — Terraform state bootstrap.
#
# STANDALONE configuration — apply once with a local backend before using the
# S3 backend in the root module.
#
# Usage:
#   cd kubepilot-infra/terraform/modules/backend
#   terraform init          # uses local backend (no S3 required yet)
#   terraform apply         # creates KMS key, S3 bucket, DynamoDB table
#
# After this completes, return to the root and:
#   terraform init -backend-config=environments/dev-backend.hcl
# ─────────────────────────────────────────────────────────────────────────────

terraform {
  required_version = ">= 1.9.0"

  # Local backend — this module bootstraps S3, so it cannot use S3 itself.
  backend "local" {}

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.50"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

data "aws_caller_identity" "current" {}

# ── KMS key for state bucket encryption ───────────────────────────────────────
# A dedicated key for the state bucket ensures the key policy can be tightly
# scoped to only the Terraform execution principal.
resource "aws_kms_key" "state" {
  description             = "KubePilot Terraform state bucket encryption key"
  deletion_window_in_days = 30
  enable_key_rotation     = true

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowRootAccountFullControl"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        }
        Action   = "kms:*"
        Resource = "*"
      }
    ]
  })

  tags = merge(var.tags, {
    Name = "kubepilot-terraform-state-key"
  })

  lifecycle {
    prevent_destroy = true
  }
}

resource "aws_kms_alias" "state" {
  # Alias must match backend.tf kms_key_id = "alias/kubepilot-terraform-state"
  name          = var.kms_alias_name
  target_key_id = aws_kms_key.state.key_id
}

# ── S3 bucket for Terraform state ─────────────────────────────────────────────
resource "aws_s3_bucket" "state" {
  bucket = var.bucket_name

  tags = merge(var.tags, {
    Name = var.bucket_name
  })

  lifecycle {
    prevent_destroy = true
  }
}

resource "aws_s3_bucket_versioning" "state" {
  bucket = aws_s3_bucket.state.id

  versioning_configuration {
    # Required for state history and rollback.
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "state" {
  bucket = aws_s3_bucket.state.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.state.arn
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "state" {
  bucket = aws_s3_bucket.state.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_lifecycle_configuration" "state" {
  bucket = aws_s3_bucket.state.id

  rule {
    id     = "expire-old-state-versions"
    status = "Enabled"

    noncurrent_version_expiration {
      # Keep 90 days of non-current versions for recovery, then delete.
      noncurrent_days = 90
    }

    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }
}

# ── DynamoDB table for state locking ──────────────────────────────────────────
resource "aws_dynamodb_table" "lock" {
  name         = var.dynamodb_table_name
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "LockID"

  attribute {
    name = "LockID"
    type = "S"
  }

  server_side_encryption {
    enabled     = true
    kms_key_arn = aws_kms_key.state.arn
  }

  tags = merge(var.tags, {
    Name = var.dynamodb_table_name
  })

  lifecycle {
    prevent_destroy = true
  }
}
