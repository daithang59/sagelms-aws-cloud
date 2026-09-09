output "endpoint" {
  description = "Hostname of the ElastiCache Redis node"
  value       = aws_elasticache_cluster.redis.cache_nodes[0].address
}

output "port" {
  description = "Port number of the ElastiCache Redis node"
  value       = aws_elasticache_cluster.redis.cache_nodes[0].port
}

output "url" {
  description = "Redis connection URL"
  value       = "redis://${aws_elasticache_cluster.redis.cache_nodes[0].address}:${aws_elasticache_cluster.redis.cache_nodes[0].port}"
}

output "arn" {
  description = "ARN of the ElastiCache cluster"
  value       = aws_elasticache_cluster.redis.arn
}
