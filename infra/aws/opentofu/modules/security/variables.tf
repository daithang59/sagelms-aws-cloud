variable "name_prefix" {
  type        = string
  description = "Prefix for security group names"
  default     = "sagelms-dev"
}

variable "vpc_id" {
  type        = string
  description = "VPC ID where security groups are created"
}

variable "tags" {
  type        = map(string)
  description = "Common tags for resources"
  default     = {}
}
