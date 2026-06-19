output "key_arns" {
  description = "Map of logical key name → KMS key ARN. Used by other modules to reference keys by name."
  value       = { for k, v in aws_kms_key.keys : k => v.arn }
}

output "key_ids" {
  description = "Map of logical key name → KMS key ID."
  value       = { for k, v in aws_kms_key.keys : k => v.key_id }
}

output "alias_arns" {
  description = "Map of logical key name → KMS alias ARN."
  value       = { for k, v in aws_kms_alias.keys : k => v.arn }
}

output "alias_names" {
  description = "Map of logical key name → KMS alias name (e.g. alias/kubepilot-dev-eks)."
  value       = { for k, v in aws_kms_alias.keys : k => v.name }
}
