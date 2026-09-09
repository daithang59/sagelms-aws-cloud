# SageLMS — Cloud-Native Learning Platform on AWS

[![CI (PR)](https://github.com/daithang59/sagelms-aws-cloud/actions/workflows/ci-pr.yml/badge.svg)](https://github.com/daithang59/sagelms-aws-cloud/actions/workflows/ci-pr.yml)
[![OpenTofu Infra Plan](https://github.com/daithang59/sagelms-aws-cloud/actions/workflows/infra-plan-aws.yml/badge.svg)](https://github.com/daithang59/sagelms-aws-cloud/actions/workflows/infra-plan-aws.yml)
[![CD to ECS](https://github.com/daithang59/sagelms-aws-cloud/actions/workflows/cd-aws.yml/badge.svg)](https://github.com/daithang59/sagelms-aws-cloud/actions/workflows/cd-aws.yml)

> **SageLMS** là nền tảng quản lý học tập trực tuyến (E-Learning) theo kiến trúc **Microservices** hiện đại, tích hợp **AI Tutor** để hỗ trợ hỏi đáp cá nhân hóa theo từng khóa học. Hệ thống được triển khai trên nền tảng **AWS Managed Services** với **Amazon ECS Fargate**, **Application Load Balancer (ALB)**, **ECS Service Connect**, **Amazon RDS for PostgreSQL 16 (+ pgvector)**, **Amazon ElastiCache Redis**, **Amazon S3 (SSE-KMS)**, **AWS Secrets Manager** và quản lý hoàn toàn bằng **OpenTofu IaC** cùng **GitHub Actions OIDC Pipeline**.

---

## 1. Kiến trúc Tổng quan trên AWS

```text
                                GitHub
                                   │
                    ┌──────────────┴──────────────┐
                    │                             │
              CI / Security                  OpenTofu IaC
                    │                             │
          GitHub Actions OIDC                     │
                    │                             │
                    ▼                             ▼
               Amazon ECR                 AWS Infrastructure
                    │
                    ▼
               ECS Deploy
                    │
                    ▼
                 Internet
                    │
              HTTP / HTTPS :80
                    │
        Application Load Balancer
         ┌──────────┴──────────┐
         ▼                     ▼
    /healthz, /*           /api/v1/*
         │                     │
    Web Target           Gateway Target
         │                     │
  ┌──────┴─────────────────────┴─────────────────────────────────────┐
  │                           AWS VPC                                │
  │                                                                  │
  │  Public Subnets (AZ A / AZ B)                                    │
  │  -------------------------------------------------------------   │
  │  ALB, NAT Gateway, Internet Gateway                              │
  │                                                                  │
  │  Private App Subnets (AZ A / AZ B)                               │
  │  -------------------------------------------------------------   │
  │  Amazon ECS Fargate Cluster                                      │
  │                                                                  │
  │    Web Service        Gateway Service                            │
  │                             │                                    │
  │                  ECS Service Connect (sagelms.local)             │
  │                             │                                    │
  │       ┌──────────┬──────────┴──────────┬──────────┐              │
  │       ▼          ▼                     ▼          ▼              │
  │      Auth     Course                Content    Progress          │
  │     :8081     :8082                  :8083      :8084            │
  │       │          │                     │                         │
  │  Assessment  Challenge              AI Tutor                     │
  │     :8085     :8086                  :8087                       │
  │                                                                  │
  │  Private Data Subnets (AZ A / AZ B)                              │
  │  -------------------------------------------------------------   │
  │  Amazon RDS PostgreSQL 16         Amazon ElastiCache             │
  │  (+ pgvector extension)           (Redis 7.1)                    │
  │                                                                  │
  └─────────────────────────────┬────────────────────────────────────┘
                                │
               ┌────────────────┼────────────────┐
               ▼                ▼                ▼
        Secrets Manager      S3 + KMS        CloudWatch
         (Credentials)     (Materials)    (Logs, Alarms, Dash)
```

---

## 2. Bảng Microservices & Runtimes

| Thành phần | Đường dẫn | Port | Công nghệ | Nhiệm vụ chính |
|---|---|---:|---|---|
| **Web SPA** | `apps/web` | `80` | React 18, Vite, Tailwind CSS, Nginx | Giao diện người dùng (Học viên, Giảng viên, Admin) |
| **API Gateway** | `services/gateway` | `8080` | Spring Cloud Gateway, Java 17 | Điểm vào duy nhất cho API, routing, JWT, RBAC |
| **Auth Service** | `services/auth-service` | `8081` | Spring Boot 3, PostgreSQL | Đăng ký, đăng nhập, JWT token, quản lý user/roles |
| **Course Service** | `services/course-service` | `8082` | Spring Boot 3, PostgreSQL | Quản lý khóa học, giảng viên, lớp học, enrollment |
| **Content Service** | `services/content-service` | `8083` | Spring Boot 3, Amazon S3 | Quản lý bài học, upload tài liệu PDF lên S3 (SSE-KMS) |
| **Progress Service** | `services/progress-service` | `8084` | Spring Boot 3, PostgreSQL | Theo dõi tiến độ hoàn thành bài học của học viên |
| **Assessment Service** | `services/assessment-service` | `8085` | Spring Boot 3, PostgreSQL | Quản lý đề thi, câu hỏi trắc nghiệm, chấm điểm tự động |
| **Challenge Service** | `services/challenge-service` | `8086` | Spring Boot 3, PostgreSQL | Quản lý thử thách thực hành, bài tập code |
| **AI Tutor Service** | `services/ai-tutor-service` | `8087` | FastAPI, Python 3.11, LangChain | Chatbot RAG giải đáp thắc mắc bài giảng qua Gemini |
| **Worker** | `services/worker` | - | Spring Boot 3, Redis | Xử lý các tác vụ nền định kỳ |

---

## 3. Các Quyết định Kỹ thuật (Architectural Decisions)

1. **Amazon ECS Fargate:**
   - Sử dụng mô hình Serverless Container (`awsvpc` network mode), không tốn chi phí và công sức quản lý Kubernetes node pools.
   - Hỗ trợ rolling deployment không downtime (`minimumHealthyPercent = 50`, `maximumPercent = 200`).
2. **ECS Service Connect (`sagelms.local`):**
   - Service discovery nội bộ cấp VPC, Gateway gọi các microservice qua DNS alias (`auth-service:8081`, `course-service:8082`...) mà không cần quản lý private IPs hay CoreDNS.
3. **Security Groups Phân cấp (Defense-in-Depth):**
   - **ALB SG:** Chỉ mở port 80/443 ra Internet (`0.0.0.0/0`).
   - **ECS SG:** Chỉ nhận traffic HTTP từ ALB SG (cho Web & Gateway) và nội bộ giữa các microservices.
   - **RDS & Redis SGs:** **CHỈ** cho phép kết nối từ ECS SG trên port 5432 & 6379, hoàn toàn không có public endpoint.
4. **Bảo mật & Quản lý Secret (Least Privilege):**
   - Không sử dụng AWS Access Key tĩnh. Toàn bộ CI/CD kết nối qua **GitHub Actions OIDC Provider**.
   - **ECS Task Execution Role:** Dành cho ECS Agent kéo image từ ECR, gửi logs ra CloudWatch và inject secrets từ AWS Secrets Manager vào container environment.
   - **ECS Task Roles:** Cấp riêng cho từng service. Chỉ `content-service` có quyền đọc/ghi bucket S3 và sử dụng KMS key.
5. **Amazon S3 & KMS:**
   - Tài liệu học liệu được lưu trữ trên S3 với mã hóa **SSE-KMS** thông qua Customer Managed Key (CMK) với key rotation tự động.
   - `content-service` hỗ trợ `StorageService` abstraction: Chạy `local` (lưu file cục bộ khi dev Docker Compose) và `s3` (khi chạy trên AWS).
6. **Observability Toàn diện (CloudWatch):**
   - Tập trung toàn bộ stdout/stderr logs của 9 service về CloudWatch Log Groups.
   - 3 Alarms chủ động: ALB 5XX rate cao, ALB Unhealthy Target, ECS High CPU.
   - CloudWatch Operations Dashboard hiển thị trực quan lưu lượng, độ trễ và tài nguyên.

---

## 4. Cấu trúc Thư mục Dự án

```text
sagelms-aws-cloud/
├── apps/
│   └── web/                     # React 18 SPA Frontend (Nginx container)
├── services/                    # 9 Microservices nghiệp vụ
│   ├── gateway/                 # Spring Cloud Gateway
│   ├── auth-service/            # Auth & User Service
│   ├── course-service/          # Course Management
│   ├── content-service/         # Content & S3 Storage Adapter
│   ├── progress-service/        # Progress Tracking
│   ├── assessment-service/      # Quizzes & Assessments
│   ├── challenge-service/       # Challenges & Practices
│   ├── ai-tutor-service/        # FastAPI RAG AI Tutor
│   └── worker/                  # Background Worker
├── infra/
│   ├── aws/
│   │   └── opentofu/
│   │       ├── bootstrap/       # Remote state S3 bucket & DynamoDB lock table
│   │       ├── modules/         # 14 Reusable OpenTofu Modules
│   │       │   ├── network/     # VPC 2 AZs, Subnets, NAT, IGW, Route Tables
│   │       │   ├── security/    # Security Groups
│   │       │   ├── kms/         # Customer Managed Key (SSE-KMS)
│   │       │   ├── s3/          # S3 Materials Bucket (Encrypted)
│   │       │   ├── secrets/     # AWS Secrets Manager
│   │       │   ├── iam/         # GitHub OIDC + ECS Roles
│   │       │   ├── rds/         # RDS PostgreSQL 16 + pgvector
│   │       │   ├── elasticache/ # ElastiCache Redis 7
│   │       │   ├── ecr/         # 9 ECR Repositories
│   │       │   ├── ecs-cluster/ # ECS Fargate Cluster
│   │       │   ├── service-connect/ # Service Connect Namespace
│   │       │   ├── alb/         # Application Load Balancer & Target Groups
│   │       │   ├── ecs-service/ # Reusable ECS Task Definition & Service
│   │       │   └── monitoring/  # CloudWatch Logs, Alarms & Dashboard
│   │       └── envs/
│   │           └── dev/         # Root Dev Environment Orchestration
│   ├── database/                # SQL Schema & Seed Data (PostgreSQL 16)
│   └── docker/                  # Docker Compose cho Local Baseline
├── scripts/
│   ├── aws/                     # Scripts verify, smoke test & cost cleanup
│   └── dev/                     # Scripts hỗ trợ local runner
├── docs/
│   ├── architecture/            # Tài liệu chi tiết về VPC, IAM, Service Connect
│   └── runbooks/                # Hướng dẫn xử lý sự cố & Rollback
└── .github/
    └── workflows/
        ├── ci-pr.yml            # CI validation PR (Unit test, Gitleaks, Checkov)
        ├── cd-aws.yml           # CD deploy ECS qua GitHub OIDC & ECR
        ├── infra-plan-aws.yml   # OpenTofu plan/apply workflow
        └── post-deploy-aws.yml  # Post-deploy smoke test workflow
```

---

## 5. Hướng dẫn Khởi chạy Local Baseline

Để chạy và kiểm thử toàn bộ hệ sinh thái SageLMS trên máy cá nhân mà không cần tài khoản AWS:

```bash
# 1. Khởi động PostgreSQL 16 (pgvector) và Redis 7
docker compose -f infra/docker/docker-compose.yml up -d postgres redis

# 2. Kiểm tra container đã healthy
docker compose -f infra/docker/docker-compose.yml ps

# 3. Khởi chạy các service nghiệp vụ (ví dụ: Content Service)
cd services/content-service
./mvnw spring-boot:run
```

---

## 6. Hướng dẫn Triển khai AWS với OpenTofu

### Bước 1: Khởi tạo Remote State (Chạy 1 lần)
```bash
cd infra/aws/opentofu/bootstrap
tofu init
tofu apply
```

### Bước 2: Triển khai Môi trường Dev
```bash
cd ../envs/dev

# Khởi tạo OpenTofu
tofu init

# Xem trước kế hoạch triển khai
tofu plan

# Áp dụng lên AWS
tofu apply
```

Sau khi hoàn tất, OpenTofu sẽ xuất ra địa chỉ Public DNS của ALB (ví dụ: `sagelms-dev-alb-xxx.ap-southeast-1.elb.amazonaws.com`).

---

## 7. Kiểm thử & Vận hành (Verification & Runbooks)

1. **Smoke Test ALB Public:**
   ```bash
   ./scripts/aws/smoke-test.sh <ALB_DNS_NAME>
   ```
2. **Kiểm tra trạng thái 9 ECS Services:**
   ```bash
   ./scripts/aws/verify-ecs.sh sagelms-dev-ecs
   ```
3. **Kiểm tra mã hóa S3 & Public Access Block:**
   ```bash
   ./scripts/aws/verify-s3.sh <S3_BUCKET_NAME>
   ```
4. **Kiểm soát chi phí & Dọn dẹp tài nguyên (Cost Control):**
   ```bash
   ./scripts/aws/cleanup-check.sh sagelms-dev
   ```
   Xem runbook rollback tại [docs/runbooks/rollback.md](./docs/runbooks/rollback.md).

---

## 8. License

Dự án phát hành theo giấy phép [MIT License](./LICENSE).
