resource "aws_service_discovery_http_namespace" "main" {
  name        = var.namespace_name
  description = "CloudMap HTTP namespace for SageLMS ECS Service Connect service discovery"

  tags = merge(var.tags, {
    Name = var.namespace_name
  })
}
