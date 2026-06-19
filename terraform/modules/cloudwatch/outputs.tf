output "eks_log_group_name" {
  description = "EKS control plane log group name. Pass to EKS module to establish the dependency."
  value       = aws_cloudwatch_log_group.eks_cluster.name
}

output "application_log_group_names" {
  description = "Map of service name → log group name for application container logs."
  value       = { for k, v in aws_cloudwatch_log_group.application : k => v.name }
}

output "cloudtrail_log_group_name" {
  description = "CloudTrail log group name (empty string if enable_cloudtrail = false)."
  value       = var.enable_cloudtrail ? aws_cloudwatch_log_group.cloudtrail[0].name : ""
}

output "cloudtrail_bucket_name" {
  description = "S3 bucket name for CloudTrail logs (empty string if enable_cloudtrail = false)."
  value       = var.enable_cloudtrail ? aws_s3_bucket.cloudtrail[0].bucket : ""
}

output "dashboard_name" {
  description = "CloudWatch dashboard name."
  value       = aws_cloudwatch_dashboard.kubepilot.dashboard_name
}

output "alarm_arns" {
  description = "Map of alarm name → ARN for all CloudWatch alarms."
  value = {
    node_cpu_high    = aws_cloudwatch_metric_alarm.node_cpu_high.arn
    node_memory_high = aws_cloudwatch_metric_alarm.node_memory_high.arn
    pod_restarts     = aws_cloudwatch_metric_alarm.pod_restarts_high.arn
    pod_oom_killed   = aws_cloudwatch_metric_alarm.pod_oom_killed.arn
  }
}
