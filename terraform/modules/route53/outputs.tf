output "hosted_zone_id" {
  description = "Route53 hosted zone ID. Required by the ACM module for DNS validation records."
  value       = local.hosted_zone_id
}

output "hosted_zone_name" {
  description = "Domain name of the hosted zone."
  value       = var.domain_name
}

output "name_servers" {
  description = "Name servers for the hosted zone. Used to delegate from registrar (only relevant when create_hosted_zone = true)."
  value       = var.create_hosted_zone ? aws_route53_zone.new[0].name_servers : []
}
