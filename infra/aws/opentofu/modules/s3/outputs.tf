output "bucket_id" {
  description = "The name of the bucket"
  value       = aws_s3_bucket.materials.id
}

output "bucket_arn" {
  description = "The ARN of the bucket"
  value       = aws_s3_bucket.materials.arn
}

output "bucket_name" {
  description = "The name of the bucket"
  value       = aws_s3_bucket.materials.bucket
}
