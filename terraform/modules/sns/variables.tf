variable "name_prefix" {
  type = string
}

variable "tags" {
  type    = map(string)
  default = {}
}

variable "kms_key_arn" {
  description = "KMS key ARN for encrypting SNS messages at rest."
  type        = string
}

variable "alarm_email" {
  description = "Email address for SNS subscription. Leave empty to skip email subscription."
  type        = string
  default     = ""
}

variable "additional_subscribers" {
  description = "Additional SNS subscription endpoints beyond the alarm email."
  type = list(object({
    protocol = string
    endpoint = string
  }))
  default = []
}
