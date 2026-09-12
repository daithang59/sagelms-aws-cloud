output "security_group_id" {
  description = "Security group ID for VPC Endpoints"
  value       = try(aws_security_group.vpc_endpoints[0].id, null)
}

output "s3_endpoint_id" {
  description = "VPC Endpoint ID for S3 Gateway"
  value       = try(aws_vpc_endpoint.s3[0].id, null)
}

output "ecr_api_endpoint_id" {
  description = "VPC Endpoint ID for ECR API"
  value       = try(aws_vpc_endpoint.ecr_api[0].id, null)
}

output "ecr_dkr_endpoint_id" {
  description = "VPC Endpoint ID for ECR DKR"
  value       = try(aws_vpc_endpoint.ecr_dkr[0].id, null)
}

output "secretsmanager_endpoint_id" {
  description = "VPC Endpoint ID for Secrets Manager"
  value       = try(aws_vpc_endpoint.secretsmanager[0].id, null)
}

output "logs_endpoint_id" {
  description = "VPC Endpoint ID for CloudWatch Logs"
  value       = try(aws_vpc_endpoint.logs[0].id, null)
}
