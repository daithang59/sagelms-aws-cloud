variable "name_prefix" {
  type        = string
  description = "Prefix for KMS key alias"
  default     = "sagelms-dev"
}

variable "tags" {
  type        = map(string)
  description = "Common tags for resources"
  default     = {}
}
