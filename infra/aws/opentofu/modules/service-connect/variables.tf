variable "name_prefix" {
  type        = string
  description = "Prefix for resources"
  default     = "sagelms-dev"
}

variable "namespace_name" {
  type        = string
  description = "CloudMap HTTP namespace name for ECS Service Connect"
  default     = "sagelms.local"
}

variable "tags" {
  type        = map(string)
  description = "Common tags for resources"
  default     = {}
}
