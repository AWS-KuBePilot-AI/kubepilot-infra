# ─────────────────────────────────────────────────────────────────────────────
# modules/route53/main.tf
#
# Manages only the Route53 hosted zone.
# The CloudFront ALIAS/CNAME record is created as a standalone resource in
# root main.tf AFTER both the zone and CloudFront distribution exist.
# This avoids a circular dependency: zone → ACM → CloudFront → zone.
#
# Two modes:
#   create_hosted_zone = true  → creates a new public hosted zone
#   create_hosted_zone = false → looks up an existing zone in this account
# ─────────────────────────────────────────────────────────────────────────────

# Create a new public hosted zone (when the domain is not yet delegated to Route53).
resource "aws_route53_zone" "new" {
  count = var.create_hosted_zone ? 1 : 0

  name    = var.domain_name
  comment = "KubePilot AI — managed by Terraform"

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-hosted-zone"
  })
}

# Look up an existing hosted zone (when the domain is already in Route53).
data "aws_route53_zone" "existing" {
  count = var.create_hosted_zone ? 0 : 1

  name         = var.domain_name
  private_zone = false
}

locals {
  hosted_zone_id = var.create_hosted_zone ? aws_route53_zone.new[0].zone_id : data.aws_route53_zone.existing[0].zone_id
}
