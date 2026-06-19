output "role_arn" {
  description = "IRSA role ARN. Annotate the Kubernetes ServiceAccount with this value."
  value       = aws_iam_role.agent.arn
}

output "role_name" {
  description = "IRSA role name."
  value       = aws_iam_role.agent.name
}
