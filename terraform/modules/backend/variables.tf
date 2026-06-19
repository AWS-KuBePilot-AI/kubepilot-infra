# ─────────────────────────────────────────────────────────────────────────────
# modules/backend/variables.tf
#
# This is a STANDALONE bootstrap configuration — it is NOT called from main.tf.
# Apply it once with a local backend to create the S3 + DynamoDB state backend.
# ─────────────────────────────────────────────────────────────────────────────

variable "aws_region" {
  description = "AWS region where the state bucket and lock table are created."
  type        = string
  default     = "us-east-1"
}

variable "bucket_name" {
  description = "S3 bucket name for Terraform state. Must be globally unique."
  type        = string
  default     = "kubepilot-terraform-state"
}

variable "dynamodb_table_name" {
  description = "DynamoDB table name for Terraform state locking."
  type        = string
  default     = "kubepilot-terraform-lock"
}

variable "kms_alias_name" {
  description = "KMS key alias for state encryption. Must match backend.tf kms_key_id."
  type        = string
  default     = "alias/kubepilot-terraform-state"
}

variable "tags" {
  description = "Tags applied to the state infrastructure."
  type        = map(string)
  default = {
    Project     = "kubepilot"
    ManagedBy   = "Terraform"
    Purpose     = "terraform-state-backend"
    Repository  = "AWS-KuBePilot-AI/kubepilot-infra"
  }
}
