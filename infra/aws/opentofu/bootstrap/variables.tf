variable "aws_region" {
  type        = string
  description = "Primary AWS region"
  default     = "ap-southeast-1"
}

variable "state_bucket_prefix" {
  type        = string
  description = "Prefix for the OpenTofu state S3 bucket"
  default     = "sagelms-tofu-state"
}

variable "lock_table_name" {
  type        = string
  description = "Name of the DynamoDB table for state locking"
  default     = "sagelms-tofu-locks"
}
