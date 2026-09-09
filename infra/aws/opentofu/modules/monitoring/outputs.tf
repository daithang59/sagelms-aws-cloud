output "log_group_names" {
  description = "Map of microservice names to CloudWatch log group names"
  value       = { for k, v in aws_cloudwatch_log_group.services : k => v.name }
}

output "log_group_arns" {
  description = "Map of microservice names to CloudWatch log group ARNs"
  value       = { for k, v in aws_cloudwatch_log_group.services : k => v.arn }
}

output "dashboard_name" {
  description = "Name of the SageLMS operations dashboard"
  value       = aws_cloudwatch_dashboard.main.dashboard_name
}
