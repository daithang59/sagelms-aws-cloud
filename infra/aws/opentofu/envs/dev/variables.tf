variable "aws_region" {
  type        = string
  description = "AWS deployment region"
  default     = "ap-southeast-1"
}

variable "environment" {
  type        = string
  description = "Deployment environment"
  default     = "dev"
}

variable "project_name" {
  type        = string
  description = "Project name prefix"
  default     = "sagelms"
}

variable "github_repository" {
  type        = string
  description = "GitHub repository in format owner/repo for OIDC trust"
  default     = "daithang59/sagelms-aws-cloud"
}
