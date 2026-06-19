variable "name_prefix" {
  type = string
}

variable "tags" {
  type    = map(string)
  default = {}
}

variable "region" {
  type = string
}

variable "account_id" {
  type = string
}

variable "kms_key_arn" {
  description = "KMS key ARN for encrypting CloudWatch log groups."
  type        = string
}

variable "sns_topic_arn" {
  description = "SNS topic ARN for CloudWatch alarm actions."
  type        = string
}

variable "eks_cluster_name" {
  description = "EKS cluster name — used to construct the EKS control plane log group path."
  type        = string
}

variable "enable_cloudtrail" {
  description = "Create CloudTrail trail and S3 destination bucket."
  type        = bool
  default     = true
}

variable "environment" {
  type = string
}

variable "log_retention_days" {
  description = "CloudWatch log group retention period in days."
  type        = number
  default     = 30
}

variable "alarm_period_seconds" {
  description = "Evaluation period for CloudWatch alarms in seconds."
  type        = number
  default     = 300
}
