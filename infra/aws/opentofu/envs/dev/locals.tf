locals {
  name_prefix = "${var.project_name}-${var.environment}"

  common_tags = {
    Project     = "SageLMS"
    Environment = var.environment
    ManagedBy   = "OpenTofu"
    Owner       = "SageLMS"
    Purpose     = "aws-migration"
  }
}
