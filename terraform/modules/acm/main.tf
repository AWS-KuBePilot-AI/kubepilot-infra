# ─────────────────────────────────────────────────────────────────────────────
# modules/acm/main.tf
#
# Requests an ACM certificate for the KubePilot domain and validates it via
# Route53 DNS. The certificate covers both the apex and subdomain.
#
# ACM certificates for CloudFront MUST be in us-east-1.
# This module is only instantiated when var.domain_name is non-empty.
# ─────────────────────────────────────────────────────────────────────────────

resource "aws_acm_certificate" "main" {
  domain_name = var.domain_name

  # Cover kubepilot.yourdomain.com as a Subject Alternative Name.
  subject_alternative_names = ["${var.subdomain}.${var.domain_name}"]

  validation_method = "DNS"

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-acm-cert"
  })

  lifecycle {
    # Create the replacement before destroying — prevents downtime during renewal.
    create_before_destroy = true
  }
}

# Create one CNAME record per unique validation option.
# for_each on the certificate's domain_validation_options handles SANs correctly.
resource "aws_route53_record" "validation" {
  for_each = {
    for dvo in aws_acm_certificate.main.domain_validation_options :
    dvo.domain_name => {
      name   = dvo.resource_record_name
      type   = dvo.resource_record_type
      record = dvo.resource_record_value
    }
  }

  zone_id = var.hosted_zone_id
  name    = each.value.name
  type    = each.value.type
  records = [each.value.record]
  ttl     = 60

  allow_overwrite = true
}

# Wait for certificate validation to complete before outputs are used by CloudFront.
resource "aws_acm_certificate_validation" "main" {
  certificate_arn         = aws_acm_certificate.main.arn
  validation_record_fqdns = [for r in aws_route53_record.validation : r.fqdn]
}
