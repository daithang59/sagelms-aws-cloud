variable "name_prefix" {
  type        = string
  description = "Prefix for ALB resource names"
  default     = "sagelms-dev"
}

variable "vpc_id" {
  type        = string
  description = "VPC ID where the ALB and Target Groups belong"
}

variable "public_subnet_ids" {
  type        = list(string)
  description = "List of public subnet IDs for ALB placement"
}

variable "security_group_id" {
  type        = string
  description = "Security Group ID for the ALB"
}

variable "tags" {
  type        = map(string)
  description = "Common tags for resources"
  default     = {}
}

variable "certificate_arn" {
  type        = string
  description = "ARN of the ACM SSL/TLS certificate for HTTPS listener"
  default     = null
}
