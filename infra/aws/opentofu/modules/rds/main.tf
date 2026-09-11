# --- Parameter Group for PostgreSQL 16 ---
resource "aws_db_parameter_group" "pg16" {
  name        = "${var.name_prefix}-pg16-params"
  family      = "postgres16"
  description = "Custom parameter group for SageLMS PostgreSQL 16"

  parameter {
    name  = "rds.force_ssl"
    value = "0" # Allows application connection without requiring client TLS certificates for dev simplicity
  }

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-pg16-params"
  })
}

# --- RDS PostgreSQL Instance ---
resource "aws_db_instance" "postgres" {
  identifier     = "${var.name_prefix}-rds"
  engine         = "postgres"
  engine_version = var.engine_version
  instance_class = var.instance_class

  allocated_storage     = var.allocated_storage
  max_allocated_storage = 50
  storage_type          = "gp3"

  db_name  = var.database_name
  username = var.master_username
  password = var.master_password

  db_subnet_group_name   = var.db_subnet_group_name
  vpc_security_group_ids = [var.security_group_id]
  parameter_group_name   = aws_db_parameter_group.pg16.name

  publicly_accessible = false
  multi_az            = var.multi_az

  storage_encrypted = true
  kms_key_id        = var.kms_key_arn

  backup_retention_period = var.backup_retention_period
  backup_window           = "03:00-04:00"
  maintenance_window      = "Sun:04:30-Sun:05:30"

  auto_minor_version_upgrade  = true
  allow_major_version_upgrade = false
  deletion_protection         = false
  skip_final_snapshot         = true
  apply_immediately           = var.apply_immediately

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-rds"
  })
}
