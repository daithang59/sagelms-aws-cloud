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

variable "certificate_arn" {
  type        = string
  description = "ACM Certificate ARN for HTTPS listener on ALB"
  default     = "arn:aws:acm:ap-southeast-1:900069968619:certificate/c2a28e5a-7de1-4fc7-88f2-5d750ea9743f"
}

variable "enable_vpc_endpoints" {
  type        = bool
  description = "Enable AWS VPC Endpoints (PrivateLink) for ECR, S3, Secrets Manager, CloudWatch Logs"
  default     = true
}

variable "alert_email" {
  type        = string
  description = "Email address to receive CloudWatch alarm notifications via SNS"
  default     = "daithanghuynhle@gmail.com"
}
