variable "name_prefix" {
  type        = string
  description = "Prefix for Secrets Manager secret paths"
  default     = "sagelms-dev"
}

variable "kms_key_arn" {
  type        = string
  description = "KMS Key ARN for encrypting secrets"
  default     = null
}

variable "database_name" {
  type        = string
  description = "PostgreSQL database name"
  default     = "sagelms"
}

variable "database_username" {
  type        = string
  description = "PostgreSQL master username"
  default     = "sagelms"
}

variable "tags" {
  type        = map(string)
  description = "Common tags for resources"
  default     = {}
}
