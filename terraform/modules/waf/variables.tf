variable "name_prefix" {
  type = string
}

variable "tags" {
  type    = map(string)
  default = {}
}

variable "environment" {
  type = string
}

variable "rate_limit" {
  description = "Maximum requests per IP per 5-minute window before WAF rate-limits them."
  type        = number
  default     = 2000
}

variable "managed_rule_groups" {
  description = "AWS managed WAF rule groups to attach. Ordered by priority."
  type = list(object({
    name     = string
    vendor   = string
    priority = number
  }))
  default = [
    {
      name     = "AWSManagedRulesCommonRuleSet"
      vendor   = "AWS"
      priority = 10
    },
    {
      name     = "AWSManagedRulesKnownBadInputsRuleSet"
      vendor   = "AWS"
      priority = 20
    },
    {
      name     = "AWSManagedRulesAmazonIpReputationList"
      vendor   = "AWS"
      priority = 30
    },
  ]
}
