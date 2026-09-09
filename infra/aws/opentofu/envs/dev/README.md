# SageLMS AWS Dev Environment

Môi trường phát triển chính thức của SageLMS chạy hoàn toàn trên AWS.

## Các thành phần được khởi tạo

1. **Network:** VPC 2 AZs, 2 Public Subnets, 2 Private App Subnets, 2 Private Data Subnets, 1 NAT Gateway, 1 Internet Gateway.
2. **Security:** 4 Security Groups (ALB, ECS Fargate, RDS PostgreSQL, ElastiCache Redis) tuân thủ least-privilege.
3. **KMS:** Customer Managed Key (CMK) với key rotation cho SSE-KMS.
4. **S3:** Bucket tài liệu học liệu với SSE-KMS và Block Public Access.
5. **Secrets Manager:** Quản lý mật khẩu database, JWT secret, gateway secret, internal secret, Gemini API key.
6. **IAM:** GitHub Actions OIDC Provider, Deploy Role, ECS Task Execution Role, và Content Service Task Role.
7. **Database & Cache:** Amazon RDS PostgreSQL 16 (hỗ trợ `pgvector`) và Amazon ElastiCache Redis trong Private Data Subnets.
8. **ECR:** 9 ECR Repositories với image scanning on push và lifecycle policy 30 versions.
9. **Compute:** ECS Fargate Cluster và 9 ECS Services (Web, Gateway, Auth, Course, Content, Progress, Assessment, Challenge, AI Tutor).
10. **Service Discovery:** ECS Service Connect namespace `sagelms.local`.
11. **Load Balancer:** Public ALB phân luồng `/api/v1/*` về Gateway và `/*` về Web SPA.
12. **Observability:** CloudWatch Log Groups cho 9 microservices, 3 Metric Alarms quan trọng và CloudWatch Operations Dashboard.

## Hướng dẫn triển khai

```bash
# 1. Khởi tạo
tofu init -backend=false # hoặc cấu hình S3 backend trong backend.tf rồi chạy tofu init

# 2. Xem kế hoạch thay đổi
tofu plan

# 3. Áp dụng hạ tầng
tofu apply
```
