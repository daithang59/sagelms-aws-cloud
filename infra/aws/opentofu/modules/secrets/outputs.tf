output "database_secret_arn" {
  description = "ARN of the Database credentials secret"
  value       = aws_secretsmanager_secret.database.arn
}

output "jwt_secret_arn" {
  description = "ARN of the JWT secret"
  value       = aws_secretsmanager_secret.jwt.arn
}

output "gateway_secret_arn" {
  description = "ARN of the Gateway secret"
  value       = aws_secretsmanager_secret.gateway.arn
}

output "internal_secret_arn" {
  description = "ARN of the Internal API secret"
  value       = aws_secretsmanager_secret.internal.arn
}

output "gemini_secret_arn" {
  description = "ARN of the Gemini API key secret"
  value       = aws_secretsmanager_secret.gemini.arn
}

output "db_password" {
  description = "Generated database password"
  value       = random_password.db_password.result
  sensitive   = true
}

output "db_username" {
  description = "Database username"
  value       = var.database_username
}

output "db_name" {
  description = "Database name"
  value       = var.database_name
}
