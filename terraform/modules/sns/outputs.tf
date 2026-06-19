output "topic_arn" {
  description = "SNS topic ARN for incident notifications. Used by IRSA policy and application config."
  value       = aws_sns_topic.incidents.arn
}

output "topic_name" {
  description = "SNS topic name."
  value       = aws_sns_topic.incidents.name
}
