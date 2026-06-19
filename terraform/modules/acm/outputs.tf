output "certificate_arn" {
  description = "Validated ACM certificate ARN. Use as the ssl_certificate in CloudFront."
  value       = aws_acm_certificate_validation.main.certificate_arn
}

output "certificate_domain" {
  description = "Primary domain of the certificate."
  value       = aws_acm_certificate.main.domain_name
}

output "validation_record_fqdns" {
  description = "DNS validation record FQDNs created in Route53."
  value       = [for r in aws_route53_record.validation : r.fqdn]
}
