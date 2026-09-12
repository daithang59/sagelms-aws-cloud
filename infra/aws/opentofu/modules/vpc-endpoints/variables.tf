variable "name_prefix" {
  description = "Prefix to be used on all resource names"
  type        = string
}

variable "vpc_id" {
  description = "VPC ID where endpoints will be created"
  type        = string
}

variable "aws_region" {
  description = "AWS region for endpoint service names"
  type        = string
}

variable "subnet_ids" {
  description = "Subnet IDs for Interface VPC Endpoints (Private App subnets across AZs)"
  type        = list(string)
}

variable "private_route_table_ids" {
  description = "Route table IDs for S3 Gateway VPC Endpoint"
  type        = list(string)
}

variable "ecs_security_group_id" {
  description = "Security group ID of ECS tasks allowed to connect to VPC endpoints"
  type        = string
}

variable "enable_vpc_endpoints" {
  description = "Whether to create the VPC endpoints (set false to tear down and save cost)"
  type        = bool
  default     = true
}

variable "tags" {
  description = "Tags to apply to all resources"
  type        = map(string)
  default     = {}
}
