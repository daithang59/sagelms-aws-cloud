# SageLMS AWS Infrastructure as Code (OpenTofu)

Thư mục này quản lý toàn bộ hạ tầng AWS của dự án SageLMS sử dụng OpenTofu.

## Cấu trúc thư mục

```text
infra/aws/opentofu/
├── bootstrap/          # Khởi tạo S3 remote state bucket & DynamoDB lock table
├── modules/            # Các Terraform/OpenTofu modules tái sử dụng
│   ├── network/        # VPC 2 AZs, Public/Private App/Private Data Subnets, IGW, NAT Gateway
│   ├── security/       # Security Groups (ALB, ECS, RDS, ElastiCache)
│   ├── iam/            # GitHub Actions OIDC, ECS Task Execution Role, ECS Task Roles
│   ├── secrets/        # AWS Secrets Manager credentials
│   ├── kms/            # KMS Customer Managed Key cho S3 & Secrets
│   ├── s3/             # S3 Bucket lưu học liệu cho Content Service (SSE-KMS)
│   ├── rds/            # Amazon RDS for PostgreSQL 16 + pgvector
│   ├── elasticache/    # Amazon ElastiCache (Redis)
│   ├── ecr/            # 9 ECR Repositories cho các microservices
│   ├── ecs-cluster/    # ECS Cluster với Fargate runtime
│   ├── service-connect/# ECS Service Connect namespace sagelms.local
│   ├── ecs-service/    # Task Definitions & ECS Services
│   ├── alb/            # Application Load Balancer, Listener, Target Groups
│   └── monitoring/     # CloudWatch Log Groups, Metrics, Alarms, Dashboard
└── envs/
    └── dev/            # Môi trường dev chính thức
```

## Quy ước đặt tên (Naming convention)

Tất cả resource tuân theo pattern:
`sagelms-dev-<component>` (ví dụ: `sagelms-dev-vpc`, `sagelms-dev-alb`, `sagelms-dev-ecs`).

## Tags chuẩn

```hcl
Project     = "SageLMS"
Environment = "dev"
ManagedBy   = "OpenTofu"
Owner       = "SageLMS"
Purpose     = "aws-migration"
```
