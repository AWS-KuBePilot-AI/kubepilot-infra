output "domain_name" {
  description = "CloudFront distribution domain name (*.cloudfront.net). Used in Route53 ALIAS record."
  value       = aws_cloudfront_distribution.main.domain_name
}

output "hosted_zone_id" {
  description = "CloudFront hosted zone ID. Use as alias.zone_id in the Route53 ALIAS record."
  value       = aws_cloudfront_distribution.main.hosted_zone_id
}

output "distribution_id" {
  description = "CloudFront distribution ID. Used for cache invalidation in CI/CD."
  value       = aws_cloudfront_distribution.main.id
}

output "distribution_arn" {
  description = "CloudFront distribution ARN."
  value       = aws_cloudfront_distribution.main.arn
}
