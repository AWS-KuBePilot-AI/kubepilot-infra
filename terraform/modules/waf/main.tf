# ─────────────────────────────────────────────────────────────────────────────
# modules/waf/main.tf
#
# WAF v2 WebACL with CLOUDFRONT scope.
# CLOUDFRONT-scope WAF resources MUST be in us-east-1 regardless of the
# CloudFront distribution's origin region — validated in provider.tf.
#
# Rules applied (in priority order):
#   1. Rate limit: 2000 req / 5 min per IP (configurable)
#   2. AWS Managed Rules — Common Rule Set (XSS, SQLi, etc.)
#   3. AWS Managed Rules — Known Bad Inputs (Log4j, SSRF probes)
#   4. AWS Managed Rules — Amazon IP Reputation List (bot/TOR IPs)
# ─────────────────────────────────────────────────────────────────────────────

resource "aws_wafv2_web_acl" "main" {
  name  = "${var.name_prefix}-waf-cloudfront"
  scope = "CLOUDFRONT"

  # Default: allow all traffic that doesn't match a block rule.
  default_action {
    allow {}
  }

  # ── Rate limiting rule ─────────────────────────────────────────────────────
  rule {
    name     = "RateLimitPerIP"
    priority = 5

    action {
      block {}
    }

    statement {
      rate_based_statement {
        limit              = var.rate_limit
        aggregate_key_type = "IP"
      }
    }

    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "${var.name_prefix}-waf-rate-limit"
      sampled_requests_enabled   = true
    }
  }

  # ── AWS Managed Rule Groups (dynamic block) ───────────────────────────────
  # A dynamic block allows the caller to configure which rule groups are
  # attached without modifying this module. Defaults include all three groups.
  dynamic "rule" {
    for_each = { for rg in var.managed_rule_groups : rg.name => rg }

    content {
      name     = rule.value.name
      priority = rule.value.priority

      override_action {
        # none = use the rule group's default actions (block/count per rule).
        none {}
      }

      statement {
        managed_rule_group_statement {
          name        = rule.value.name
          vendor_name = rule.value.vendor
        }
      }

      visibility_config {
        cloudwatch_metrics_enabled = true
        metric_name                = "${var.name_prefix}-waf-${rule.value.name}"
        sampled_requests_enabled   = true
      }
    }
  }

  visibility_config {
    cloudwatch_metrics_enabled = true
    metric_name                = "${var.name_prefix}-waf-acl"
    sampled_requests_enabled   = true
  }

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-waf-cloudfront"
  })
}

# ── WAF Logging ───────────────────────────────────────────────────────────────
# WAF logs go to a CloudWatch log group for analysis and forensics.
resource "aws_cloudwatch_log_group" "waf" {
  # WAF requires the log group name to start with aws-waf-logs-
  name              = "aws-waf-logs-${var.name_prefix}"
  retention_in_days = 90
}

resource "aws_wafv2_web_acl_logging_configuration" "main" {
  log_destination_configs = [aws_cloudwatch_log_group.waf.arn]
  resource_arn            = aws_wafv2_web_acl.main.arn

  # Redact any Authorization headers from WAF logs — they may contain tokens.
  redacted_fields {
    single_header {
      name = "authorization"
    }
  }
}
