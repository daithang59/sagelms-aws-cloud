output "endpoint" {
  description = "Connection endpoint for the database (host:port)"
  value       = aws_db_instance.postgres.endpoint
}

output "address" {
  description = "Hostname/address of the database"
  value       = aws_db_instance.postgres.address
}

output "port" {
  description = "Port the database listens on"
  value       = aws_db_instance.postgres.port
}

output "database_name" {
  description = "Name of the initial database"
  value       = aws_db_instance.postgres.db_name
}

output "arn" {
  description = "ARN of the RDS database instance"
  value       = aws_db_instance.postgres.arn
}

output "id" {
  description = "Identifier of the RDS database instance"
  value       = aws_db_instance.postgres.identifier
}
