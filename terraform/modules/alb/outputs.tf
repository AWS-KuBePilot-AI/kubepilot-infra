output "controller_role_arn" {
  description = "IRSA role ARN for the ALB controller. Set as annotation on the controller's ServiceAccount in Helm values."
  value       = aws_iam_role.alb_controller.arn
}

output "controller_role_name" {
  description = "ALB controller IAM role name."
  value       = aws_iam_role.alb_controller.name
}

output "controller_policy_arn" {
  description = "IAM policy ARN attached to the ALB controller role."
  value       = aws_iam_policy.alb_controller.arn
}
