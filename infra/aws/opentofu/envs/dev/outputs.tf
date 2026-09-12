output "alb_dns_name" {
  description = "Public Application Load Balancer DNS name (Access point for Web and Gateway API)"
  value       = module.alb.alb_dns_name
}

output "web_url" {
  description = "Public URL for SageLMS Web Application"
  value       = var.certificate_arn != null ? "https://${module.alb.alb_dns_name}" : "http://${module.alb.alb_dns_name}"
}

output "gateway_api_url" {
  description = "Public URL for SageLMS API Gateway"
  value       = var.certificate_arn != null ? "https://${module.alb.alb_dns_name}/api/v1" : "http://${module.alb.alb_dns_name}/api/v1"
}

output "https_listener_arn" {
  description = "ARN of the HTTPS listener"
  value       = module.alb.https_listener_arn
}

output "rds_endpoint" {
  description = "Private RDS PostgreSQL endpoint"
  value       = module.rds.endpoint
}

output "elasticache_endpoint" {
  description = "Private ElastiCache Redis endpoint"
  value       = module.elasticache.endpoint
}

output "s3_materials_bucket" {
  description = "Name of the S3 bucket storing course materials"
  value       = module.s3.bucket_name
}

output "kms_key_arn" {
  description = "ARN of the Customer Managed Key"
  value       = module.kms.key_arn
}

output "github_deploy_role_arn" {
  description = "ARN of the IAM role for GitHub Actions CD pipeline"
  value       = module.iam.github_deploy_role_arn
}

output "ecr_repository_urls" {
  description = "Map of microservice names to ECR repository URLs"
  value       = module.ecr.repository_urls
}

output "cloudwatch_dashboard_name" {
  description = "Name of the CloudWatch Operations Dashboard"
  value       = module.monitoring.dashboard_name
}

output "vpc_endpoints" {
  description = "IDs and Security Group of the deployed VPC Endpoints"
  value = {
    security_group_id        = module.vpc_endpoints.security_group_id
    s3_endpoint_id           = module.vpc_endpoints.s3_endpoint_id
    ecr_api_endpoint_id      = module.vpc_endpoints.ecr_api_endpoint_id
    ecr_dkr_endpoint_id      = module.vpc_endpoints.ecr_dkr_endpoint_id
    secretsmanager_endpoint_id = module.vpc_endpoints.secretsmanager_endpoint_id
    logs_endpoint_id         = module.vpc_endpoints.logs_endpoint_id
  }
}

output "sns_alerts_topic_arn" {
  description = "ARN of the SNS topic for operational alerts"
  value       = module.monitoring.sns_topic_arn
}
