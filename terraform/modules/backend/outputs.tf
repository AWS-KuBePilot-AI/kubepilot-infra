output "bucket_name" {
  description = "S3 bucket name — use as backend.tf bucket value."
  value       = aws_s3_bucket.state.bucket
}

output "bucket_arn" {
  description = "S3 state bucket ARN."
  value       = aws_s3_bucket.state.arn
}

output "dynamodb_table_name" {
  description = "DynamoDB lock table name — use as backend.tf dynamodb_table value."
  value       = aws_dynamodb_table.lock.name
}

output "kms_key_arn" {
  description = "KMS key ARN used to encrypt the state bucket."
  value       = aws_kms_key.state.arn
}

output "kms_alias_name" {
  description = "KMS alias — use as backend.tf kms_key_id value."
  value       = aws_kms_alias.state.name
}
