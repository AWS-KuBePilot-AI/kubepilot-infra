variable "name_prefix" {
  description = "Resource naming prefix (project-environment)."
  type        = string
}

variable "tags" {
  description = "Tags applied to every KMS key and alias."
  type        = map(string)
  default     = {}
}

variable "deletion_window_in_days" {
  description = "Waiting period before a scheduled key deletion takes effect (7–30 days)."
  type        = number
  default     = 30
}

variable "account_id" {
  description = "AWS account ID used in key policies."
  type        = string
}

variable "region" {
  description = "AWS region used in CloudWatch key policy condition."
  type        = string
}

variable "kms_keys" {
  description = <<-EOT
    Map of KMS keys to create. Each entry produces one key + one alias.
    The map key becomes the alias suffix: alias/{name_prefix}-{key}.
  EOT
  type = map(object({
    description = string
  }))
}
