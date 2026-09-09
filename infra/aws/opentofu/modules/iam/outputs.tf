output "github_deploy_role_arn" {
  description = "ARN of the IAM role assumed by GitHub Actions for deployment"
  value       = aws_iam_role.github_deploy.arn
}

output "ecs_task_execution_role_arn" {
  description = "ARN of the ECS Task Execution Role (used by ECS platform)"
  value       = aws_iam_role.ecs_task_execution.arn
}

output "ecs_content_task_role_arn" {
  description = "ARN of the ECS Task Role for Content Service (S3 & KMS access)"
  value       = aws_iam_role.ecs_content_task.arn
}

output "ecs_default_task_role_arn" {
  description = "ARN of the default ECS Task Role for other microservices"
  value       = aws_iam_role.ecs_default_task.arn
}

output "github_oidc_provider_arn" {
  description = "ARN of the GitHub OIDC provider"
  value       = aws_iam_openid_connect_provider.github.arn
}
