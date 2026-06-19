# ─────────────────────────────────────────────────────────────────────────────
# modules/iam/main.tf
#
# Manages non-EKS IAM resources:
#   - GitHub Actions OIDC provider (token.actions.githubusercontent.com)
#   - GitHub Actions IAM role (ECR push + EKS describe — no long-lived keys)
#
# EKS cluster role and node role are in modules/eks.
# IRSA role for the agent pod is in modules/irsa.
# ─────────────────────────────────────────────────────────────────────────────

# ── GitHub Actions OIDC Provider ──────────────────────────────────────────────
# Registers GitHub's JWKS endpoint with AWS IAM so GitHub Actions can
# exchange a workflow token for temporary AWS credentials without static keys.
resource "aws_iam_openid_connect_provider" "github" {
  url = "https://token.actions.githubusercontent.com"

  client_id_list = ["sts.amazonaws.com"]

  # GitHub's OIDC TLS thumbprint (stable — update only when GitHub rotates its root CA).
  thumbprint_list = ["6938fd4d98bab03faadb97b34396831e3780aea1"]

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-github-oidc-provider"
  })
}

# ── GitHub Actions Role ────────────────────────────────────────────────────────
# Trusted by GitHub Actions workflows in the specified repositories.
# Grants: ECR authenticate + push + EKS describe (to generate kubeconfig).
# Does NOT grant EKS write, pod exec, or any resource modification.
data "aws_iam_policy_document" "github_trust" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [aws_iam_openid_connect_provider.github.arn]
    }

    # Scope the trust to specific repositories — prevents any other GitHub
    # org or repo from assuming this role.
    condition {
      test     = "StringLike"
      variable = "token.actions.githubusercontent.com:sub"
      values = [
        for repo in var.github_repositories :
        "repo:${var.github_org}/${repo}:*"
      ]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "github_actions" {
  name               = "${var.name_prefix}-github-actions-role"
  assume_role_policy = data.aws_iam_policy_document.github_trust.json

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-github-actions-role"
  })
}

# Policy: ECR push + EKS describe only.
data "aws_iam_policy_document" "github_actions_permissions" {
  # ECR authentication — must be called before any push/pull.
  statement {
    sid    = "ECRGetAuthToken"
    effect = "Allow"
    actions = [
      "ecr:GetAuthorizationToken",
    ]
    resources = ["*"]
  }

  # ECR image push operations scoped to KubePilot repositories only.
  statement {
    sid    = "ECRPushImages"
    effect = "Allow"
    actions = [
      "ecr:BatchCheckLayerAvailability",
      "ecr:GetDownloadUrlForLayer",
      "ecr:BatchGetImage",
      "ecr:InitiateLayerUpload",
      "ecr:UploadLayerPart",
      "ecr:CompleteLayerUpload",
      "ecr:PutImage",
      "ecr:DescribeRepositories",
      "ecr:ListImages",
    ]
    resources = var.ecr_repository_arns
  }

  # EKS describe — allows GitHub Actions to generate kubeconfig for kubectl.
  # Read-only: cannot create, update, or delete any EKS or Kubernetes resource.
  statement {
    sid    = "EKSDescribeOnly"
    effect = "Allow"
    actions = [
      "eks:DescribeCluster",
      "eks:ListClusters",
    ]
    resources = [
      "arn:aws:eks:${var.region}:${var.account_id}:cluster/${var.eks_cluster_name}",
    ]
  }
}

resource "aws_iam_role_policy" "github_actions" {
  name   = "${var.name_prefix}-github-actions-policy"
  role   = aws_iam_role.github_actions.id
  policy = data.aws_iam_policy_document.github_actions_permissions.json
}
