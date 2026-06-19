variable "name_prefix" {
  type = string
}

variable "tags" {
  type    = map(string)
  default = {}
}

variable "alb_dns_name" {
  description = "DNS name of the ALB provisioned by the Load Balancer Controller."
  type        = string
}

variable "waf_web_acl_arn" {
  description = "WAF WebACL ARN (CLOUDFRONT scope) to attach to this distribution."
  type        = string
}

variable "acm_cert_arn" {
  description = "ACM certificate ARN (us-east-1) for HTTPS. Leave empty for HTTP-only."
  type        = string
  default     = ""
}

variable "domain_name" {
  description = "Custom domain for the CloudFront distribution (e.g. kubepilot.yourdomain.com). Leave empty to use the CloudFront default domain."
  type        = string
  default     = ""
}

variable "price_class" {
  description = "CloudFront price class."
  type        = string
  default     = "PriceClass_100"
}

variable "min_ttl" {
  description = "Minimum cache TTL in seconds."
  type        = number
  default     = 0
}

variable "default_ttl" {
  description = "Default cache TTL in seconds."
  type        = number
  default     = 86400
}

variable "max_ttl" {
  description = "Maximum cache TTL in seconds."
  type        = number
  default     = 31536000
}
