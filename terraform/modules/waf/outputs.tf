output "web_acl_arn" {
  description = "WAF WebACL ARN. Attach to the CloudFront distribution as web_acl_id."
  value       = aws_wafv2_web_acl.main.arn
}

output "web_acl_id" {
  description = "WAF WebACL ID."
  value       = aws_wafv2_web_acl.main.id
}

output "web_acl_name" {
  description = "WAF WebACL name."
  value       = aws_wafv2_web_acl.main.name
}
