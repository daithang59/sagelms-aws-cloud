variable "name_prefix" {
  type        = string
  description = "Prefix for monitoring resources"
  default     = "sagelms-dev"
}

variable "service_names" {
  type        = list(string)
  description = "List of microservices to create CloudWatch log groups for"
  default = [
    "web",
    "gateway",
    "auth-service",
    "course-service",
    "content-service",
    "progress-service",
    "assessment-service",
    "challenge-service",
    "ai-tutor-service"
  ]
}

variable "retention_in_days" {
  type        = number
  description = "CloudWatch log retention in days"
  default     = 14
}

variable "ecs_cluster_name" {
  type        = string
  description = "Name of the ECS cluster for metrics"
}

variable "alb_arn_suffix" {
  type        = string
  description = "ARN suffix of the ALB for metric dimensions"
}

variable "gateway_tg_arn_suffix" {
  type        = string
  description = "ARN suffix of the Gateway Target Group for metric dimensions"
}

variable "tags" {
  type        = map(string)
  description = "Common tags for resources"
  default     = {}
}
