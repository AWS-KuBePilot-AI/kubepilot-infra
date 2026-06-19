variable "name_prefix" {
  type = string
}

variable "tags" {
  type    = map(string)
  default = {}
}

variable "domain_name" {
  description = "Base domain (e.g. yourdomain.com)."
  type        = string
}

variable "subdomain" {
  description = "Subdomain prefix (e.g. kubepilot → kubepilot.yourdomain.com)."
  type        = string
  default     = "kubepilot"
}

variable "create_hosted_zone" {
  description = "Create a new hosted zone. Set false to use an existing zone in this account."
  type        = bool
  default     = false
}

# cloudfront_domain and cloudfront_zone_id are intentionally removed.
# The ALIAS record to CloudFront is created in root main.tf to avoid the
# circular dependency: zone → ACM → CloudFront → zone.
