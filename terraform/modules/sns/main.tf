# ─────────────────────────────────────────────────────────────────────────────
# modules/sns/main.tf
#
# SNS topic for KubePilot AI incident notifications.
# The agent publishes to this topic when an RCA is complete.
# Notifications are informational only — no automated actions are taken (ADR-001).
# ─────────────────────────────────────────────────────────────────────────────

resource "aws_sns_topic" "incidents" {
  name              = "${var.name_prefix}-incidents"
  kms_master_key_id = var.kms_key_arn

  tags = merge(var.tags, {
    Name    = "${var.name_prefix}-incidents"
    Purpose = "KubePilot AI incident notifications (informational only)"
  })
}

# ── Topic Policy ──────────────────────────────────────────────────────────────
# Allow CloudWatch Alarms to publish to this topic (so alarm notifications
# and RCA notifications arrive in the same channel).
data "aws_caller_identity" "current" {}

resource "aws_sns_topic_policy" "incidents" {
  arn = aws_sns_topic.incidents.arn

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowAccountPublish"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        }
        Action   = "SNS:Publish"
        Resource = aws_sns_topic.incidents.arn
      },
      {
        Sid    = "AllowCloudWatchAlarms"
        Effect = "Allow"
        Principal = {
          Service = "cloudwatch.amazonaws.com"
        }
        Action   = "SNS:Publish"
        Resource = aws_sns_topic.incidents.arn
        Condition = {
          ArnLike = {
            "aws:SourceArn" = "arn:aws:cloudwatch:*:${data.aws_caller_identity.current.account_id}:alarm:*"
          }
        }
      },
    ]
  })
}

# ── Email Subscription ────────────────────────────────────────────────────────
# count = 0 when alarm_email is empty — no subscription created.
resource "aws_sns_topic_subscription" "email" {
  count = var.alarm_email != "" ? 1 : 0

  topic_arn = aws_sns_topic.incidents.arn
  protocol  = "email"
  endpoint  = var.alarm_email
}

# ── Additional Subscriptions ──────────────────────────────────────────────────
resource "aws_sns_topic_subscription" "additional" {
  for_each = { for idx, sub in var.additional_subscribers : idx => sub }

  topic_arn = aws_sns_topic.incidents.arn
  protocol  = each.value.protocol
  endpoint  = each.value.endpoint
}
