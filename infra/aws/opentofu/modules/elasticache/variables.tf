variable "name_prefix" {
  type        = string
  description = "Prefix for ElastiCache resource names"
  default     = "sagelms-dev"
}

variable "subnet_group_name" {
  type        = string
  description = "Name of the ElastiCache Subnet Group"
}

variable "security_group_id" {
  type        = string
  description = "Security Group ID for Redis"
}

variable "node_type" {
  type        = string
  description = "ElastiCache node type"
  default     = "cache.t4g.micro"
}

variable "port" {
  type        = number
  description = "Port for Redis"
  default     = 6379
}

variable "tags" {
  type        = map(string)
  description = "Common tags for resources"
  default     = {}
}
