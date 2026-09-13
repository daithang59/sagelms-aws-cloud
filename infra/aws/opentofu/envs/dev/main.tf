# ==============================================================================
# SageLMS AWS Cloud Platform - OpenTofu Root Orchestration (Dev Environment)
# ==============================================================================

# --- 1. Network Foundation (VPC, Subnets, NAT, IGW) ---
module "network" {
  source = "../../modules/network"

  name_prefix        = local.name_prefix
  single_nat_gateway = true
  tags               = local.common_tags
}

# --- 2. Security Groups ---
module "security" {
  source = "../../modules/security"

  name_prefix = local.name_prefix
  vpc_id      = module.network.vpc_id
  tags        = local.common_tags
}

# --- 2b. VPC Endpoints (PrivateLink & Gateway for ECR, S3, Secrets Manager, CloudWatch Logs) ---
module "vpc_endpoints" {
  source = "../../modules/vpc-endpoints"

  name_prefix             = local.name_prefix
  vpc_id                  = module.network.vpc_id
  aws_region              = var.aws_region
  subnet_ids              = module.network.private_app_subnet_ids
  private_route_table_ids = module.network.private_app_route_table_ids
  ecs_security_group_id   = module.security.ecs_security_group_id
  enable_vpc_endpoints    = var.enable_vpc_endpoints
  tags                    = local.common_tags
}

# --- 3. KMS Customer Managed Key ---
module "kms" {
  source = "../../modules/kms"

  name_prefix = local.name_prefix
  tags        = local.common_tags
}

# --- 4. S3 Learning Materials Bucket ---
module "s3" {
  source = "../../modules/s3"

  name_prefix = local.name_prefix
  kms_key_arn = module.kms.key_arn
  tags        = local.common_tags
}

# --- 5. AWS Secrets Manager ---
module "secrets" {
  source = "../../modules/secrets"

  name_prefix = local.name_prefix
  kms_key_arn = module.kms.key_arn
  tags        = local.common_tags
}

# --- 6. IAM Roles & GitHub Actions OIDC ---
module "iam" {
  source = "../../modules/iam"

  name_prefix             = local.name_prefix
  github_repository       = var.github_repository
  s3_materials_bucket_arn = module.s3.bucket_arn
  kms_key_arn             = module.kms.key_arn
  secret_arns = [
    module.secrets.database_secret_arn,
    module.secrets.jwt_secret_arn,
    module.secrets.gateway_secret_arn,
    module.secrets.internal_secret_arn,
    module.secrets.gemini_secret_arn
  ]
  tags = local.common_tags
}

# --- 7. Amazon RDS PostgreSQL 16 + pgvector ---
module "rds" {
  source = "../../modules/rds"

  name_prefix          = local.name_prefix
  db_subnet_group_name = module.network.db_subnet_group_name
  security_group_id    = module.security.rds_security_group_id
  database_name        = module.secrets.db_name
  master_username      = module.secrets.db_username
  master_password      = module.secrets.db_password
  kms_key_arn          = module.kms.key_arn
  instance_class       = "db.t4g.micro"
  allocated_storage    = 20
  multi_az             = false
  tags                 = local.common_tags
}

# --- 8. Amazon ElastiCache Redis ---
module "elasticache" {
  source = "../../modules/elasticache"

  name_prefix       = local.name_prefix
  subnet_group_name = module.network.elasticache_subnet_group_name
  security_group_id = module.security.elasticache_security_group_id
  node_type         = "cache.t4g.micro"
  port              = 6379
  tags              = local.common_tags
}

# --- 9. Amazon ECR Repositories ---
module "ecr" {
  source = "../../modules/ecr"

  repository_names = [
    "sagelms/web",
    "sagelms/gateway",
    "sagelms/auth-service",
    "sagelms/course-service",
    "sagelms/content-service",
    "sagelms/progress-service",
    "sagelms/assessment-service",
    "sagelms/challenge-service",
    "sagelms/ai-tutor-service"
  ]
  image_retention_count = 30
  tags                  = local.common_tags
}

# --- 10. Amazon ECS Cluster (Fargate) ---
module "ecs_cluster" {
  source = "../../modules/ecs-cluster"

  name_prefix = local.name_prefix
  tags        = local.common_tags
}

# --- 11. ECS Service Connect (CloudMap Namespace) ---
module "service_connect" {
  source = "../../modules/service-connect"

  name_prefix    = local.name_prefix
  namespace_name = "sagelms.local"
  tags           = local.common_tags
}

# --- 12. Application Load Balancer ---
module "alb" {
  source = "../../modules/alb"

  name_prefix       = local.name_prefix
  vpc_id            = module.network.vpc_id
  public_subnet_ids = module.network.public_subnet_ids
  security_group_id = module.security.alb_security_group_id
  certificate_arn   = var.certificate_arn
  tags              = local.common_tags
}

# --- 13. CloudWatch Observability ---
module "monitoring" {
  source = "../../modules/monitoring"

  name_prefix           = local.name_prefix
  ecs_cluster_name      = module.ecs_cluster.cluster_name
  alb_arn_suffix        = module.alb.alb_arn
  gateway_tg_arn_suffix = module.alb.gateway_target_group_arn
  retention_in_days     = 14
  alert_email           = var.alert_email
  rds_instance_id       = module.rds.id
  tags                  = local.common_tags
}

# ==============================================================================
# 14. Microservices deployed on ECS Fargate
# ==============================================================================

# --- Microservice: Web Frontend ---
module "svc_web" {
  source = "../../modules/ecs-service"

  name               = "web"
  cluster_id         = module.ecs_cluster.cluster_id
  cluster_name       = module.ecs_cluster.cluster_name
  cpu                = 256
  memory             = 512
  container_port     = 8080
  image_url          = "${module.ecr.repository_urls["sagelms/web"]}:latest"
  execution_role_arn = module.iam.ecs_task_execution_role_arn
  task_role_arn      = module.iam.ecs_default_task_role_arn
  subnet_ids         = module.network.private_app_subnet_ids
  security_group_ids = [module.security.ecs_security_group_id]
  target_group_arn   = module.alb.web_target_group_arn
  log_group_name     = "/ecs/${local.name_prefix}/web"
  aws_region         = var.aws_region
  tags               = local.common_tags
}

# --- Microservice: API Gateway ---
module "svc_gateway" {
  source = "../../modules/ecs-service"

  name               = "gateway"
  cluster_id         = module.ecs_cluster.cluster_id
  cluster_name       = module.ecs_cluster.cluster_name
  cpu                = 512
  memory             = 1024
  container_port     = 8080
  image_url          = "${module.ecr.repository_urls["sagelms/gateway"]}:latest"
  execution_role_arn = module.iam.ecs_task_execution_role_arn
  task_role_arn      = module.iam.ecs_default_task_role_arn
  subnet_ids         = module.network.private_app_subnet_ids
  security_group_ids = [module.security.ecs_security_group_id]
  target_group_arn   = module.alb.gateway_target_group_arn
  log_group_name     = "/ecs/${local.name_prefix}/gateway"
  aws_region         = var.aws_region
  enable_autoscaling = true
  max_capacity       = 3

  service_connect_namespace_arn = module.service_connect.namespace_arn

  environment = [
    { name = "AUTH_SERVICE_HOST", value = "auth-service" },
    { name = "AUTH_SERVICE_PORT", value = "8081" },
    { name = "COURSE_SERVICE_HOST", value = "course-service" },
    { name = "COURSE_SERVICE_PORT", value = "8082" },
    { name = "CONTENT_SERVICE_HOST", value = "content-service" },
    { name = "CONTENT_SERVICE_PORT", value = "8083" },
    { name = "PROGRESS_SERVICE_HOST", value = "progress-service" },
    { name = "PROGRESS_SERVICE_PORT", value = "8084" },
    { name = "ASSESSMENT_SERVICE_HOST", value = "assessment-service" },
    { name = "ASSESSMENT_SERVICE_PORT", value = "8085" },
    { name = "CHALLENGE_SERVICE_HOST", value = "challenge-service" },
    { name = "CHALLENGE_SERVICE_PORT", value = "8086" },
    { name = "AI_TUTOR_SERVICE_HOST", value = "ai-tutor-service" },
    { name = "AI_TUTOR_SERVICE_PORT", value = "8087" },
    { name = "REDIS_HOST", value = module.elasticache.endpoint },
    { name = "REDIS_PORT", value = tostring(module.elasticache.port) }
  ]

  secrets = [
    { name = "JWT_SECRET", valueFrom = "${module.secrets.jwt_secret_arn}:secret::" },
    { name = "GATEWAY_SHARED_SECRET", valueFrom = "${module.secrets.gateway_secret_arn}:secret::" }
  ]

  tags = local.common_tags
}

# --- Microservice: Auth Service ---
module "svc_auth" {
  source = "../../modules/ecs-service"

  name                           = "auth-service"
  cluster_id                     = module.ecs_cluster.cluster_id
  cluster_name                   = module.ecs_cluster.cluster_name
  cpu                            = 256
  memory                         = 512
  container_port                 = 8081
  image_url                      = "${module.ecr.repository_urls["sagelms/auth-service"]}:latest"
  execution_role_arn             = module.iam.ecs_task_execution_role_arn
  task_role_arn                  = module.iam.ecs_default_task_role_arn
  subnet_ids                     = module.network.private_app_subnet_ids
  security_group_ids             = [module.security.ecs_security_group_id]
  log_group_name                 = "/ecs/${local.name_prefix}/auth-service"
  aws_region                     = var.aws_region
  service_connect_namespace_arn  = module.service_connect.namespace_arn
  service_connect_discovery_name = "auth-service"

  environment = [
    { name = "DB_HOST", value = module.rds.address },
    { name = "DB_PORT", value = tostring(module.rds.port) },
    { name = "DB_NAME", value = module.secrets.db_name },
    { name = "REDIS_HOST", value = module.elasticache.endpoint },
    { name = "REDIS_PORT", value = tostring(module.elasticache.port) }
  ]

  secrets = [
    { name = "DB_USER", valueFrom = "${module.secrets.database_secret_arn}:username::" },
    { name = "DB_PASSWORD", valueFrom = "${module.secrets.database_secret_arn}:password::" },
    { name = "JWT_SECRET", valueFrom = "${module.secrets.jwt_secret_arn}:secret::" }
  ]

  tags = local.common_tags
}

# --- Microservice: Course Service ---
module "svc_course" {
  source = "../../modules/ecs-service"

  name                           = "course-service"
  cluster_id                     = module.ecs_cluster.cluster_id
  cluster_name                   = module.ecs_cluster.cluster_name
  cpu                            = 256
  memory                         = 512
  container_port                 = 8082
  image_url                      = "${module.ecr.repository_urls["sagelms/course-service"]}:latest"
  execution_role_arn             = module.iam.ecs_task_execution_role_arn
  task_role_arn                  = module.iam.ecs_default_task_role_arn
  subnet_ids                     = module.network.private_app_subnet_ids
  security_group_ids             = [module.security.ecs_security_group_id]
  log_group_name                 = "/ecs/${local.name_prefix}/course-service"
  aws_region                     = var.aws_region
  service_connect_namespace_arn  = module.service_connect.namespace_arn
  service_connect_discovery_name = "course-service"

  environment = [
    { name = "DB_HOST", value = module.rds.address },
    { name = "DB_PORT", value = tostring(module.rds.port) },
    { name = "DB_NAME", value = module.secrets.db_name },
    { name = "AUTH_SERVICE_HOST", value = "auth-service" },
    { name = "AUTH_SERVICE_PORT", value = "8081" }
  ]

  secrets = [
    { name = "DB_USER", valueFrom = "${module.secrets.database_secret_arn}:username::" },
    { name = "DB_PASSWORD", valueFrom = "${module.secrets.database_secret_arn}:password::" },
    { name = "GATEWAY_SHARED_SECRET", valueFrom = "${module.secrets.gateway_secret_arn}:secret::" },
    { name = "INTERNAL_API_SECRET", valueFrom = "${module.secrets.internal_secret_arn}:secret::" }
  ]

  tags = local.common_tags
}

# --- Microservice: Content Service (With S3 Task Role) ---
module "svc_content" {
  source = "../../modules/ecs-service"

  name                           = "content-service"
  cluster_id                     = module.ecs_cluster.cluster_id
  cluster_name                   = module.ecs_cluster.cluster_name
  cpu                            = 256
  memory                         = 512
  container_port                 = 8083
  image_url                      = "${module.ecr.repository_urls["sagelms/content-service"]}:latest"
  execution_role_arn             = module.iam.ecs_task_execution_role_arn
  task_role_arn                  = module.iam.ecs_content_task_role_arn
  subnet_ids                     = module.network.private_app_subnet_ids
  security_group_ids             = [module.security.ecs_security_group_id]
  log_group_name                 = "/ecs/${local.name_prefix}/content-service"
  aws_region                     = var.aws_region
  service_connect_namespace_arn  = module.service_connect.namespace_arn
  service_connect_discovery_name = "content-service"

  environment = [
    { name = "DB_HOST", value = module.rds.address },
    { name = "DB_PORT", value = tostring(module.rds.port) },
    { name = "DB_NAME", value = module.secrets.db_name },
    { name = "COURSE_SERVICE_HOST", value = "course-service" },
    { name = "COURSE_SERVICE_PORT", value = "8082" },
    { name = "STORAGE_PROVIDER", value = "s3" },
    { name = "S3_BUCKET", value = module.s3.bucket_name },
    { name = "AWS_REGION", value = var.aws_region },
    { name = "S3_KMS_KEY_ARN", value = module.kms.key_arn }
  ]

  secrets = [
    { name = "DB_USER", valueFrom = "${module.secrets.database_secret_arn}:username::" },
    { name = "DB_PASSWORD", valueFrom = "${module.secrets.database_secret_arn}:password::" },
    { name = "GATEWAY_SHARED_SECRET", valueFrom = "${module.secrets.gateway_secret_arn}:secret::" },
    { name = "INTERNAL_API_SECRET", valueFrom = "${module.secrets.internal_secret_arn}:secret::" }
  ]

  tags = local.common_tags
}

# --- Microservice: Progress Service ---
module "svc_progress" {
  source = "../../modules/ecs-service"

  name                           = "progress-service"
  cluster_id                     = module.ecs_cluster.cluster_id
  cluster_name                   = module.ecs_cluster.cluster_name
  cpu                            = 256
  memory                         = 512
  container_port                 = 8084
  image_url                      = "${module.ecr.repository_urls["sagelms/progress-service"]}:latest"
  execution_role_arn             = module.iam.ecs_task_execution_role_arn
  task_role_arn                  = module.iam.ecs_default_task_role_arn
  subnet_ids                     = module.network.private_app_subnet_ids
  security_group_ids             = [module.security.ecs_security_group_id]
  log_group_name                 = "/ecs/${local.name_prefix}/progress-service"
  aws_region                     = var.aws_region
  service_connect_namespace_arn  = module.service_connect.namespace_arn
  service_connect_discovery_name = "progress-service"

  environment = [
    { name = "DB_HOST", value = module.rds.address },
    { name = "DB_PORT", value = tostring(module.rds.port) },
    { name = "DB_NAME", value = module.secrets.db_name }
  ]

  secrets = [
    { name = "DB_USER", valueFrom = "${module.secrets.database_secret_arn}:username::" },
    { name = "DB_PASSWORD", valueFrom = "${module.secrets.database_secret_arn}:password::" },
    { name = "GATEWAY_SHARED_SECRET", valueFrom = "${module.secrets.gateway_secret_arn}:secret::" }
  ]

  tags = local.common_tags
}

# --- Microservice: Assessment Service ---
module "svc_assessment" {
  source = "../../modules/ecs-service"

  name                           = "assessment-service"
  cluster_id                     = module.ecs_cluster.cluster_id
  cluster_name                   = module.ecs_cluster.cluster_name
  cpu                            = 256
  memory                         = 512
  container_port                 = 8085
  image_url                      = "${module.ecr.repository_urls["sagelms/assessment-service"]}:latest"
  execution_role_arn             = module.iam.ecs_task_execution_role_arn
  task_role_arn                  = module.iam.ecs_default_task_role_arn
  subnet_ids                     = module.network.private_app_subnet_ids
  security_group_ids             = [module.security.ecs_security_group_id]
  log_group_name                 = "/ecs/${local.name_prefix}/assessment-service"
  aws_region                     = var.aws_region
  service_connect_namespace_arn  = module.service_connect.namespace_arn
  service_connect_discovery_name = "assessment-service"

  environment = [
    { name = "DB_HOST", value = module.rds.address },
    { name = "DB_PORT", value = tostring(module.rds.port) },
    { name = "DB_NAME", value = module.secrets.db_name }
  ]

  secrets = [
    { name = "DB_USER", valueFrom = "${module.secrets.database_secret_arn}:username::" },
    { name = "DB_PASSWORD", valueFrom = "${module.secrets.database_secret_arn}:password::" },
    { name = "GATEWAY_SHARED_SECRET", valueFrom = "${module.secrets.gateway_secret_arn}:secret::" }
  ]

  tags = local.common_tags
}

# --- Microservice: Challenge Service ---
module "svc_challenge" {
  source = "../../modules/ecs-service"

  name                           = "challenge-service"
  cluster_id                     = module.ecs_cluster.cluster_id
  cluster_name                   = module.ecs_cluster.cluster_name
  cpu                            = 256
  memory                         = 512
  container_port                 = 8086
  image_url                      = "${module.ecr.repository_urls["sagelms/challenge-service"]}:latest"
  execution_role_arn             = module.iam.ecs_task_execution_role_arn
  task_role_arn                  = module.iam.ecs_default_task_role_arn
  subnet_ids                     = module.network.private_app_subnet_ids
  security_group_ids             = [module.security.ecs_security_group_id]
  log_group_name                 = "/ecs/${local.name_prefix}/challenge-service"
  aws_region                     = var.aws_region
  service_connect_namespace_arn  = module.service_connect.namespace_arn
  service_connect_discovery_name = "challenge-service"

  environment = [
    { name = "DB_HOST", value = module.rds.address },
    { name = "DB_PORT", value = tostring(module.rds.port) },
    { name = "DB_NAME", value = module.secrets.db_name }
  ]

  secrets = [
    { name = "DB_USER", valueFrom = "${module.secrets.database_secret_arn}:username::" },
    { name = "DB_PASSWORD", valueFrom = "${module.secrets.database_secret_arn}:password::" },
    { name = "GATEWAY_SHARED_SECRET", valueFrom = "${module.secrets.gateway_secret_arn}:secret::" }
  ]

  tags = local.common_tags
}

# --- Microservice: AI Tutor Service (FastAPI / Python) ---
module "svc_ai_tutor" {
  source = "../../modules/ecs-service"

  name                           = "ai-tutor-service"
  cluster_id                     = module.ecs_cluster.cluster_id
  cluster_name                   = module.ecs_cluster.cluster_name
  cpu                            = 256
  memory                         = 512
  container_port                 = 8087
  image_url                      = "${module.ecr.repository_urls["sagelms/ai-tutor-service"]}:latest"
  execution_role_arn             = module.iam.ecs_task_execution_role_arn
  task_role_arn                  = module.iam.ecs_default_task_role_arn
  subnet_ids                     = module.network.private_app_subnet_ids
  security_group_ids             = [module.security.ecs_security_group_id]
  log_group_name                 = "/ecs/${local.name_prefix}/ai-tutor-service"
  aws_region                     = var.aws_region
  service_connect_namespace_arn  = module.service_connect.namespace_arn
  service_connect_discovery_name = "ai-tutor-service"

  environment = [
    { name = "DB_HOST", value = module.rds.address },
    { name = "DB_PORT", value = tostring(module.rds.port) },
    { name = "DB_NAME", value = module.secrets.db_name },
    { name = "REDIS_URL", value = module.elasticache.url },
    { name = "GOOGLE_MODEL", value = "gemini-3.0-flash" },
    { name = "AI_TUTOR_TEMPERATURE", value = "0.2" }
  ]

  secrets = [
    { name = "DB_USER", valueFrom = "${module.secrets.database_secret_arn}:username::" },
    { name = "DB_PASSWORD", valueFrom = "${module.secrets.database_secret_arn}:password::" },
    { name = "GOOGLE_API_KEY", valueFrom = "${module.secrets.gemini_secret_arn}:api_key::" },
    { name = "GATEWAY_SHARED_SECRET", valueFrom = "${module.secrets.gateway_secret_arn}:secret::" }
  ]

  tags = local.common_tags
}
