output "namespace_arn" {
  description = "ARN of the Service Connect namespace"
  value       = aws_service_discovery_http_namespace.main.arn
}

output "namespace_name" {
  description = "Name of the Service Connect namespace"
  value       = aws_service_discovery_http_namespace.main.name
}

output "namespace_id" {
  description = "ID of the Service Connect namespace"
  value       = aws_service_discovery_http_namespace.main.id
}
