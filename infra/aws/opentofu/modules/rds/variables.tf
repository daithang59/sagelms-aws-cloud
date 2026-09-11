variable "name_prefix" {
  type        = string
  description = "Prefix for RDS resource names"
  default     = "sagelms-dev"
}

variable "db_subnet_group_name" {
  type        = string
  description = "Name of the DB Subnet Group"
}

variable "security_group_id" {
  type        = string
  description = "Security Group ID for RDS"
}

variable "database_name" {
  type        = string
  description = "Name of the initial database"
  default     = "sagelms"
}

variable "engine_version" {
  type        = string
  description = "PostgreSQL engine version"
  default     = "16.13"
}

variable "master_username" {
  type        = string
  description = "Master username for PostgreSQL"
  default     = "sagelms"
}

variable "master_password" {
  type        = string
  description = "Master password for PostgreSQL"
  sensitive   = true
}

variable "instance_class" {
  type        = string
  description = "RDS instance class"
  default     = "db.t4g.micro"
}

variable "allocated_storage" {
  type        = number
  description = "Allocated storage in GB"
  default     = 20
}

variable "multi_az" {
  type        = bool
  description = "Enable Multi-AZ deployment"
  default     = false
}

variable "backup_retention_period" {
  type        = number
  description = "Backup retention period in days"
  default     = 7
}

variable "kms_key_arn" {
  type        = string
  description = "KMS Key ARN for storage encryption"
  default     = null
}

variable "tags" {
  type        = map(string)
  description = "Common tags for resources"
  default     = {}
}

variable "apply_immediately" {
  type        = bool
  description = "Specifies whether any database modifications are applied immediately, or during the next maintenance window"
  default     = true
}
