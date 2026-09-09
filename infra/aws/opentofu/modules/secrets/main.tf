# --- Random passwords for runtime security ---
resource "random_password" "db_password" {
  length  = 24
  special = false
}

resource "random_password" "jwt_secret" {
  length  = 64
  special = false
}

resource "random_password" "gateway_secret" {
  length  = 32
  special = false
}

resource "random_password" "internal_secret" {
  length  = 32
  special = false
}

# --- Database Secret ---
resource "aws_secretsmanager_secret" "database" {
  name                    = "/${var.name_prefix}/database"
  kms_key_id              = var.kms_key_arn
  recovery_window_in_days = 0

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-secret-database"
  })
}

resource "aws_secretsmanager_secret_version" "database" {
  secret_id = aws_secretsmanager_secret.database.id
  secret_string = jsonencode({
    username = var.database_username
    password = random_password.db_password.result
    database = var.database_name
  })
}

# --- JWT Secret ---
resource "aws_secretsmanager_secret" "jwt" {
  name                    = "/${var.name_prefix}/jwt"
  kms_key_id              = var.kms_key_arn
  recovery_window_in_days = 0

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-secret-jwt"
  })
}

resource "aws_secretsmanager_secret_version" "jwt" {
  secret_id = aws_secretsmanager_secret.jwt.id
  secret_string = jsonencode({
    secret = random_password.jwt_secret.result
  })
}

# --- Gateway Shared Secret ---
resource "aws_secretsmanager_secret" "gateway" {
  name                    = "/${var.name_prefix}/gateway"
  kms_key_id              = var.kms_key_arn
  recovery_window_in_days = 0

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-secret-gateway"
  })
}

resource "aws_secretsmanager_secret_version" "gateway" {
  secret_id = aws_secretsmanager_secret.gateway.id
  secret_string = jsonencode({
    secret = random_password.gateway_secret.result
  })
}

# --- Internal API Secret ---
resource "aws_secretsmanager_secret" "internal" {
  name                    = "/${var.name_prefix}/internal"
  kms_key_id              = var.kms_key_arn
  recovery_window_in_days = 0

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-secret-internal"
  })
}

resource "aws_secretsmanager_secret_version" "internal" {
  secret_id = aws_secretsmanager_secret.internal.id
  secret_string = jsonencode({
    secret = random_password.internal_secret.result
  })
}

# --- Gemini API Key Secret ---
resource "aws_secretsmanager_secret" "gemini" {
  name                    = "/${var.name_prefix}/gemini"
  kms_key_id              = var.kms_key_arn
  recovery_window_in_days = 0

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-secret-gemini"
  })
}

resource "aws_secretsmanager_secret_version" "gemini" {
  secret_id = aws_secretsmanager_secret.gemini.id
  secret_string = jsonencode({
    api_key = "placeholder-gemini-key"
  })

  lifecycle {
    ignore_changes = [secret_string]
  }
}
