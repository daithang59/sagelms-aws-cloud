variable "name_prefix" {
  type        = string
  description = "Prefix for IAM resource names"
  default     = "sagelms-dev"
}

variable "github_repository" {
  type        = string
  description = "GitHub repository for OIDC trust (e.g. daithang59/sagelms-aws-cloud)"
  default     = "daithang59/sagelms-aws-cloud"
}

variable "s3_materials_bucket_arn" {
  type        = string
  description = "ARN of S3 materials bucket for Content Service Task Role"
}

variable "kms_key_arn" {
  type        = string
  description = "ARN of KMS key for decryption permissions"
}

variable "secret_arns" {
  type        = list(string)
  description = "List of Secrets Manager secret ARNs that ECS Task Execution Role can read"
  default     = []
}

variable "tags" {
  type        = map(string)
  description = "Common tags for resources"
  default     = {}
}
