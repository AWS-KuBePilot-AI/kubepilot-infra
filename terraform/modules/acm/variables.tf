variable "name_prefix" {
  type = string
}

variable "tags" {
  type    = map(string)
  default = {}
}

variable "domain_name" {
  description = "Base domain (e.g. yourdomain.com). Certificate covers this and the subdomain."
  type        = string
}

variable "subdomain" {
  description = "Subdomain prefix (e.g. kubepilot)."
  type        = string
}

variable "hosted_zone_id" {
  description = "Route53 hosted zone ID for DNS validation record creation."
  type        = string
}
