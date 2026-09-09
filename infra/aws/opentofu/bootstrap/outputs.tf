output "s3_bucket_name" {
  description = "Name of the S3 bucket storing OpenTofu remote state"
  value       = aws_s3_bucket.state.id
}

output "s3_bucket_arn" {
  description = "ARN of the S3 bucket storing OpenTofu remote state"
  value       = aws_s3_bucket.state.arn
}

output "dynamodb_table_name" {
  description = "Name of the DynamoDB table used for OpenTofu state locking"
  value       = aws_dynamodb_table.locks.name
}

output "aws_region" {
  description = "AWS region for the remote backend"
  value       = var.aws_region
}
