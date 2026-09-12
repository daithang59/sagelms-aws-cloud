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
  description = "ARN suffix of the API Gateway target group for metric dimensions"
}

variable "alert_email" {
  type        = string
  description = "Email address to receive CloudWatch alarm notifications via SNS"
  default     = ""
}

variable "rds_instance_id" {
  type        = string
  description = "Identifier of RDS instance for database alarms"
  default     = ""
}

variable "tags" {
  type        = map(string)
  description = "Tags to apply to all resources"
  default     = {}
}
