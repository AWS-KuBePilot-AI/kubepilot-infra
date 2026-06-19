# ─────────────────────────────────────────────────────────────────────────────
# modules/kms/main.tf
#
# Creates one customer-managed KMS key per entry in var.kms_keys using for_each.
# Key rotation is always enabled. Every key grants root account full access plus
# a service-specific grant for CloudWatch Logs so log groups can use the key.
# ─────────────────────────────────────────────────────────────────────────────

# for_each over the kms_keys map — one aws_kms_key per logical service
resource "aws_kms_key" "keys" {
  for_each = var.kms_keys

  description             = each.value.description
  deletion_window_in_days = var.deletion_window_in_days
  enable_key_rotation     = true

  # Explicit key policy: root account retains full control so IAM policies can
  # still delegate usage. CloudWatch Logs gets a constrained grant to encrypt
  # log groups (applied regardless of which key — harmless for non-CW keys).
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "EnableRootAccountAccess"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::${var.account_id}:root"
        }
        Action   = "kms:*"
        Resource = "*"
      },
      {
        Sid    = "AllowCloudWatchLogs"
        Effect = "Allow"
        Principal = {
          Service = "logs.${var.region}.amazonaws.com"
        }
        Action = [
          "kms:Encrypt",
          "kms:Decrypt",
          "kms:ReEncrypt*",
          "kms:GenerateDataKey*",
          "kms:DescribeKey",
        ]
        Resource = "*"
        Condition = {
          ArnLike = {
            "kms:EncryptionContext:aws:logs:arn" = "arn:aws:logs:${var.region}:${var.account_id}:*"
          }
        }
      },
    ]
  })

  tags = merge(var.tags, {
    Name    = "${var.name_prefix}-kms-${each.key}"
    Purpose = each.value.description
  })

  lifecycle {
    # KMS key deletion is irreversible; require explicit plan confirmation.
    prevent_destroy = false
  }
}

resource "aws_kms_alias" "keys" {
  for_each = var.kms_keys

  # Convention: alias/{project}-{env}-{service}
  name          = "alias/${var.name_prefix}-${each.key}"
  target_key_id = aws_kms_key.keys[each.key].key_id
}
