# SageLMS AWS Migration Plan

> **Mục tiêu:** Tạo một phiên bản SageLMS mới chạy theo kiến trúc AWS-native trên Amazon ECS/Fargate, giữ nguyên application/microservices cốt lõi nhưng thay toàn bộ cloud runtime, infrastructure, secret management, registry, database/cache managed service, observability và deployment flow từ GCP/GKE sang AWS.
>
> **Định hướng CV:** Project này phải chứng minh rõ năng lực **Cloud Engineer Fresher**: VPC, IAM, ECS/Fargate, ALB, ECR, RDS, ElastiCache, S3/KMS, Secrets Manager, CloudWatch, Auto Scaling, GitHub Actions OIDC và Infrastructure as Code.
>
> **Nguyên tắc quan trọng:** Không chỉ đổi tên GCP → AWS trong README. Chỉ claim những gì **đã triển khai thật, chạy được và có evidence**.

---

## 0. Trạng thái SageLMS hiện tại

Repo gốc hiện tại:

```text
https://github.com/daithang59/sagelms
```

### 0.1 Application hiện có

SageLMS hiện là hệ thống LMS theo kiến trúc microservices, gồm:

| Thành phần | Path | Port | Runtime hiện tại |
|---|---|---:|---|
| Web SPA | `apps/web` | 3000/80 | React/Vite/Nginx |
| API Gateway | `services/gateway` | 8080 | Spring Cloud Gateway |
| Auth Service | `services/auth-service` | 8081 | Spring Boot |
| Course Service | `services/course-service` | 8082 | Spring Boot |
| Content Service | `services/content-service` | 8083 | Spring Boot |
| Progress Service | `services/progress-service` | 8084 | Spring Boot |
| Assessment Service | `services/assessment-service` | 8085 | Spring Boot |
| Challenge Service | `services/challenge-service` | 8086 | Spring Boot |
| AI Tutor Service | `services/ai-tutor-service` | 8087 | FastAPI/Python |
| Worker | `services/worker` | N/A | Spring Boot/background jobs |

### 0.2 Data layer hiện tại

```text
PostgreSQL 16 + pgvector
Redis 7
Schema-per-service
Flyway / Alembic migrations
```

### 0.3 Cloud runtime hiện tại

```text
GCP
├── GKE
├── GCP VPC / Subnet / Cloud NAT
├── Google Secret Manager
├── GCS
├── CloudNativePG
├── Memorystore Redis
├── Workload Identity
└── Cloudflare Tunnel

Kubernetes
├── Kustomize
├── FluxCD
├── External Secrets Operator
├── ingress-nginx
├── Harbor
└── monitoring manifests
```

### 0.4 CI/CD hiện tại

Các workflow quan trọng:

```text
.github/workflows/
├── ci-pr.yml
├── cd-main.yml
├── infra-plan.yml
└── post-deploy-check.yml
```

Flow hiện tại:

```text
PR
 ↓
CI validation / test / scan
 ↓
Merge main
 ↓
Build Docker images
 ↓
Trivy + SBOM
 ↓
Push Harbor
 ↓
Cosign sign / attest / verify
 ↓
Update Kustomize digest
 ↓
Open deploy PR
 ↓
FluxCD
 ↓
GKE rollout
 ↓
Post-deploy smoke test
```

`cd-main.yml` hiện có deployable services:

```text
web
gateway
auth-service
course-service
content-service
progress-service
assessment-service
challenge-service
ai-tutor-service
```

`worker` hiện không nằm trong danh sách deploy chính. Vì vậy AWS MVP cũng **không nên ép deploy worker** trước khi xác nhận worker thực sự cần cho luồng runtime.

---

# 1. Mục tiêu kiến trúc AWS

## 1.1 Kiến trúc đích

```text
                              GitHub
                                 |
                      +----------+----------+
                      |                     |
                 CI / Security          OpenTofu
                      |                     |
              GitHub Actions OIDC           |
                      |                     |
                      v                     v
                 Amazon ECR          AWS Infrastructure
                      |
                      |
                  ECS Deploy
                      |
                      v

                         Internet
                            |
                        Route 53
                            |
                           ACM
                            |
                      HTTPS :443
                            |
                    Application Load
                       Balancer
                     /            \
                    /              \
               Web Target      Gateway Target
                   |                |
                   v                v
        +-------------------------------------------------+
        |                   AWS VPC                       |
        |                                                 |
        |  Public Subnets - AZ A / AZ B                   |
        |  ---------------------------------------------  |
        |               ALB                               |
        |                                                 |
        |  Private App Subnets - AZ A / AZ B              |
        |  ---------------------------------------------  |
        |               ECS Cluster                       |
        |               Fargate                           |
        |                                                 |
        |   Web Service          Gateway Service          |
        |                              |                  |
        |                    ECS Service Connect           |
        |                              |                  |
        |      +----------+------------+-------------+     |
        |      |          |            |             |     |
        |     Auth      Course       Content       Progress |
        |      |          |            |             |     |
        | Assessment   Challenge    AI Tutor       Worker*  |
        |                                                 |
        |  Private Data Subnets - AZ A / AZ B             |
        |  ---------------------------------------------  |
        |     RDS PostgreSQL       ElastiCache Redis       |
        |        + pgvector                                |
        |                                                 |
        +-------------------------------------------------+
                    |                 |
                    |                 |
             Secrets Manager       S3 + KMS
                    |
              IAM Task Roles

                    |
              CloudWatch
        Logs / Metrics / Alarms

* Worker chỉ deploy nếu xác nhận có runtime use case thật.
```

---

# 2. Quyết định kiến trúc

## 2.1 Runtime container

**Chọn: Amazon ECS + AWS Fargate**

Không dùng EKS cho SageLMS AWS vì:

1. DocVault đã chứng minh EKS/Kubernetes.
2. SageLMS cần chứng minh khả năng sử dụng AWS managed services.
3. ECS/Fargate giúp project khác biệt rõ với DocVault.
4. Giảm phần Kubernetes administration không cần thiết.
5. Tạo nhiều interview hooks đúng Cloud Engineer:
   - ECS Service vs Task
   - Task Definition
   - Fargate
   - ALB
   - Service Connect
   - Task Role / Execution Role
   - Auto Scaling
   - ECR
   - CloudWatch

---

## 2.2 Region

Default:

```text
AWS Region: ap-southeast-1
Region name: Singapore
```

Tất cả resource AWS của môi trường demo nên nằm trong **một Region** để đơn giản hóa quản lý, chi phí và troubleshooting.

---

## 2.3 Availability Zones

Mục tiêu:

```text
2 Availability Zones
```

Ví dụ:

```text
ap-southeast-1a
ap-southeast-1b
```

Không hardcode AZ ID nếu account mapping có thể khác. OpenTofu nên lấy AZ available bằng data source hoặc input.

---

## 2.4 Frontend

### MVP

Giữ web container:

```text
React build
   ↓
Nginx container
   ↓
ECS Fargate
   ↓
ALB
```

Lý do:

- Repo hiện đã có Dockerfile/Nginx runtime.
- Migration nhanh hơn.
- Không làm scope phình ngay từ đầu.

### Optional optimization

Sau khi AWS MVP hoàn chỉnh:

```text
React static build
   ↓
S3
   ↓
CloudFront
```

Chỉ thực hiện nếu cần thêm một bài học AWS rõ ràng. Không phải blocker.

---

## 2.5 Database

Thay:

```text
CloudNativePG on GKE
```

bằng:

```text
Amazon RDS for PostgreSQL
```

Mục tiêu:

```text
PostgreSQL 16
pgvector
encrypted storage
private subnet
automated backups
security group restricted to ECS
```

MVP không cần claim Multi-AZ nếu chưa triển khai.

---

## 2.6 Redis

Thay:

```text
GCP Memorystore
```

bằng:

```text
Amazon ElastiCache
```

Redis/Valkey-compatible runtime tùy lựa chọn cuối cùng.

MVP:

```text
private subnet
security group only from ECS
no public endpoint
```

---

## 2.7 Container registry

Thay:

```text
Harbor
```

bằng:

```text
Amazon ECR
```

Mỗi deployable service có một repository riêng.

Ví dụ:

```text
sagelms/web
sagelms/gateway
sagelms/auth-service
sagelms/course-service
sagelms/content-service
sagelms/progress-service
sagelms/assessment-service
sagelms/challenge-service
sagelms/ai-tutor-service
```

---

## 2.8 Service discovery

Chọn:

```text
Amazon ECS Service Connect
```

Mục tiêu:

```text
Gateway
  |
  ├── auth-service:8081
  ├── course-service:8082
  ├── content-service:8083
  ├── progress-service:8084
  ├── assessment-service:8085
  ├── challenge-service:8086
  └── ai-tutor-service:8087
```

Không hardcode private IP của task.

---

## 2.9 Secret management

Thay:

```text
Google Secret Manager + External Secrets Operator
```

bằng:

```text
AWS Secrets Manager + ECS Task Definition secret injection
```

Không cần ESO trên ECS.

---

## 2.10 IAM workload identity

Thay:

```text
GKE Workload Identity
```

bằng:

```text
ECS Task Role
```

Phải phân biệt rõ:

```text
Task Execution Role
```

và:

```text
Task Role
```

### Task Execution Role

ECS/Fargate dùng để:

```text
Pull image từ ECR
Send logs tới CloudWatch
Resolve secret referenced lúc task startup nếu cần
```

### Task Role

Application bên trong container dùng để:

```text
S3 PutObject/GetObject
KMS Encrypt/Decrypt/DataKey
AWS APIs khác nếu service cần
```

Không dùng một role quyền lớn cho toàn bộ service nếu không cần.

---

# 3. Mapping GCP → AWS

| GCP/GKE hiện tại | AWS target | Hành động |
|---|---|---|
| GKE | ECS/Fargate | Replace |
| Kubernetes Deployment | ECS Task Definition + Service | Replace |
| Kubernetes Service | ECS Service Connect / ALB | Replace |
| ingress-nginx | ALB | Replace |
| Cloudflare Tunnel | ALB + Route53 + ACM | Replace |
| Harbor | ECR | Replace |
| GCS | S3 | Replace |
| Google Secret Manager | AWS Secrets Manager | Replace |
| External Secrets Operator | ECS secret injection | Remove |
| CloudNativePG | RDS PostgreSQL | Replace |
| Memorystore Redis | ElastiCache | Replace |
| GCP Workload Identity | ECS Task Role | Replace |
| GitHub GCP WIF | GitHub OIDC → AWS IAM Role | Replace |
| GKE/Kustomize | ECS Task Definitions | Replace |
| FluxCD | GitHub Actions → ECS Deploy | Replace |
| GCP Cloud NAT | AWS NAT Gateway | Replace |
| GCP VPC | AWS VPC | Replace |
| OpenTofu GCP modules | OpenTofu AWS modules | Rewrite |
| Prometheus/Grafana | CloudWatch | Replace for AWS project |
| Trivy | Trivy | Keep |
| SBOM CycloneDX | SBOM CycloneDX | Keep |
| Cosign | Cosign | Keep |
| Gitleaks | Gitleaks | Keep |
| Checkov | Checkov | Keep |
| GitHub Actions | GitHub Actions | Keep |
| Docker Compose local | Docker Compose local | Keep |
| React/Spring/FastAPI | React/Spring/FastAPI | Keep |

---

# 4. Phạm vi project

## 4.1 MUST HAVE

Project chỉ được xem là migration hoàn chỉnh khi có:

- [ ] AWS VPC.
- [ ] 2 AZ.
- [ ] Public subnet cho ALB.
- [ ] Private app subnet cho ECS.
- [ ] Private data subnet cho RDS/Redis.
- [ ] ECS Fargate.
- [ ] ECR.
- [ ] ALB.
- [ ] RDS PostgreSQL.
- [ ] ElastiCache.
- [ ] Secrets Manager.
- [ ] IAM Task Role.
- [ ] IAM Task Execution Role.
- [ ] S3.
- [ ] KMS.
- [ ] CloudWatch Logs.
- [ ] CloudWatch Metrics/Alarm tối thiểu.
- [ ] GitHub Actions OIDC → AWS.
- [ ] OpenTofu.
- [ ] CI build/test/scan.
- [ ] CD push ECR + ECS deploy.
- [ ] Smoke test.
- [ ] Evidence.
- [ ] Cleanup/destroy procedure.

---

## 4.2 SHOULD HAVE

- [ ] ECS Service Connect.
- [ ] HTTPS với ACM.
- [ ] Route53 custom domain.
- [ ] ECS Auto Scaling.
- [ ] CloudWatch dashboard.
- [ ] S3 versioning.
- [ ] ECR lifecycle policy.
- [ ] RDS automated backups.
- [ ] ALB access logging nếu hợp lý.
- [ ] GitHub Environment approval cho infra apply.
- [ ] Deployment rollback procedure.

---

## 4.3 OPTIONAL

Chỉ làm sau MVP:

- [ ] Frontend S3 + CloudFront.
- [ ] Amazon Bedrock thay Gemini.
- [ ] VPC endpoints.
- [ ] RDS Multi-AZ.
- [ ] ElastiCache HA.
- [ ] ECS desired count > 1 cho nhiều service.
- [ ] AWS WAF.
- [ ] X-Ray / OpenTelemetry.
- [ ] ECS deployment circuit breaker/advanced deployment.
- [ ] Blue/green deployment.
- [ ] AWS Backup.
- [ ] CloudTrail/Config mở rộng.

Không thêm chỉ để CV có nhiều keyword.

---

# 5. Repo mới

## 5.1 Tạo repo mới

Gợi ý tên:

```text
sagelms-aws
```

hoặc:

```text
sagelms-aws-cloud
```

Không sửa trực tiếp repo đồ án GCP gốc.

---

## 5.2 Initial branch

```bash
git checkout -b feat/aws-migration
```

Sau khi baseline được xác nhận mới chia PR nhỏ.

---

## 5.3 Không xóa GCP ngay

Ban đầu:

```text
infra/
├── aws/
├── docker/
└── legacy-gcp/
```

Hoặc giữ nguyên:

```text
infra/k8s/
infra/opentofu/
```

trong vài PR đầu để đối chiếu.

Chỉ archive/remove GCP sau khi AWS runtime end-to-end pass.

---

# 6. Cấu trúc repo mục tiêu

```text
sagelms-aws/
│
├── apps/
│   └── web/
│
├── services/
│   ├── gateway/
│   ├── auth-service/
│   ├── course-service/
│   ├── content-service/
│   ├── progress-service/
│   ├── assessment-service/
│   ├── challenge-service/
│   ├── ai-tutor-service/
│   └── worker/
│
├── infra/
│   │
│   ├── docker/
│   │   └── docker-compose.yml
│   │
│   ├── aws/
│   │   └── opentofu/
│   │       │
│   │       ├── bootstrap/
│   │       │   ├── main.tf
│   │       │   ├── variables.tf
│   │       │   ├── outputs.tf
│   │       │   └── README.md
│   │       │
│   │       ├── modules/
│   │       │   ├── network/
│   │       │   ├── security/
│   │       │   ├── ecr/
│   │       │   ├── ecs-cluster/
│   │       │   ├── ecs-service/
│   │       │   ├── service-connect/
│   │       │   ├── alb/
│   │       │   ├── rds/
│   │       │   ├── elasticache/
│   │       │   ├── s3/
│   │       │   ├── kms/
│   │       │   ├── secrets/
│   │       │   ├── iam/
│   │       │   └── monitoring/
│   │       │
│   │       └── envs/
│   │           └── dev/
│   │               ├── main.tf
│   │               ├── providers.tf
│   │               ├── backend.tf
│   │               ├── variables.tf
│   │               ├── locals.tf
│   │               ├── outputs.tf
│   │               └── terraform.tfvars.example
│   │
│   └── legacy-gcp/
│
├── contracts/
├── docs/
│   ├── architecture/
│   │   ├── aws-overview.md
│   │   ├── network-flow.md
│   │   ├── iam-model.md
│   │   └── service-connect.md
│   │
│   ├── migration/
│   │   ├── migration-log.md
│   │   ├── decisions.md
│   │   └── known-limitations.md
│   │
│   ├── runbooks/
│   │   ├── ecs-task-failure.md
│   │   ├── alb-unhealthy-target.md
│   │   ├── rds-connectivity.md
│   │   ├── secret-access-denied.md
│   │   └── rollback.md
│   │
│   └── evidence/
│
├── reports/
│   ├── trivy/
│   ├── sbom/
│   ├── cosign/
│   ├── infra/
│   └── post-deploy/
│
├── scripts/
│   ├── aws/
│   │   ├── smoke-test.sh
│   │   ├── verify-ecs.sh
│   │   ├── verify-rds.sh
│   │   ├── verify-s3.sh
│   │   └── cleanup-check.sh
│   └── local/
│
├── .github/
│   ├── workflows/
│   │   ├── ci-pr.yml
│   │   ├── cd-aws.yml
│   │   ├── infra-plan-aws.yml
│   │   └── post-deploy-aws.yml
│   └── path-filters.yml
│
├── .env.example
├── README.md
└── AWS_MIGRATION_PLAN.md
```

---

# 7. Naming convention

Dùng prefix thống nhất:

```text
sagelms-dev-*
```

Ví dụ:

```text
sagelms-dev-vpc
sagelms-dev-alb
sagelms-dev-ecs
sagelms-dev-rds
sagelms-dev-redis
sagelms-dev-materials
```

---

# 8. Tagging convention

Mọi resource hỗ trợ tags:

```hcl
Project     = "SageLMS"
Environment = "dev"
ManagedBy   = "OpenTofu"
Owner       = "SageLMS"
Purpose     = "aws-migration"
```

Không ghi dữ liệu cá nhân vào tag.

---

# 9. Phase 0 — Clone/copy và baseline

## 9.1 Mục tiêu

Trước khi đụng AWS, chứng minh application gốc chạy local.

### Checklist

- [ ] Repo mới được tạo.
- [ ] Commit history giữ lại hoặc copy sạch tùy mục đích.
- [ ] `.env.example` không chứa secret thật.
- [ ] Docker Compose chạy.
- [ ] Web load được.
- [ ] Gateway chạy.
- [ ] Auth chạy.
- [ ] Course chạy.
- [ ] Content chạy.
- [ ] Progress chạy.
- [ ] Assessment chạy.
- [ ] Challenge chạy.
- [ ] AI Tutor chạy ở phạm vi hiện tại.
- [ ] PostgreSQL healthy.
- [ ] Redis healthy.
- [ ] Migration DB pass.
- [ ] Health endpoint được xác nhận.
- [ ] CI hiện tại pass.

### Acceptance Criteria

```text
docker compose up
```

sau đó có thể thực hiện smoke test local.

---

# 10. Phase 1 — Application portability audit

Mục tiêu: app không phụ thuộc trực tiếp vào GKE/Kubernetes để chạy.

---

## 10.1 Chuẩn hóa environment variables

Tạo một bảng config duy nhất.

Ví dụ:

```text
APP_ENV
DB_HOST
DB_PORT
DB_NAME
DB_USER
DB_PASSWORD
REDIS_HOST
REDIS_PORT
JWT_SECRET
GATEWAY_SHARED_SECRET
INTERNAL_API_SECRET
AWS_REGION
S3_BUCKET
S3_KMS_KEY_ARN
GEMINI_API_KEY
```

Không hardcode:

```text
localhost
postgres
redis
*.svc.cluster.local
GKE namespace names
GCP project ID
GCS bucket
```

trong code production path.

---

## 10.2 Chuẩn hóa service URLs

Gateway nên sử dụng env vars hoặc Service Connect names.

Ví dụ:

```text
AUTH_SERVICE_HOST=auth-service
AUTH_SERVICE_PORT=8081
```

Tương tự các backend còn lại.

### Acceptance Criteria

Không service nào cần biết ECS task IP.

---

## 10.3 Health checks

Mỗi service phải có endpoint rõ.

Spring Boot:

```text
/actuator/health
```

Web:

```text
/healthz
```

FastAPI:

```text
/health
```

Nếu endpoint hiện khác thì giữ endpoint thực tế nhưng document rõ.

---

## 10.4 Container logging

Application log ra:

```text
STDOUT
STDERR
```

Không phụ thuộc log file local trong container.

CloudWatch sẽ thu log qua ECS log driver.

---

## 10.5 Graceful shutdown

Kiểm tra service xử lý SIGTERM đúng để ECS rolling deployment không làm request fail không cần thiết.

Mức tối thiểu:

- [ ] Java shutdown graceful.
- [ ] FastAPI process shutdown đúng.
- [ ] Health check chuyển trạng thái hợp lý.
- [ ] ECS stop timeout được cấu hình hợp lý nếu cần.

---

# 11. Phase 1B — Content storage migration

Đây là phần application cần migration rõ nhất nếu file upload hiện lưu local volume.

## 11.1 Target

```text
Content Service
      |
      | AWS SDK
      v
 Amazon S3
      |
    SSE-KMS
```

Metadata vẫn ở PostgreSQL.

File/object thật nằm S3.

---

## 11.2 Storage abstraction

Thiết kế:

```text
StorageService
├── LocalStorageService
└── S3StorageService
```

Local Docker:

```text
STORAGE_PROVIDER=local
```

AWS:

```text
STORAGE_PROVIDER=s3
```

---

## 11.3 S3 operations tối thiểu

Content Service:

```text
PutObject
GetObject
DeleteObject
```

nếu feature cần.

Không cấp:

```text
s3:*
```

---

## 11.4 KMS

Bucket dùng:

```text
SSE-KMS
```

Task Role của Content Service chỉ được dùng đúng bucket/key cần thiết.

---

## 11.5 Optional presigned URL

Không phải MVP.

Có thể thêm sau:

```text
Client
   |
Content Service
   |
Generate presigned URL
   |
Client upload/download trực tiếp S3
```

---

# 12. Phase 2 — AWS bootstrap

## 12.1 OpenTofu provider

Cấu hình AWS provider.

Default:

```text
ap-southeast-1
```

Không hardcode credentials.

---

## 12.2 Remote state

Tạo bootstrap riêng cho remote state.

Mục tiêu:

```text
S3 bucket
├── versioning
├── encryption
└── block public access
```

State bucket không được chứa application secret ngoài những gì OpenTofu cần quản lý.

Không commit:

```text
*.tfstate
*.tfstate.backup
```

---

## 12.3 Bootstrap workflow

Có thể bootstrap lần đầu local bằng profile an toàn.

Sau đó migration sang GitHub OIDC cho CI.

---

# 13. Phase 3 — Network foundation

## 13.1 VPC

Ví dụ:

```text
10.20.0.0/16
```

Không bắt buộc giữ CIDR này nếu conflict.

---

## 13.2 Subnet layout

### AZ A

```text
Public       10.20.1.0/24
Private App  10.20.11.0/24
Private Data 10.20.21.0/24
```

### AZ B

```text
Public       10.20.2.0/24
Private App  10.20.12.0/24
Private Data 10.20.22.0/24
```

---

## 13.3 Internet Gateway

Public route:

```text
0.0.0.0/0
   |
Internet Gateway
```

---

## 13.4 NAT strategy

### MVP

Có thể dùng:

```text
1 NAT Gateway
```

để giảm độ phức tạp của demo.

### Production-style extension

```text
1 NAT Gateway / AZ
```

Không claim full AZ-independent egress nếu MVP chỉ có một NAT.

---

## 13.5 Vì sao ECS private cần outbound

ECS tasks có thể cần:

- pull artifact/runtime dependency trong một số flow;
- gọi external Gemini API;
- gọi endpoint internet ngoài AWS;
- các tác vụ application cần outbound.

ECR/CloudWatch/Secrets có thể tối ưu bằng VPC endpoints sau.

---

# 14. Phase 3B — Security Groups

## 14.1 ALB Security Group

Inbound:

```text
80 from 0.0.0.0/0   → redirect HTTPS
443 from 0.0.0.0/0
```

Outbound:

```text
to ECS SG on required application ports
```

---

## 14.2 ECS Security Group

Inbound:

```text
Gateway/Web:
only from ALB SG
```

Internal services:

```text
only required east-west traffic from ECS/service traffic
```

Không mở toàn Internet.

---

## 14.3 RDS Security Group

Inbound:

```text
5432 only from ECS SG
```

---

## 14.4 ElastiCache Security Group

Inbound:

```text
6379 only from ECS SG
```

---

## 14.5 Security validation

Negative test:

```text
Internet → RDS = FAIL
Internet → Redis = FAIL
Internet → private ECS task = FAIL
```

---

# 15. Phase 4 — IAM

## 15.1 GitHub OIDC Provider

Tạo IAM OIDC provider cho:

```text
https://token.actions.githubusercontent.com
```

Audience:

```text
sts.amazonaws.com
```

---

## 15.2 GitHub Infra Role

Ví dụ:

```text
sagelms-github-infra-role
```

Chỉ workflow/repo/branch/environment được phép assume.

Không trust wildcard toàn bộ GitHub.

---

## 15.3 GitHub Deploy Role

Ví dụ:

```text
sagelms-github-deploy-role
```

Quyền cần thiết:

```text
ECR push
ECS register task definition
ECS update service
iam:PassRole cho đúng ECS roles
read deployment status
```

Không dùng AdministratorAccess cho workflow lâu dài.

---

## 15.4 ECS Task Execution Role

Dùng cho ECS platform:

```text
ECR pull
CloudWatch Logs
Secrets Manager references nếu task definition cần
```

---

## 15.5 ECS Task Roles

Nên tách theo service nếu quyền khác nhau.

### Content Service

```text
S3 object access
KMS use
```

### AI Tutor

Nếu chỉ gọi Gemini qua Internet:

```text
Không cần AWS API permission đặc biệt
```

trừ khi secret runtime/application code gọi AWS API.

### Các service khác

Không cấp S3/KMS nếu không cần.

---

# 16. Phase 5 — Secrets Manager

## 16.1 Secret inventory

Ví dụ:

```text
/sagelms/dev/database
/sagelms/dev/jwt
/sagelms/dev/gateway
/sagelms/dev/internal
/sagelms/dev/gemini
```

Có thể dùng JSON secret:

```json
{
  "username": "sagelms",
  "password": "..."
}
```

---

## 16.2 Không lưu secret trong

- [ ] Git.
- [ ] Docker image.
- [ ] `.env` commit.
- [ ] OpenTofu code plaintext.
- [ ] GitHub repository variable.
- [ ] ECS Task Definition environment plaintext nếu là sensitive.

---

# 17. Phase 6 — KMS

Tối thiểu dùng KMS cho:

```text
S3 application bucket
```

Có thể dùng AWS managed encryption cho các resource khác nếu phù hợp MVP.

Nếu dùng customer-managed key, phải document:

```text
Ai có quyền encrypt/decrypt?
Service nào cần key?
Key policy và IAM policy phối hợp ra sao?
```

---

# 18. Phase 7 — S3

## 18.1 Materials bucket

Ví dụ:

```text
sagelms-dev-materials-<unique>
```

Cấu hình:

- [ ] Block Public Access.
- [ ] Versioning.
- [ ] SSE-KMS.
- [ ] Lifecycle rule nếu cần.
- [ ] IAM least privilege.

---

## 18.2 Không public bucket

File public nếu cần nên được cung cấp bằng controlled application flow/presigned URL hoặc CloudFront sau này.

---

# 19. Phase 8 — RDS PostgreSQL

## 19.1 DB subnet group

RDS nằm trong:

```text
Private Data Subnet A
Private Data Subnet B
```

---

## 19.2 Configuration

MVP:

```text
PostgreSQL 16
Single-AZ acceptable for demo
Storage encrypted
Automated backup enabled
PubliclyAccessible = false
```

---

## 19.3 pgvector

Verify extension supported by version/engine selected.

Migration test:

```sql
CREATE EXTENSION IF NOT EXISTS vector;
```

Không assume extension active trước khi kiểm chứng.

---

## 19.4 Migration

Java services:

```text
Flyway
```

AI Tutor/Python:

```text
Alembic
```

Run migration strategy phải rõ:

Option A:

```text
service startup migration
```

Option B:

```text
one-off ECS task
```

Khuyến nghị lâu dài:

```text
one-off migration task trước rollout
```

nhưng MVP có thể giữ behavior hiện tại nếu an toàn.

---

# 20. Phase 9 — ElastiCache

Target:

```text
Redis / compatible engine
```

Configuration:

- [ ] Private subnet group.
- [ ] No public exposure.
- [ ] SG only from ECS.
- [ ] Endpoint injected through environment/config.
- [ ] Application reconnection behavior test.

---

# 21. Phase 10 — ECR

## 21.1 Repositories

Một repo/service.

---

## 21.2 Tags

Build tag:

```text
<git-sha>
```

Không deploy:

```text
latest
```

---

## 21.3 Image flow

```text
Source
 ↓
Test
 ↓
Docker Build
 ↓
Trivy Scan
 ↓
SBOM
 ↓
Push ECR
 ↓
Resolve Digest
 ↓
Cosign Sign
 ↓
Cosign Verify
 ↓
ECS Deployment
```

---

## 21.4 Lifecycle

Giữ số version hợp lý.

Ví dụ policy cleanup untagged/old images.

---

# 22. Phase 11 — ECS Cluster

Tạo:

```text
sagelms-dev-ecs
```

Launch type:

```text
Fargate
```

Network mode:

```text
awsvpc
```

---

# 23. Phase 12 — ECS Task Definitions

Mỗi service:

```text
family
cpu
memory
network mode
container definition
image
portMappings
environment
secrets
logConfiguration
executionRoleArn
taskRoleArn
health check nếu cần
```

---

## 23.1 Resource sizing

Bắt đầu nhỏ, đo rồi chỉnh.

Không đặt số CPU/RAM lớn chỉ để “production-like”.

Document actual values sau khi benchmark.

---

## 23.2 CloudWatch logs

Mỗi service có log group:

```text
/ecs/sagelms/dev/web
/ecs/sagelms/dev/gateway
/ecs/sagelms/dev/auth-service
...
```

Retention demo:

```text
7–14 days
```

---

# 24. Phase 13 — ECS Service Connect

## 24.1 Namespace

Ví dụ:

```text
sagelms.local
```

hoặc namespace phù hợp với ECS Service Connect.

---

## 24.2 Client aliases

Ví dụ:

```text
auth-service:8081
course-service:8082
content-service:8083
progress-service:8084
assessment-service:8085
challenge-service:8086
ai-tutor-service:8087
```

---

## 24.3 Service Connect test

Từ Gateway task:

```text
curl http://auth-service:8081/actuator/health
```

hoặc health endpoint thực tế.

---

# 25. Phase 14 — ECS Services

MVP:

```text
desired_count = 1
```

cho mỗi service.

Không claim HA application-level nếu mỗi service chỉ chạy một task.

ALB có thể multi-AZ, nhưng workload HA phụ thuộc desired count/task placement.

---

## 25.1 Services public-facing

Chỉ:

```text
web
gateway
```

gắn ALB target groups.

---

## 25.2 Internal services

Không gắn public ALB:

```text
auth
course
content
progress
assessment
challenge
ai-tutor
```

Dùng Service Connect.

---

# 26. Phase 15 — Application Load Balancer

## 26.1 Placement

ALB ở:

```text
Public Subnet A
Public Subnet B
```

---

## 26.2 Routing

Ví dụ:

```text
/api/v1/*
     ↓
Gateway Target Group

/*
     ↓
Web Target Group
```

---

## 26.3 Health checks

Web:

```text
/healthz
```

Gateway:

```text
/api/v1/actuator/health
```

hoặc path thật được xác nhận.

---

# 27. Phase 16 — Route53 + ACM + HTTPS

Optional cho early MVP nhưng SHOULD HAVE trước khi CV evidence hoàn chỉnh.

Flow:

```text
sagelms.<domain>
       |
    Route53
       |
      ALB
       |
    ACM TLS
```

Listener:

```text
80  → redirect 443
443 → HTTPS routing
```

Không giữ HTTP-only final demo nếu domain/certificate khả thi.

---

# 28. Phase 17 — AI Tutor outbound

AI Tutor hiện dùng Gemini.

MVP:

```text
AI Tutor ECS task
       |
Private subnet
       |
NAT Gateway
       |
Gemini API
```

Không cần migrate Gemini → Bedrock để gọi project là AWS migration.

---

## 28.1 Optional Bedrock

Chỉ Phase 2:

```text
Gemini
  ↓
Amazon Bedrock
```

Nếu làm, phải có functional evidence mới claim.

---

# 29. Phase 18 — GitHub Actions OIDC

Không lưu:

```text
AWS_ACCESS_KEY_ID
AWS_SECRET_ACCESS_KEY
```

dạng long-lived GitHub secret.

Flow:

```text
GitHub Actions
      |
OIDC token
      |
AssumeRoleWithWebIdentity
      |
Temporary AWS credentials
```

---

# 30. Phase 19 — CI workflow

Giữ phần tốt của `ci-pr.yml`.

CI nên tiếp tục:

- [ ] Java test.
- [ ] Python test.
- [ ] Frontend typecheck.
- [ ] Frontend lint.
- [ ] Frontend test.
- [ ] Build check.
- [ ] Gitleaks.
- [ ] Trivy filesystem.
- [ ] Hadolint.
- [ ] Checkov.
- [ ] SonarCloud nếu cấu hình.

Không cần AWS credential cho CI thuần validation.

---

# 31. Phase 20 — Rewrite CD workflow

Tạo:

```text
.github/workflows/cd-aws.yml
```

---

## 31.1 Target flow

```text
Detect changed services
      |
Run tests
      |
Build image
      |
Trivy
      |
Generate SBOM
      |
GitHub OIDC → AWS
      |
Login ECR
      |
Push image:<git-sha>
      |
Resolve digest
      |
Cosign sign/attest/verify
      |
Create new ECS Task Definition revision
      |
Update ECS Service
      |
Wait service stable
      |
Post-deploy smoke test
      |
Upload evidence
```

---

## 31.2 Path filter

Tiếp tục giữ optimization chỉ build service thay đổi.

`progress-service` phải có trong deployables.

`worker` chỉ thêm nếu worker chính thức được deploy.

---

## 31.3 Deploy strategy

MVP:

```text
ECS rolling deployment
```

Không cần blue/green ngay.

---

# 32. Phase 21 — Rewrite infra workflow

Tạo:

```text
.github/workflows/infra-plan-aws.yml
```

Flow:

```text
PR touching infra/aws/opentofu/**
       |
tofu fmt -check
       |
tofu init -backend=false
       |
tofu validate
       |
Checkov
       |
(optional controlled remote plan)
```

Apply:

```text
workflow_dispatch
+ GitHub Environment approval
+ main branch restriction
+ OIDC AWS role
```

Không auto-apply mọi PR.

---

# 33. Phase 22 — Rewrite post deploy workflow

Tạo:

```text
.github/workflows/post-deploy-aws.yml
```

---

## 33.1 ECS stability

Check:

```bash
aws ecs describe-services
```

và wait:

```bash
aws ecs wait services-stable
```

---

## 33.2 ALB target health

Verify:

```text
web target = healthy
gateway target = healthy
```

---

## 33.3 Public smoke tests

Ví dụ:

```bash
curl https://<domain>/healthz
curl https://<domain>/api/v1/actuator/health
```

---

## 33.4 Functional smoke

Nên có tối thiểu:

- [ ] Web load.
- [ ] Gateway response.
- [ ] Login/auth test nếu automation khả thi.
- [ ] Course API read test.
- [ ] Content API test.

---

# 34. Phase 23 — CloudWatch

## 34.1 Logs

ECS task stdout/stderr:

```text
awslogs
  ↓
CloudWatch Logs
```

---

## 34.2 Metrics

Theo dõi:

### ECS

```text
CPUUtilization
MemoryUtilization
RunningTaskCount
```

### ALB

```text
RequestCount
TargetResponseTime
HTTPCode_Target_5XX_Count
HealthyHostCount
UnHealthyHostCount
```

### RDS

```text
CPUUtilization
DatabaseConnections
FreeStorageSpace
FreeableMemory
```

### ElastiCache

Chọn metrics phù hợp engine thực tế.

---

# 35. Phase 24 — CloudWatch Alarms

MVP tối thiểu 3 alarm.

Ví dụ:

```text
ECS Gateway CPU high
ALB unhealthy targets
ALB 5XX high
```

Có thể thêm:

```text
RDS storage low
RDS CPU high
```

Alarm cần được test bằng evidence, không chỉ tạo resource.

---

# 36. Phase 25 — Dashboard

Một CloudWatch Dashboard:

```text
SageLMS AWS Operations
```

Widgets:

```text
ALB traffic
ALB response time
ALB 5XX
ECS CPU
ECS memory
RDS connections
RDS CPU
Redis metrics
```

---

# 37. Phase 26 — ECS Auto Scaling

Chỉ sau khi service chạy ổn.

Bắt đầu với:

```text
Gateway
min = 1
max = 3
```

Target tracking:

```text
CPU target
```

hoặc ALB request metric nếu thực sự test.

Phải có load test/evidence để chứng minh scaling.

Không tạo autoscaling nhưng chưa từng kiểm chứng.

---

# 38. Phase 27 — Failure/recovery tests

Đây là phần giúp project rất mạnh khi interview.

---

## 38.1 Kill ECS task

Action:

```text
Stop one task
```

Verify:

```text
ECS Service starts replacement task
```

Evidence:

```text
before/after task IDs
service event
CloudWatch
```

---

## 38.2 Deploy bad image

Trong môi trường test:

```text
bad health check
```

Verify deployment behavior và rollback/runbook.

---

## 38.3 Break RDS SG

Temporary controlled test:

```text
ECS → RDS blocked
```

Observe:

```text
application logs
timeout
CloudWatch
```

Restore immediately.

---

## 38.4 Wrong secret

Controlled test:

```text
invalid DB password
```

Observe:

```text
task/app failure
logs
root cause
recovery
```

Không làm trên dữ liệu quan trọng.

---

# 39. Phase 28 — S3 functional tests

Checklist:

- [ ] Upload learning material.
- [ ] Object appears in bucket.
- [ ] Object encrypted.
- [ ] Versioning works.
- [ ] App can read it.
- [ ] Unauthorized service cannot access it.
- [ ] Delete behavior matches application requirement.

---

# 40. Phase 29 — RDS functional tests

- [ ] All schemas created.
- [ ] Flyway pass.
- [ ] Alembic pass.
- [ ] Auth data write/read.
- [ ] Course data write/read.
- [ ] pgvector extension verified.
- [ ] Backup configured.
- [ ] No public access.

---

# 41. Phase 30 — Redis functional tests

- [ ] ECS resolves Redis endpoint.
- [ ] App connects.
- [ ] Cache/queue behavior works.
- [ ] ECS SG → Redis allowed.
- [ ] Internet → Redis blocked.

---

# 42. Phase 31 — IAM negative tests

Content Service:

```text
S3 allowed
```

Một service không cần S3:

```text
S3 denied
```

Mục đích: chứng minh least privilege thực tế.

---

# 43. Phase 32 — Archive GCP runtime

Chỉ sau AWS end-to-end pass.

Move/archive:

```text
infra/k8s/
GCP OpenTofu
FluxCD manifests
Harbor manifests
Cloudflare runtime
ESO manifests
CloudNativePG manifests
```

Có thể giữ trong:

```text
legacy-gcp/
```

để chứng minh migration history.

---

# 44. Phase 33 — Cleanup GitHub configuration

Remove/stop using variables:

```text
GCP_PROJECT_ID
GCP_REGION
GKE_CLUSTER
GCP_WORKLOAD_IDENTITY_PROVIDER
GCP_SERVICE_ACCOUNT
REGISTRY_HOST for Harbor
REGISTRY_NAMESPACE for Harbor
```

Add:

```text
AWS_REGION
AWS_GITHUB_DEPLOY_ROLE_ARN
AWS_GITHUB_INFRA_ROLE_ARN
ECS_CLUSTER
ECS_SERVICE_PREFIX
ECR_REGISTRY
POST_DEPLOY_BASE_URL
```

Exact naming chốt sau implementation.

---

# 45. Documentation bắt buộc

README mới phải có:

1. Project overview.
2. AWS architecture.
3. Service table.
4. Request flow.
5. Networking model.
6. IAM model.
7. Data model.
8. CI/CD.
9. CloudWatch.
10. Security.
11. Deployment.
12. Troubleshooting.
13. Evidence.
14. Cleanup.
15. Limitations.
16. Future improvements.

---

# 46. Architecture diagrams cần tạo

## Diagram 1 — AWS Overall Architecture

Phải thể hiện:

```text
Route53
ACM
ALB
VPC
public/private/data subnet
2 AZ
ECS
Service Connect
RDS
ElastiCache
S3/KMS
Secrets Manager
CloudWatch
```

---

## Diagram 2 — CI/CD

```text
Developer
 ↓
GitHub
 ↓
GitHub Actions
 ↓
Test / Trivy / SBOM
 ↓
OIDC
 ↓
ECR
 ↓
ECS Task Revision
 ↓
ECS Service Deploy
 ↓
Smoke Test
```

---

## Diagram 3 — IAM

```text
GitHub OIDC
 ↓
Deploy Role / Infra Role

ECS
├── Execution Role
└── Task Roles
```

---

## Diagram 4 — Request flow

```text
Browser
 ↓
ALB
 ↓
Gateway
 ↓
Service Connect
 ↓
Backend
 ↓
RDS / Redis / S3
```

---

# 47. Evidence structure

```text
docs/evidence/aws/
├── 01-vpc/
├── 02-ecr/
├── 03-ecs/
├── 04-alb/
├── 05-rds/
├── 06-redis/
├── 07-s3-kms/
├── 08-secrets-iam/
├── 09-cloudwatch/
├── 10-cicd/
├── 11-autoscaling/
└── 12-cleanup/
```

Không commit sensitive screenshot.

Redact:

```text
account IDs nếu không cần
tokens
secret values
passwords
private credentials
```

---

# 48. Evidence cần thu thập

## Infrastructure

- [ ] `tofu validate`.
- [ ] Checkov pass.
- [ ] `tofu plan`.
- [ ] `tofu output`.
- [ ] VPC/subnet diagram.
- [ ] Security Group rules.
- [ ] ECS cluster running.
- [ ] Services stable.
- [ ] ALB target healthy.

## Registry

- [ ] ECR repos.
- [ ] Image tags by git SHA.
- [ ] Digest.
- [ ] Trivy.
- [ ] SBOM.
- [ ] Cosign verification.

## Data

- [ ] RDS available.
- [ ] pgvector.
- [ ] Redis endpoint.
- [ ] S3 upload.
- [ ] KMS encryption.

## Security

- [ ] Secrets Manager.
- [ ] Task Role.
- [ ] Execution Role.
- [ ] GitHub OIDC.
- [ ] No long-lived AWS key.
- [ ] Denied IAM test.

## Operations

- [ ] CloudWatch logs.
- [ ] Dashboard.
- [ ] Alarm state.
- [ ] ECS task replacement.
- [ ] Smoke test.
- [ ] Deployment evidence.

---

# 49. Cost-control plan

Project demo phải có cleanup discipline.

## 49.1 Resources cần chú ý

Các tài nguyên có thể phát sinh phí khi chạy:

```text
NAT Gateway
ALB
ECS Fargate
RDS
ElastiCache
CloudWatch logs
Route53 hosted zone
S3/ECR storage
```

---

## 49.2 Demo strategy

Không giữ toàn environment chạy 24/7 nếu không cần.

Workflow học:

```text
tofu apply
 ↓
run tests
 ↓
collect evidence
 ↓
tofu destroy
```

---

## 49.3 State resources

Remote state bucket có thể giữ lại nếu chi phí nhỏ và cần cho workflow, nhưng document rõ resource nào intentionally persistent.

---

# 50. Cleanup procedure

Trước destroy:

1. Disable active deployments.
2. Verify no pipeline đang chạy.
3. Remove manually-created objects/resource nếu ngăn destroy.
4. Empty/handle S3 bucket according to lifecycle.
5. Check ECR lifecycle/repositories.
6. Run OpenTofu plan destroy.
7. Destroy.
8. Verify AWS resources còn sót.
9. Record cleanup evidence.

---

## 50.1 Verify after cleanup

Kiểm tra:

```text
ECS services
ALB
Target Groups
NAT Gateway
Elastic IP
RDS
ElastiCache
ECR
S3 lab buckets
CloudWatch log groups if Terraform-managed
Secrets Manager
KMS keys scheduling status
VPC endpoints if any
VPC
```

---

# 51. PR migration sequence

Không làm một commit khổng lồ.

## PR-001 — AWS migration baseline

```text
chore: create aws migration baseline
```

- copy repo
- add migration plan
- confirm local runtime
- no AWS resource yet

---

## PR-002 — App configuration portability

```text
refactor: externalize runtime configuration
```

- DB host
- Redis host
- service URLs
- health endpoints
- logging

---

## PR-003 — S3 storage adapter

```text
feat(content): add S3 storage provider
```

- LocalStorageService
- S3StorageService
- config switch
- tests

---

## PR-004 — AWS bootstrap

```text
feat(infra): bootstrap aws remote state
```

---

## PR-005 — AWS VPC

```text
feat(infra): provision aws network foundation
```

---

## PR-006 — IAM and secrets

```text
feat(infra): add iam roles and secrets foundation
```

---

## PR-007 — RDS and Redis

```text
feat(infra): add managed data layer
```

---

## PR-008 — S3/KMS

```text
feat(infra): add encrypted object storage
```

---

## PR-009 — ECR

```text
feat(infra): add ecr repositories
```

---

## PR-010 — ECS cluster/task definitions

```text
feat(infra): add ecs fargate runtime
```

---

## PR-011 — Service Connect

```text
feat(infra): add ecs service connect
```

---

## PR-012 — ALB

```text
feat(infra): expose web and gateway through alb
```

---

## PR-013 — CloudWatch

```text
feat(ops): add cloudwatch logs metrics and alarms
```

---

## PR-014 — AWS CI/CD

```text
feat(cicd): deploy services to ecs through github oidc
```

---

## PR-015 — Post deploy validation

```text
feat(cicd): add ecs post-deploy smoke checks
```

---

## PR-016 — Auto Scaling

```text
feat(ops): add ecs target tracking autoscaling
```

---

## PR-017 — Remove/archive GCP

```text
chore: archive legacy gcp runtime
```

---

## PR-018 — Final documentation

```text
docs: finalize aws architecture and evidence
```

---

# 52. Acceptance Criteria theo phase

## Network Done

```text
ALB public
ECS private
RDS private
Redis private
no unintended public data endpoints
```

## IAM Done

```text
GitHub uses OIDC
ECS uses Task Roles
no long-lived AWS access keys
least privilege validated
```

## ECS Done

```text
all required services RUNNING
service discovery works
task replacement works
ALB healthy
```

## Data Done

```text
PostgreSQL works
pgvector verified
Redis works
S3/KMS works
```

## CI/CD Done

```text
git push
→ test
→ scan
→ build
→ ECR
→ ECS deploy
→ stable
→ smoke test
```

## Operations Done

```text
logs visible
metrics visible
dashboard works
alarm tested
failure recovery documented
```

---

# 53. Definition of Done — FINAL

Project chỉ được ghi vào CV khi tất cả mục dưới pass.

### Application

- [ ] Web accessible.
- [ ] Login works.
- [ ] Gateway routes correctly.
- [ ] Required microservices healthy.
- [ ] DB read/write works.
- [ ] Redis use case works.
- [ ] AI Tutor runtime works trong phạm vi đã claim.
- [ ] Content upload/read từ S3 works.

### Infrastructure

- [ ] OpenTofu manages AWS resources.
- [ ] VPC correct.
- [ ] 2 AZ subnet design.
- [ ] ALB works.
- [ ] ECS Fargate works.
- [ ] RDS private.
- [ ] Redis private.
- [ ] ECR works.
- [ ] S3/KMS works.
- [ ] Secrets Manager works.

### Security

- [ ] GitHub OIDC.
- [ ] Task execution role.
- [ ] Task roles.
- [ ] No long-lived AWS credentials.
- [ ] No public RDS.
- [ ] No public Redis.
- [ ] No public S3 bucket.
- [ ] Negative IAM test.

### Deployment

- [ ] Image SHA/digest traceable.
- [ ] Trivy pass.
- [ ] SBOM generated.
- [ ] ECR image.
- [ ] ECS deployment.
- [ ] Service stable.
- [ ] Smoke test.

### Operations

- [ ] CloudWatch logs.
- [ ] CloudWatch dashboard.
- [ ] At least 3 useful alarms.
- [ ] ECS task failure/replacement test.
- [ ] Troubleshooting runbooks.

### Evidence

- [ ] Architecture diagram.
- [ ] CI/CD diagram.
- [ ] IAM diagram.
- [ ] AWS screenshots.
- [ ] CLI evidence.
- [ ] README completed.
- [ ] Known limitations documented.
- [ ] Cleanup verified.

---

# 54. Known limitations phải ghi trung thực

Ví dụ nếu final implementation là:

```text
single NAT Gateway
single task/service
RDS Single-AZ
Gemini external API
```

README phải nói rõ.

Không dùng từ:

```text
highly available
production-ready
fault tolerant
zero downtime
```

nếu chưa thực sự chứng minh.

Có thể nói:

```text
production-oriented learning environment
```

nếu design có các practice tương ứng nhưng không claim production hoàn chỉnh.

---

# 55. Các scenario troubleshooting nên thực hành

Đây là phần quan trọng để biến project thành kiến thức interview thật.

## ECS

1. Task `STOPPED`.
2. Container exit code non-zero.
3. Wrong environment variable.
4. Wrong secret.
5. Image pull failure.
6. Execution role thiếu ECR permission.
7. Task Role thiếu S3 permission.
8. Health check fail.
9. ALB target unhealthy.
10. Service deployment stuck.

## Networking

1. ALB SG wrong.
2. ECS SG wrong.
3. RDS SG wrong.
4. Route table wrong.
5. NAT missing.
6. DNS/service discovery issue.
7. ECS cannot call Gemini.

## Database

1. DB password wrong.
2. RDS endpoint wrong.
3. Migration failed.
4. Connection pool exhausted.
5. pgvector missing.

## Redis

1. SG denies 6379.
2. Endpoint wrong.
3. Application reconnect issue.

## S3/KMS

1. `AccessDenied`.
2. Task Role missing S3 action.
3. KMS key permission mismatch.
4. Wrong bucket/key prefix.

## CI/CD

1. GitHub OIDC trust policy mismatch.
2. `iam:PassRole` missing.
3. ECR login/push fail.
4. ECS task definition update fail.
5. Smoke test fail.

---

# 56. Runbooks cần có

Tối thiểu:

```text
docs/runbooks/
├── ecs-task-stopped.md
├── alb-target-unhealthy.md
├── ecs-service-deploy-failed.md
├── rds-connection-failed.md
├── redis-connection-failed.md
├── s3-access-denied.md
├── github-oidc-assume-role-failed.md
└── rollback.md
```

Mỗi runbook:

```text
Symptoms
Immediate checks
Commands
Likely causes
Fix
Verification
Prevention
```

---

# 57. Cloud Engineer learning outcomes

Sau project phải có khả năng giải thích:

### Networking

- Public/private subnet khác gì?
- Vì sao ALB public nhưng ECS private?
- NAT Gateway làm gì?
- Vì sao RDS không public?
- Security Group reference hoạt động thế nào?

### ECS

- Cluster / Service / Task / Task Definition khác nhau?
- Fargate khác ECS EC2?
- ECS Service Connect giải quyết gì?
- ECS self-healing như thế nào?
- Rolling deployment diễn ra sao?

### IAM

- Task Role vs Task Execution Role?
- GitHub OIDC khác access key?
- `iam:PassRole` là gì?
- Least privilege áp dụng ở đâu?

### Storage

- S3 vs RDS?
- Vì sao S3 dùng KMS?
- Versioning dùng để làm gì?
- File metadata và object data nên nằm đâu?

### Database

- Vì sao RDS thay CloudNativePG?
- RDS Single-AZ vs Multi-AZ?
- Backup/restore?
- pgvector là gì?

### Operations

- CloudWatch Logs vs Metrics vs Alarm?
- ALB target unhealthy troubleshoot sao?
- ECS task stopped check gì đầu tiên?
- Deploy lỗi rollback thế nào?

---

# 58. CV evidence sau khi hoàn thành

Không dùng các bullet này trước khi thực hiện thật.

Candidate CV block:

```text
SageLMS — Cloud-Native Learning Platform on AWS

Microservices-based learning management platform supporting authentication,
course management, content delivery, assessments, progress tracking and AI tutoring.

• Provisioned a multi-AZ AWS VPC and deployed SageLMS microservices as
  Amazon ECS Fargate services behind an Application Load Balancer using OpenTofu.

• Migrated application data services to Amazon RDS for PostgreSQL and
  ElastiCache, while storing learning materials in Amazon S3 with KMS encryption.

• Configured ECS task roles and AWS Secrets Manager so application workloads
  could access AWS services and runtime secrets without long-lived credentials.

• Built a GitHub Actions deployment flow using OIDC, Amazon ECR and ECS,
  with CloudWatch logs, metrics and alarms for application and service health.
```

Chỉ giữ câu nào đúng với final implementation.

---

# 59. CV stack dự kiến

```text
AWS ECS/Fargate, VPC, ALB, ECR, RDS, ElastiCache,
S3/KMS, Secrets Manager, IAM, CloudWatch, OpenTofu, GitHub Actions
```

Không cần nhét tất cả service AWS đã chạm vào.

---

# 60. Final project positioning

Sau migration, hai project trong CV nên bổ sung nhau:

## DocVault

```text
AWS EKS
Kubernetes
Terraform
IAM/IRSA
GitOps
S3/KMS
Prometheus/Grafana
```

## SageLMS

```text
AWS ECS/Fargate
ALB
ECR
RDS
ElastiCache
IAM
Secrets Manager
S3/KMS
CloudWatch
GitHub Actions OIDC
OpenTofu
```

Mục tiêu cuối:

```text
Project 1 → Kubernetes-based AWS platform
Project 2 → AWS-native managed cloud platform
```

Không còn hai project đều chỉ xoay quanh EKS.

---

# 61. Recommended execution order

Không đổi thứ tự nếu không có blocker rõ.

```text
01. Copy repo
02. Local baseline
03. Application portability
04. S3 storage adapter
05. AWS remote state
06. VPC
07. IAM/OIDC
08. Secrets
09. S3/KMS
10. RDS
11. ElastiCache
12. ECR
13. ECS cluster
14. Task definitions
15. Service Connect
16. ECS services
17. ALB
18. Route53/ACM
19. CloudWatch
20. Rewrite CD
21. Rewrite infra workflow
22. Rewrite post-deploy check
23. Failure tests
24. Auto Scaling
25. Evidence
26. Archive GCP
27. Final README
28. Cleanup test
29. CV update
```

---

# 62. Migration tracker

| Phase | Status | Evidence | Notes |
|---|---|---|---|
| 0. Repo baseline | TODO | | |
| 1. App portability | TODO | | |
| 1B. S3 storage adapter | TODO | | |
| 2. AWS bootstrap | TODO | | |
| 3. Network | TODO | | |
| 4. IAM/OIDC | TODO | | |
| 5. Secrets | TODO | | |
| 6. KMS | TODO | | |
| 7. S3 | TODO | | |
| 8. RDS | TODO | | |
| 9. ElastiCache | TODO | | |
| 10. ECR | TODO | | |
| 11. ECS cluster | TODO | | |
| 12. Task definitions | TODO | | |
| 13. Service Connect | TODO | | |
| 14. ECS services | TODO | | |
| 15. ALB | TODO | | |
| 16. DNS/TLS | TODO | | |
| 17. AI Tutor outbound | TODO | | |
| 18. GitHub OIDC | TODO | | |
| 19. CI | TODO | | |
| 20. CD | TODO | | |
| 21. Infra workflow | TODO | | |
| 22. Post deploy | TODO | | |
| 23. CloudWatch | TODO | | |
| 24. Alarms | TODO | | |
| 25. Dashboard | TODO | | |
| 26. Auto Scaling | TODO | | |
| 27. Failure tests | TODO | | |
| 28. S3 tests | TODO | | |
| 29. RDS tests | TODO | | |
| 30. Redis tests | TODO | | |
| 31. IAM negative tests | TODO | | |
| 32. Archive GCP | TODO | | |
| 33. GitHub cleanup | TODO | | |
| Final evidence | TODO | | |
| Final cleanup | TODO | | |
| CV update | TODO | | |

---

# 63. Decision log template

Mỗi quyết định quan trọng ghi:

```markdown
## ADR-XXX — <Decision>

### Context

### Options

### Decision

### Why

### Trade-offs

### Evidence

### Revisit when
```

Các ADR nên có:

```text
ADR-001 ECS/Fargate instead of EKS
ADR-002 ALB public + ECS private
ADR-003 Service Connect for service discovery
ADR-004 RDS instead of PostgreSQL on container
ADR-005 ElastiCache instead of self-hosted Redis
ADR-006 GitHub OIDC instead of AWS access keys
ADR-007 S3/KMS for learning materials
ADR-008 Keep Gemini for AWS MVP
ADR-009 Keep frontend on ECS for initial migration
ADR-010 Single NAT vs NAT per AZ
```

---

# 64. Migration log template

Sau mỗi session:

```markdown
## YYYY-MM-DD

### Completed

### Changed files

### AWS resources created

### Validation

### Problems

### Fixes

### Cost-sensitive resources still running

### Next step
```

---

# 65. Final rule

> **Không optimize trước khi end-to-end chạy.**
>
> Thứ tự ưu tiên:
>
> ```text
> Correctness
>   ↓
> Working deployment
>   ↓
> Security
>   ↓
> Observability
>   ↓
> Failure handling
>   ↓
> Optimization
>   ↓
> CV polish
> ```

---

# 66. Immediate next action

Sau khi copy repo sang repo mới:

```text
STEP 1
Create feat/aws-migration

STEP 2
Commit this AWS_MIGRATION_PLAN.md

STEP 3
Run complete local baseline

STEP 4
Inventory all env vars and hardcoded GCP/Kubernetes dependencies

STEP 5
Do NOT provision AWS yet until baseline inventory is complete
```

Sau khi Phase 0 pass mới bắt đầu tạo `infra/aws/opentofu`.

---

## Status

```text
Migration status: NOT STARTED
Source platform: GCP/GKE
Target platform: AWS ECS/Fargate
Primary Region: ap-southeast-1
Current phase: Phase 0 — Copy repository and establish local baseline
```
