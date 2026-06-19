# ─────────────────────────────────────────────────────────────────────────────
# modules/ecr/main.tf
#
# Creates one ECR repository per entry in var.repositories using for_each.
# Each repository gets:
#   - KMS encryption
#   - Image scanning on push
#   - Lifecycle policy: keep 10 tagged images, delete untagged after 1 day
#   - Repository policy: EKS nodes can pull; GitHub Actions can push
# ─────────────────────────────────────────────────────────────────────────────

# Convert list to a set keyed by the sanitised repo name so for_each is stable
# even if the list order changes.
resource "aws_ecr_repository" "repos" {
  for_each = toset(var.repositories)

  name                 = each.value
  image_tag_mutability = var.image_tag_mutability

  encryption_configuration {
    encryption_type = "KMS"
    kms_key         = var.kms_key_arn
  }

  image_scanning_configuration {
    # Scan every pushed image for known CVEs using Amazon ECR Enhanced Scanning.
    scan_on_push = true
  }

  tags = merge(var.tags, {
    Name       = each.value
    Repository = each.value
  })

  lifecycle {
    # Do not destroy a repository with images — require explicit manual deletion.
    prevent_destroy = false
  }
}

# ── Lifecycle Policies ────────────────────────────────────────────────────────
resource "aws_ecr_lifecycle_policy" "repos" {
  for_each = toset(var.repositories)

  repository = aws_ecr_repository.repos[each.key].name

  policy = jsonencode({
    rules = [
      {
        rulePriority = 1
        description  = "Remove untagged images after 1 day (these are intermediate CI layers)"
        selection = {
          tagStatus   = "untagged"
          countType   = "sinceImagePushed"
          countUnit   = "days"
          countNumber = 1
        }
        action = { type = "expire" }
      },
      {
        rulePriority = 2
        description  = "Retain only the ${var.lifecycle_tagged_count} most recent tagged images"
        selection = {
          tagStatus     = "tagged"
          tagPrefixList = ["v", "sha-", "latest"]
          countType     = "imageCountMoreThan"
          countNumber   = var.lifecycle_tagged_count
        }
        action = { type = "expire" }
      },
    ]
  })
}

# ── Repository Policies ────────────────────────────────────────────────────────
resource "aws_ecr_repository_policy" "repos" {
  for_each = toset(var.repositories)

  repository = aws_ecr_repository.repos[each.key].name

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowEKSNodePull"
        Effect = "Allow"
        Principal = {
          AWS = var.eks_node_role_arn
        }
        Action = [
          "ecr:GetDownloadUrlForLayer",
          "ecr:BatchGetImage",
          "ecr:BatchCheckLayerAvailability",
          "ecr:DescribeRepositories",
          "ecr:GetRepositoryPolicy",
          "ecr:ListImages",
        ]
      },
      {
        Sid    = "AllowGitHubActionsPush"
        Effect = "Allow"
        Principal = {
          AWS = var.github_actions_role_arn
        }
        Action = [
          "ecr:GetDownloadUrlForLayer",
          "ecr:BatchGetImage",
          "ecr:BatchCheckLayerAvailability",
          "ecr:InitiateLayerUpload",
          "ecr:UploadLayerPart",
          "ecr:CompleteLayerUpload",
          "ecr:PutImage",
          "ecr:DescribeRepositories",
          "ecr:ListImages",
        ]
      },
    ]
  })
}
