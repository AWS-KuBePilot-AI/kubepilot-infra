output "tags" {
  description = "Merged tag map to apply to every resource in this environment."
  value       = local.tags
}

output "name_prefix" {
  description = "Resource naming prefix: {project}-{environment}."
  value       = local.name_prefix
}
