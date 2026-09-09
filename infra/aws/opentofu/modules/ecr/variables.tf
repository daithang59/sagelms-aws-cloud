variable "repository_names" {
  type        = list(string)
  description = "List of ECR repository names to create"
  default = [
    "sagelms/web",
    "sagelms/gateway",
    "sagelms/auth-service",
    "sagelms/course-service",
    "sagelms/content-service",
    "sagelms/progress-service",
    "sagelms/assessment-service",
    "sagelms/challenge-service",
    "sagelms/ai-tutor-service"
  ]
}

variable "image_retention_count" {
  type        = number
  description = "Number of tagged images to keep in each ECR repository"
  default     = 30
}

variable "tags" {
  type        = map(string)
  description = "Common tags for resources"
  default     = {}
}
