# ─────────────────────────────────────────────────────────────────────────────
# modules/cloudwatch/main.tf
#
# Provisions all observability infrastructure for KubePilot AI:
#   - EKS control plane log groups (pre-created before cluster to set KMS + retention)
#   - Application container log groups
#   - CloudWatch metric alarms → SNS
#   - CloudWatch dashboard
#   - CloudTrail trail + dedicated S3 bucket (conditional)
# ─────────────────────────────────────────────────────────────────────────────

# ── EKS Control Plane Log Groups ──────────────────────────────────────────────
# EKS ships control plane logs to /aws/eks/{cluster}/cluster.
# Pre-creating the log group lets us apply KMS encryption and retention before
# the cluster starts writing — EKS will use the existing group rather than
# creating a new unencrypted one.
locals {
  # EKS control plane log types — one group per type is NOT how EKS works.
  # EKS ships ALL enabled types to a single group: /aws/eks/{cluster}/cluster.
  eks_log_group_name = "/aws/eks/${var.eks_cluster_name}/cluster"

  # Application-level log groups for containers (shipped by Fluent Bit — Phase 3).
  app_log_groups = {
    kubepilot_ui      = "/kubepilot/${var.environment}/ui"
    kubepilot_api     = "/kubepilot/${var.environment}/api"
    kubepilot_agent   = "/kubepilot/${var.environment}/agent"
    observability_agent = "/kubepilot/${var.environment}/observability-agent"
  }
}

resource "aws_cloudwatch_log_group" "eks_cluster" {
  name              = local.eks_log_group_name
  retention_in_days = var.log_retention_days
  kms_key_id        = var.kms_key_arn

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-eks-cluster-logs"
  })
}

resource "aws_cloudwatch_log_group" "application" {
  for_each = local.app_log_groups

  name              = each.value
  retention_in_days = var.log_retention_days
  kms_key_id        = var.kms_key_arn

  tags = merge(var.tags, {
    Name    = "${var.name_prefix}-logs-${each.key}"
    Service = each.key
  })
}

# ── CloudWatch Alarms ─────────────────────────────────────────────────────────
# All alarms publish to the KubePilot SNS incident topic.

resource "aws_cloudwatch_metric_alarm" "node_cpu_high" {
  alarm_name          = "${var.name_prefix}-alarm-node-cpu-high"
  alarm_description   = "EKS worker node CPU utilisation exceeded 80% for 5 minutes."
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2
  metric_name         = "CPUUtilization"
  namespace           = "AWS/EC2"
  period              = var.alarm_period_seconds
  statistic           = "Average"
  threshold           = 80
  treat_missing_data  = "notBreaching"

  dimensions = {
    ClusterName = var.eks_cluster_name
  }

  alarm_actions = [var.sns_topic_arn]
  ok_actions    = [var.sns_topic_arn]

  tags = merge(var.tags, {
    Name     = "${var.name_prefix}-alarm-node-cpu-high"
    Severity = "HIGH"
  })
}

resource "aws_cloudwatch_metric_alarm" "node_memory_high" {
  alarm_name          = "${var.name_prefix}-alarm-node-memory-high"
  alarm_description   = "EKS worker node memory utilisation exceeded 85% — risk of OOMKilled pods."
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2
  metric_name         = "node_memory_utilization"
  namespace           = "ContainerInsights"
  period              = var.alarm_period_seconds
  statistic           = "Average"
  threshold           = 85
  treat_missing_data  = "notBreaching"

  dimensions = {
    ClusterName = var.eks_cluster_name
  }

  alarm_actions = [var.sns_topic_arn]
  ok_actions    = [var.sns_topic_arn]

  tags = merge(var.tags, {
    Name     = "${var.name_prefix}-alarm-node-memory-high"
    Severity = "HIGH"
  })
}

resource "aws_cloudwatch_metric_alarm" "pod_restarts_high" {
  alarm_name          = "${var.name_prefix}-alarm-pod-restarts-high"
  alarm_description   = "Pod restart count exceeded 5 in 5 minutes — potential CrashLoopBackOff."
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 1
  metric_name         = "pod_number_of_container_restarts"
  namespace           = "ContainerInsights"
  period              = var.alarm_period_seconds
  statistic           = "Sum"
  threshold           = 5
  treat_missing_data  = "notBreaching"

  dimensions = {
    ClusterName = var.eks_cluster_name
  }

  alarm_actions = [var.sns_topic_arn]

  tags = merge(var.tags, {
    Name     = "${var.name_prefix}-alarm-pod-restarts"
    Severity = "CRITICAL"
  })
}

resource "aws_cloudwatch_metric_alarm" "pod_oom_killed" {
  alarm_name          = "${var.name_prefix}-alarm-pod-oom-killed"
  alarm_description   = "OOMKilled events detected — pods exceeding memory limits."
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 1
  metric_name         = "pod_number_of_container_restarts"
  namespace           = "ContainerInsights"
  period              = var.alarm_period_seconds
  statistic           = "Sum"
  threshold           = 0
  treat_missing_data  = "notBreaching"

  dimensions = {
    ClusterName = var.eks_cluster_name
    reason      = "OOMKilled"
  }

  alarm_actions = [var.sns_topic_arn]

  tags = merge(var.tags, {
    Name     = "${var.name_prefix}-alarm-oom-killed"
    Severity = "CRITICAL"
  })
}

# ── CloudWatch Dashboard ───────────────────────────────────────────────────────
resource "aws_cloudwatch_dashboard" "kubepilot" {
  dashboard_name = "${var.name_prefix}-dashboard"

  dashboard_body = jsonencode({
    widgets = [
      {
        type   = "metric"
        x      = 0
        y      = 0
        width  = 12
        height = 6
        properties = {
          title  = "EKS Node CPU Utilisation"
          view   = "timeSeries"
          region = var.region
          metrics = [
            ["AWS/EC2", "CPUUtilization", "ClusterName", var.eks_cluster_name]
          ]
          period = 60
          stat   = "Average"
        }
      },
      {
        type   = "metric"
        x      = 12
        y      = 0
        width  = 12
        height = 6
        properties = {
          title  = "Pod Restart Count"
          view   = "timeSeries"
          region = var.region
          metrics = [
            ["ContainerInsights", "pod_number_of_container_restarts", "ClusterName", var.eks_cluster_name]
          ]
          period = 60
          stat   = "Sum"
        }
      },
      {
        type   = "alarm"
        x      = 0
        y      = 6
        width  = 24
        height = 4
        properties = {
          title = "KubePilot Active Alarms"
          alarms = [
            aws_cloudwatch_metric_alarm.node_cpu_high.arn,
            aws_cloudwatch_metric_alarm.node_memory_high.arn,
            aws_cloudwatch_metric_alarm.pod_restarts_high.arn,
            aws_cloudwatch_metric_alarm.pod_oom_killed.arn,
          ]
        }
      },
    ]
  })
}

# ── CloudTrail ────────────────────────────────────────────────────────────────
# Full API call audit trail — required for security compliance and incident forensics.
# Conditional: set enable_cloudtrail = false in dev to reduce cost.

resource "aws_s3_bucket" "cloudtrail" {
  count = var.enable_cloudtrail ? 1 : 0

  bucket = "${var.name_prefix}-cloudtrail-logs"

  tags = merge(var.tags, {
    Name    = "${var.name_prefix}-cloudtrail-logs"
    Purpose = "CloudTrail audit log destination"
  })

  lifecycle {
    prevent_destroy = false
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "cloudtrail" {
  count  = var.enable_cloudtrail ? 1 : 0
  bucket = aws_s3_bucket.cloudtrail[0].id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = var.kms_key_arn
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "cloudtrail" {
  count  = var.enable_cloudtrail ? 1 : 0
  bucket = aws_s3_bucket.cloudtrail[0].id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "cloudtrail" {
  count  = var.enable_cloudtrail ? 1 : 0
  bucket = aws_s3_bucket.cloudtrail[0].id

  versioning_configuration {
    status = "Enabled"
  }
}

# CloudTrail requires a bucket policy that explicitly allows it to write logs.
resource "aws_s3_bucket_policy" "cloudtrail" {
  count  = var.enable_cloudtrail ? 1 : 0
  bucket = aws_s3_bucket.cloudtrail[0].id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AWSCloudTrailAclCheck"
        Effect = "Allow"
        Principal = {
          Service = "cloudtrail.amazonaws.com"
        }
        Action   = "s3:GetBucketAcl"
        Resource = aws_s3_bucket.cloudtrail[0].arn
      },
      {
        Sid    = "AWSCloudTrailWrite"
        Effect = "Allow"
        Principal = {
          Service = "cloudtrail.amazonaws.com"
        }
        Action   = "s3:PutObject"
        Resource = "${aws_s3_bucket.cloudtrail[0].arn}/AWSLogs/${var.account_id}/*"
        Condition = {
          StringEquals = {
            "s3:x-amz-acl" = "bucket-owner-full-control"
          }
        }
      },
    ]
  })

  depends_on = [aws_s3_bucket_public_access_block.cloudtrail]
}

resource "aws_cloudwatch_log_group" "cloudtrail" {
  count             = var.enable_cloudtrail ? 1 : 0
  name              = "/kubepilot/${var.environment}/cloudtrail"
  retention_in_days = var.log_retention_days
  kms_key_id        = var.kms_key_arn

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-cloudtrail-logs"
  })
}

# IAM role allowing CloudTrail to write to CloudWatch Logs.
data "aws_iam_policy_document" "cloudtrail_cw_assume" {
  count = var.enable_cloudtrail ? 1 : 0

  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["cloudtrail.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "cloudtrail_cw" {
  count              = var.enable_cloudtrail ? 1 : 0
  name               = "${var.name_prefix}-cloudtrail-cw-role"
  assume_role_policy = data.aws_iam_policy_document.cloudtrail_cw_assume[0].json

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-cloudtrail-cw-role"
  })
}

resource "aws_iam_role_policy" "cloudtrail_cw" {
  count = var.enable_cloudtrail ? 1 : 0
  name  = "${var.name_prefix}-cloudtrail-cw-policy"
  role  = aws_iam_role.cloudtrail_cw[0].id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Action = [
        "logs:CreateLogStream",
        "logs:PutLogEvents",
      ]
      Resource = "${aws_cloudwatch_log_group.cloudtrail[0].arn}:*"
    }]
  })
}

resource "aws_cloudtrail" "kubepilot" {
  count = var.enable_cloudtrail ? 1 : 0

  name                          = "${var.name_prefix}-trail"
  s3_bucket_name                = aws_s3_bucket.cloudtrail[0].id
  include_global_service_events = true
  is_multi_region_trail         = true
  enable_log_file_validation    = true
  cloud_watch_logs_group_arn    = "${aws_cloudwatch_log_group.cloudtrail[0].arn}:*"
  cloud_watch_logs_role_arn     = aws_iam_role.cloudtrail_cw[0].arn

  # Encrypt CloudTrail log files with KMS.
  kms_key_id = var.kms_key_arn

  event_selector {
    read_write_type           = "All"
    include_management_events = true

    # Capture S3 object-level events for the state bucket.
    data_resource {
      type   = "AWS::S3::Object"
      values = ["arn:aws:s3:::kubepilot-terraform-state/"]
    }
  }

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-trail"
  })

  depends_on = [
    aws_s3_bucket_policy.cloudtrail,
    aws_iam_role.cloudtrail_cw,
  ]
}
