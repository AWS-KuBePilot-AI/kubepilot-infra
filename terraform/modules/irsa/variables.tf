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

variable "oidc_provider_url" {
  description = "EKS OIDC issuer URL WITHOUT the https:// prefix."
  type        = string
}

variable "oidc_provider_arn" {
  description = "ARN of the EKS IAM OIDC provider."
  type        = string
}

variable "k8s_namespace" {
  description = "Kubernetes namespace where the agent pod runs."
  type        = string
  default     = "kubepilot-system"
}

variable "service_account_name" {
  description = "Kubernetes ServiceAccount name used by the agent pod."
  type        = string
  default     = "kubepilot-agent"
}

variable "sns_topic_arn" {
  description = "SNS topic ARN the agent is allowed to publish incident notifications to."
  type        = string
}

variable "kms_key_arns" {
  description = "Map of logical key name → KMS key ARN. Keys used: secrets-manager, cloudwatch."
  type        = map(string)
}
