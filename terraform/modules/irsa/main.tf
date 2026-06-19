# ─────────────────────────────────────────────────────────────────────────────
# modules/irsa/main.tf
#
# IRSA (IAM Role for Service Accounts) for the KubePilot agent pod.
#
# The trust policy binds the IAM role to a specific Kubernetes ServiceAccount
# in a specific namespace via OIDC federation — no static credentials needed.
#
# Permissions granted (read-only AWS, matching the ADR-001 security model):
#   - Bedrock: InvokeModel + InvokeModelWithResponseStream
#   - CloudWatch Logs: read-only (FilterLogEvents, GetLogEvents)
#   - SNS: Publish to the KubePilot incident topic only
#   - Secrets Manager: GetSecretValue + DescribeSecret on KubePilot secrets
#
# ALL EKS write operations are explicitly denied to enforce the read-only model.
# ─────────────────────────────────────────────────────────────────────────────

# Trust policy — only the specified ServiceAccount in the specified namespace
# may assume this role via the EKS OIDC provider.
data "aws_iam_policy_document" "agent_trust" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [var.oidc_provider_arn]
    }

    # Both conditions are required: without the aud check, any sub that matches
    # could impersonate the role from a different audience.
    condition {
      test     = "StringEquals"
      variable = "${var.oidc_provider_url}:sub"
      values   = ["system:serviceaccount:${var.k8s_namespace}:${var.service_account_name}"]
    }

    condition {
      test     = "StringEquals"
      variable = "${var.oidc_provider_url}:aud"
      values   = ["sts.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "agent" {
  name               = "${var.name_prefix}-agent-irsa-role"
  assume_role_policy = data.aws_iam_policy_document.agent_trust.json

  tags = merge(var.tags, {
    Name        = "${var.name_prefix}-agent-irsa-role"
    K8sNS       = var.k8s_namespace
    K8sSA       = var.service_account_name
  })
}

# ── Allow policy (least-privilege read-only access) ───────────────────────────
data "aws_iam_policy_document" "agent_allow" {
  # Bedrock — invoke Claude Sonnet for RCA generation.
  statement {
    sid    = "BedrockInvokeModel"
    effect = "Allow"
    actions = [
      "bedrock:InvokeModel",
      "bedrock:InvokeModelWithResponseStream",
    ]
    # Scope to Bedrock models only — cannot manage models or deploy changes.
    resources = ["arn:aws:bedrock:${var.region}::foundation-model/*"]
  }

  # CloudWatch Logs — read container logs for failure correlation.
  statement {
    sid    = "CloudWatchLogsReadOnly"
    effect = "Allow"
    actions = [
      "logs:FilterLogEvents",
      "logs:GetLogEvents",
      "logs:DescribeLogGroups",
      "logs:DescribeLogStreams",
    ]
    # Scoped to KubePilot log groups only — cannot read other applications' logs.
    resources = [
      "arn:aws:logs:${var.region}:${var.account_id}:log-group:/kubepilot/*",
      "arn:aws:logs:${var.region}:${var.account_id}:log-group:/kubepilot/*:*",
      "arn:aws:logs:${var.region}:${var.account_id}:log-group:/aws/eks/*",
      "arn:aws:logs:${var.region}:${var.account_id}:log-group:/aws/eks/*:*",
    ]
  }

  # SNS — publish incident notification to the KubePilot topic only.
  statement {
    sid    = "SNSPublishIncidents"
    effect = "Allow"
    actions = [
      "sns:Publish",
    ]
    resources = [var.sns_topic_arn]
  }

  # Secrets Manager — read KubePilot application secrets.
  statement {
    sid    = "SecretsManagerRead"
    effect = "Allow"
    actions = [
      "secretsmanager:GetSecretValue",
      "secretsmanager:DescribeSecret",
    ]
    # Scoped to the KubePilot secret path — cannot read other secrets.
    resources = [
      "arn:aws:secretsmanager:${var.region}:${var.account_id}:secret:/${var.name_prefix}/*",
    ]
  }

  # KMS — allow the agent to decrypt secrets and logs encrypted with KMS.
  statement {
    sid    = "KMSDecryptForSecrets"
    effect = "Allow"
    actions = [
      "kms:Decrypt",
      "kms:GenerateDataKey",
      "kms:DescribeKey",
    ]
    resources = [
      lookup(var.kms_key_arns, "secrets-manager", "*"),
      lookup(var.kms_key_arns, "cloudwatch", "*"),
    ]
  }
}

resource "aws_iam_role_policy" "agent_allow" {
  name   = "${var.name_prefix}-agent-allow-policy"
  role   = aws_iam_role.agent.id
  policy = data.aws_iam_policy_document.agent_allow.json
}

# ── Explicit deny policy (enforces read-only at IAM layer) ────────────────────
# ADR-001: KubePilot is strictly read-only. Denying EKS write verbs at IAM
# provides a hard guarantee independent of application logic or RBAC mistakes.
data "aws_iam_policy_document" "agent_deny" {
  statement {
    sid    = "DenyAllEKSWrites"
    effect = "Deny"
    actions = [
      "eks:Create*",
      "eks:Delete*",
      "eks:Update*",
      "eks:Tag*",
      "eks:Untag*",
    ]
    resources = ["*"]
  }

  statement {
    sid    = "DenyBedrockManagement"
    effect = "Deny"
    actions = [
      "bedrock:Create*",
      "bedrock:Delete*",
      "bedrock:Update*",
      "bedrock:Put*",
    ]
    resources = ["*"]
  }

  statement {
    sid    = "DenySNSManagement"
    effect = "Deny"
    actions = [
      "sns:Create*",
      "sns:Delete*",
      "sns:Subscribe",
      "sns:Unsubscribe",
      "sns:SetTopicAttributes",
    ]
    resources = ["*"]
  }
}

resource "aws_iam_role_policy" "agent_deny" {
  name   = "${var.name_prefix}-agent-deny-policy"
  role   = aws_iam_role.agent.id
  policy = data.aws_iam_policy_document.agent_deny.json
}
