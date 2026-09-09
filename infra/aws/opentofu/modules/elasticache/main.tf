resource "aws_elasticache_cluster" "redis" {
  cluster_id           = "${var.name_prefix}-redis"
  engine               = "redis"
  engine_version       = "7.1"
  node_type            = var.node_type
  num_cache_nodes      = 1
  parameter_group_name = "default.redis7"
  port                 = var.port

  subnet_group_name  = var.subnet_group_name
  security_group_ids = [var.security_group_id]

  apply_immediately = true

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-redis"
  })
}
