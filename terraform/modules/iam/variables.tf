variable "name_prefix" {
  type = string
}

variable "tags" {
  type    = map(string)
  default = {}
}

variable "account_id" {
  type = string
}

variable "region" {
  type = string
}

variable "github_org" {
  description = "GitHub organisation name for OIDC trust."
  type        = string
}

variable "github_repositories" {
  description = "GitHub repositories (within github_org) that may assume the ECR push role."
  type        = list(string)
}

variable "ecr_repository_arns" {
  description = "ECR repository ARNs the GitHub Actions role is allowed to push to."
  type        = list(string)
}

variable "eks_cluster_name" {
  description = "EKS cluster name — scopes the GitHub Actions role's eks:DescribeCluster permission."
  type        = string
}
