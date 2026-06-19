variable "name_prefix" {
  type = string
}

variable "tags" {
  type    = map(string)
  default = {}
}

variable "repositories" {
  description = "List of ECR repository names to create."
  type        = list(string)
}

variable "kms_key_arn" {
  description = "KMS key ARN for encrypting ECR images at rest."
  type        = string
}

variable "image_tag_mutability" {
  description = "MUTABLE or IMMUTABLE image tags."
  type        = string
  default     = "MUTABLE"
}

variable "lifecycle_tagged_count" {
  description = "Maximum number of tagged images to retain per repository."
  type        = number
  default     = 10
}

variable "eks_node_role_arn" {
  description = "EKS node IAM role ARN — granted ECR pull access via repository policy."
  type        = string
}

variable "github_actions_role_arn" {
  description = "GitHub Actions IAM role ARN — granted ECR push access via repository policy."
  type        = string
}
