variable "name_prefix" {
  type        = string
  description = "Prefix for S3 bucket name"
  default     = "sagelms-dev"
}

variable "kms_key_arn" {
  type        = string
  description = "ARN of the KMS key for SSE-KMS encryption"
}

variable "tags" {
  type        = map(string)
  description = "Common tags for resources"
  default     = {}
}
