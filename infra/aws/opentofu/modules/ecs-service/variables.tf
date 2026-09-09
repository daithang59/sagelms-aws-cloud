variable "name" {
  type        = string
  description = "Name of the microservice (e.g. gateway, auth-service)"
}

variable "cluster_id" {
  type        = string
  description = "ID of the ECS cluster"
}

variable "cluster_name" {
  type        = string
  description = "Name of the ECS cluster"
}

variable "cpu" {
  type        = number
  description = "Task CPU units (e.g. 256 = 0.25 vCPU)"
  default     = 256
}

variable "memory" {
  type        = number
  description = "Task Memory in MiB (e.g. 512)"
  default     = 512
}

variable "container_port" {
  type        = number
  description = "Port the container listens on"
}

variable "image_url" {
  type        = string
  description = "Container image URL"
}

variable "execution_role_arn" {
  type        = string
  description = "ARN of the Task Execution Role"
}

variable "task_role_arn" {
  type        = string
  description = "ARN of the Task Role"
}

variable "subnet_ids" {
  type        = list(string)
  description = "Subnet IDs for the ECS service awsvpc configuration"
}

variable "security_group_ids" {
  type        = list(string)
  description = "Security group IDs for the ECS service"
}

variable "environment" {
  type = list(object({
    name  = string
    value = string
  }))
  description = "Environment variables for the container"
  default     = []
}

variable "secrets" {
  type = list(object({
    name      = string
    valueFrom = string
  }))
  description = "Secrets injected from Secrets Manager"
  default     = []
}

variable "log_group_name" {
  type        = string
  description = "CloudWatch log group name for container logs"
}

variable "aws_region" {
  type        = string
  description = "AWS region"
  default     = "ap-southeast-1"
}

variable "desired_count" {
  type        = number
  description = "Desired number of running tasks"
  default     = 1
}

variable "target_group_arn" {
  type        = string
  description = "Optional Target Group ARN if service is exposed via ALB"
  default     = null
}

variable "service_connect_namespace_arn" {
  type        = string
  description = "Optional CloudMap HTTP namespace ARN for Service Connect"
  default     = null
}

variable "service_connect_discovery_name" {
  type        = string
  description = "Service Connect discovery name (DNS alias, e.g. auth-service)"
  default     = null
}

variable "enable_autoscaling" {
  type        = bool
  description = "Enable target tracking CPU autoscaling"
  default     = false
}

variable "max_capacity" {
  type        = number
  description = "Max task count when autoscaling is enabled"
  default     = 3
}

variable "tags" {
  type        = map(string)
  description = "Common tags for resources"
  default     = {}
}
