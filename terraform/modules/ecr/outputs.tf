output "repository_urls" {
  description = "Map of repository name → ECR URL. Used in Helm values for image pull."
  value       = { for k, v in aws_ecr_repository.repos : k => v.repository_url }
}

output "repository_arns" {
  description = "List of all ECR repository ARNs. Used in IAM policies."
  value       = [for v in aws_ecr_repository.repos : v.arn]
}

output "registry_id" {
  description = "ECR registry ID (AWS account ID)."
  value       = values(aws_ecr_repository.repos)[0].registry_id
}
