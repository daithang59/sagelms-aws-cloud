variable "name_prefix" {
  type        = string
  description = "Prefix for ECS cluster name"
  default     = "sagelms-dev"
}

variable "tags" {
  type        = map(string)
  description = "Common tags for resources"
  default     = {}
}
