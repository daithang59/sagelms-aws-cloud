output "vpc_id" {
  description = "The ID of the VPC"
  value       = aws_vpc.main.id
}

output "vpc_cidr_block" {
  description = "The CIDR block of the VPC"
  value       = aws_vpc.main.cidr_block
}

output "public_subnet_ids" {
  description = "List of public subnet IDs (for ALB & NAT)"
  value       = aws_subnet.public[*].id
}

output "private_app_subnet_ids" {
  description = "List of private application subnet IDs (for ECS Fargate)"
  value       = aws_subnet.private_app[*].id
}

output "private_data_subnet_ids" {
  description = "List of private data subnet IDs (for RDS & Redis)"
  value       = aws_subnet.private_data[*].id
}

output "db_subnet_group_name" {
  description = "Name of the RDS DB Subnet Group"
  value       = aws_db_subnet_group.rds.name
}

output "elasticache_subnet_group_name" {
  description = "Name of the ElastiCache Subnet Group"
  value       = aws_elasticache_subnet_group.redis.name
}

output "nat_public_ips" {
  description = "Public IP addresses of the NAT Gateway(s)"
  value       = aws_eip.nat[*].public_ip
}

output "private_app_route_table_ids" {
  description = "List of route table IDs for private application subnets"
  value       = aws_route_table.private_app[*].id
}
