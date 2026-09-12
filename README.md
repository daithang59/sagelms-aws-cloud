# SageLMS — Enterprise Cloud-Native Learning Platform on AWS

[![CI (PR)](https://github.com/daithang59/sagelms-aws-cloud/actions/workflows/ci-pr.yml/badge.svg)](https://github.com/daithang59/sagelms-aws-cloud/actions/workflows/ci-pr.yml)
[![OpenTofu Infra Plan](https://github.com/daithang59/sagelms-aws-cloud/actions/workflows/infra-plan-aws.yml/badge.svg)](https://github.com/daithang59/sagelms-aws-cloud/actions/workflows/infra-plan-aws.yml)
[![CD to AWS ECS](https://github.com/daithang59/sagelms-aws-cloud/actions/workflows/cd-aws.yml/badge.svg)](https://github.com/daithang59/sagelms-aws-cloud/actions/workflows/cd-aws.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![AWS Provider](https://img.shields.io/badge/AWS-ap--southeast--1-orange?logo=amazon-aws)](https://aws.amazon.com/)
[![IaC: OpenTofu](https://img.shields.io/badge/IaC-OpenTofu%20v1.9-ffda33?logo=opentofu)](https://opentofu.org/)
[![Domain: sagelms.id.vn](https://img.shields.io/badge/Live-sagelms.id.vn-success?logo=cloudflare)](https://sagelms.id.vn)

> **SageLMS** là nền tảng quản lý học tập trực tuyến (E-Learning) thế hệ mới được xây dựng theo kiến trúc **Microservices** hiện đại, tích hợp trợ lý **AI Tutor (RAG with Google Gemini)** nhằm hỗ trợ hỏi đáp và cá nhân hóa lộ trình học. Toàn bộ hệ sinh thái được triển khai trên nền tảng **AWS Managed Services** với độ sẵn sàng cao (High Availability), bảo mật đa tầng (Defense-in-Depth), tự động hóa CI/CD qua **GitHub Actions OIDC** và quản lý hoàn toàn bằng mã nguồn hạ tầng **OpenTofu (IaC)**.

---

## 🌐 Public Endpoints & Live Demo

| Dịch vụ | URL Trực tiếp | Ghi chú Bảo mật / Tính năng |
|---|---|---|
| **Web Application (SPA)** | [https://sagelms.id.vn](https://sagelms.id.vn) | Cloudflare CDN + SSL Full (strict) + AWS ACM |
| **API Gateway** | [https://sagelms.id.vn/api/v1](https://sagelms.id.vn/api/v1) | Spring Cloud Gateway, JWT Auth Guard |
| **ALB Endpoint** | `https://sagelms-dev-alb-1733302261.ap-southeast-1.elb.amazonaws.com` | AWS ALB HTTPS (TLS 1.3 / 1.2) |
| **Health Check** | [https://sagelms.id.vn/healthz](https://sagelms.id.vn/healthz) | Trả về HTTP 200 (Active Target Health) |
| **CloudWatch Dashboard** | [AWS CloudWatch Operations](https://ap-southeast-1.console.aws.amazon.com/cloudwatch/home?region=ap-southeast-1#dashboards:name=sagelms-dev-operations) | Giám sát Request, 5XX, Latency, CPU/RAM |
| **SRE Incident Alerts** | `sagelms-dev-alerts` (Amazon SNS) | Tự động bắn Email cảnh báo sự cố & phục hồi (5 Alarms) |

### 🔑 Tài khoản Demo (Đã seed sẵn trong CSDL)
- **Quản trị viên (Admin):** `admin@sagelms.edu.vn` | Mật khẩu: `Password123!`
- **Giảng viên (Instructor):** `instructor@sagelms.edu.vn` | Mật khẩu: `Password123!`
- **Học viên (Student):** `student@sagelms.edu.vn` | Mật khẩu: `Password123!`

---

## 🏛️ 1. Kiến trúc Tổng thể (Architecture Diagram)

Hệ thống kết hợp 3 trụ cột chính: **CI/CD Pipeline Tự động**, **Lớp Biên & Bảo mật (Edge / DNS)** và **Hạ tầng Cloud-Native AWS (VPC Multi-AZ)**:

![SageLMS Cloud Architecture](images/sagelms_architecture.png)

---

## 🧩 2. Danh mục Microservices & Ngăn xếp Công nghệ

Hệ thống được chia nhỏ thành 9 dịch vụ độc lập tuân thủ nguyên tắc Single Responsibility:

| Microservice | Thư mục | Port | Công nghệ | Nhiệm vụ nghiệp vụ chính |
|---|---|---:|---|---|
| **Web SPA** | `apps/web` | `8080` | React 18, Vite, Tailwind CSS, Nginx | Giao diện người dùng (Học viên, Giảng viên, Quản trị viên). |
| **API Gateway** | `services/gateway` | `8080` | Spring Cloud Gateway, Java 17 | Cổng vào duy nhất cho API, rate-limiting, JWT authentication guard. |
| **Auth Service** | `services/auth-service` | `8081` | Spring Boot 3, Java 17, PostgreSQL | Quản lý đăng ký, đăng nhập, phát hành JWT token, phân quyền (RBAC). |
| **Course Service** | `services/course-service` | `8082` | Spring Boot 3, Java 17, PostgreSQL | Quản lý danh mục khóa học, bài học, phân công giảng viên, ghi danh. |
| **Content Service** | `services/content-service` | `8083` | Spring Boot 3, Amazon S3, KMS | Xử lý tài liệu học tập, upload file PDF bảo mật lên S3 với mã hóa SSE-KMS. |
| **Progress Service** | `services/progress-service` | `8084` | Spring Boot 3, Java 17, PostgreSQL | Theo dõi tiến độ học tập của học viên, đánh dấu bài học hoàn thành. |
| **Assessment Service** | `services/assessment-service` | `8085` | Spring Boot 3, Java 17, PostgreSQL | Quản lý ngân hàng câu hỏi, bài kiểm tra trắc nghiệm, chấm điểm tự động. |
| **Challenge Service** | `services/challenge-service` | `8086` | Spring Boot 3, Java 17, PostgreSQL | Quản lý bài tập thực hành, thử thách lập trình, nộp bài kiểm thử. |
| **AI Tutor Service** | `services/ai-tutor-service` | `8087` | FastAPI, Python 3.11, LangChain, Gemini | Trợ lý ảo RAG hỏi đáp dựa trên nội dung tài liệu khóa học qua Gemini API. |

---

## ⚙️ 3. Các Quyết định Kiến trúc Trọng yếu (Key Architectural Decisions)

### 1. Hạ tầng Serverless Container (AWS Fargate)
- Không cần quản trị EC2 VMs hay bảo trì Kubernetes node pools, giảm thiểu gánh nặng vận hành.
- Cấu hình mạng `awsvpc`: Mỗi task sở hữu Elastic Network Interface (ENI) và Private IP riêng trong mạng VPC, tăng cường cô lập bảo mật.
- Hỗ trợ **Rolling Updates** không gián đoạn dịch vụ (`minimumHealthyPercent = 50%`, `maximumPercent = 200%`).

### 2. Định tuyến Nội bộ qua ECS Service Connect (`sagelms.local`)
- Thay thế hoàn toàn mô hình Internal Load Balancer tốn kém.
- Các microservice giao tiếp với nhau bằng tên miền logic ngắn gọn: `auth-service:8081`, `course-service:8082`, v.v. thông qua Service Discovery cấp VPC (AWS Cloud Map).

### 3. Kiến trúc Hybrid Egress & AWS PrivateLink (VPC Endpoints)
- **Tách biệt luồng dữ liệu thông minh (Hybrid Egress):**
  - **95%+ Lưu lượng nội bộ AWS đi qua PrivateLink:** Toàn bộ quá trình kéo container image từ Amazon ECR (`.api` và `.dkr`), đọc cấu hình nhạy cảm từ AWS Secrets Manager, stream logs lên CloudWatch Logs và tải tài liệu học tập từ Amazon S3 (Gateway Endpoint) đều chạy trên **mạng cáp quang nội bộ của AWS**. Tuyệt đối không đi ra ngoài Internet, giảm thiểu tối đa độ trễ và chi phí truyền tải qua NAT Gateway ($0.059/GB).
  - **S3 Gateway Endpoint hoàn toàn miễn phí ($0.00):** Được tích hợp thẳng vào Route Table của Private Subnets.
  - **Dedicated Security Group (`sagelms-dev-vpce-sg`):** Chỉ chấp nhận kết nối HTTPS Port 443 từ nội bộ Security Group của ECS Tasks (`sagelms-dev-ecs-sg`).
  - **NAT Gateway duy nhất phục vụ SaaS External:** Duy trì một NAT Gateway chuyên trách cho dịch vụ AI Tutor Service kết nối ra ngoài Internet tới Google Gemini API.

### 4. Bảo mật Đa tầng (Defense-in-Depth)
- **Phân tách 3 lớp mạng Subnet:**
  - `Public Subnets`: Chỉ đặt Application Load Balancer và NAT Gateway.
  - `Private App Subnets`: Toàn bộ 9 microservices và các Interface VPC Endpoints chạy hoàn toàn trong mạng kín, không thể truy cập trực tiếp từ Internet.
  - `Private Data Subnets`: Cơ sở dữ liệu RDS và ElastiCache được bảo vệ ở lớp sâu nhất, chỉ chấp nhận kết nối từ Security Group của ECS Tasks.
- **Zero Static Credentials (IAM OIDC Provider):**
  - Không lưu bất kỳ `AWS_ACCESS_KEY_ID` hay `AWS_SECRET_ACCESS_KEY` dài hạn nào trên GitHub Secrets.
  - GitHub Actions xác thực thông qua **OIDC Federation Token** với AWS STS, tự động cấp quyền tạm thời (Short-lived token) để deploy.
- **Mã hóa Dữ liệu (Encryption Everywhere):**
  - Dữ liệu tĩnh (Data-at-Rest): S3 Bucket được mã hóa bởi Customer Managed Key (CMK) với **AWS KMS**; RDS PostgreSQL và ElastiCache đều bật mã hóa lưu trữ.
  - Dữ liệu truyền tải (Data-in-Transit): Bắt buộc HTTPS/TLS 1.3 qua ACM Certificate và Cloudflare Edge.

### 5. Cơ sở dữ liệu Chuẩn Production
- **Amazon RDS PostgreSQL 16.13** (đã nâng cấp giải quyết dứt điểm cảnh báo deprecation 16.9 của AWS).
- Tích hợp extension **`pgvector`** sẵn sàng cho việc lưu trữ embeddings phục vụ tìm kiếm ngữ nghĩa của AI Tutor.
- Đã nạp sẵn bộ dữ liệu khởi tạo (Seed Data): 28 khóa học, 126 bài giảng, 12 người dùng phân quyền đầy đủ.

### 6. Khả năng Quan sát Toàn diện & Cảnh báo SRE Tự Động (Observability & SNS Alerting)
- **Tập trung hóa Logs:** Toàn bộ logs ứng dụng được đẩy tự động vào **CloudWatch Log Groups** với thời gian lưu trữ 14 ngày.
- **5 Alarms SRE chủ động giám sát:**
  1. `sagelms-dev-alb-high-5xx`: Cảnh báo khi ALB trả lỗi 5XX vượt ngưỡng 10 lỗi / 2 phút.
  2. `sagelms-dev-alb-unhealthy-hosts`: Báo động tức thì khi bất kỳ container gateway/target nào rớt health check.
  3. `sagelms-dev-ecs-cpu-high`: Cảnh báo cụm Fargate quá tải CPU > 85% trong 3 phút.
  4. `sagelms-dev-ecs-memory-high`: Cảnh báo cụm Fargate quá tải bộ nhớ RAM > 85% trong 3 phút.
  5. `sagelms-dev-rds-cpu-high`: Cảnh báo cơ sở dữ liệu PostgreSQL nghẽn xử lý CPU > 80% trong 3 phút.
- **Đường ống Bắn Email Cảnh báo Tức thì (Amazon SNS):** Cả 5 alarms được liên kết với SNS Topic `sagelms-dev-alerts`, tự động gửi email thông báo chi tiết khi xảy ra sự cố (`ALARM`) và tự động gửi email xác nhận khi hệ thống tự phục hồi bình thường (`OK`).
- **CloudWatch Operations Dashboard:** Cung cấp góc nhìn thời gian thực về Request Rate, Latency, Error Rate và tình trạng tài nguyên toàn hệ thống.

---

## 🔄 4. Quy trình Tự Động Hóa CI/CD (GitHub Actions)

Mỗi khi mã nguồn được đẩy lên nhánh `main`, luồng triển khai diễn ra hoàn toàn tự động:

```text
[Code Push (main)]
       │
       ▼
[Detect Changed Service] ─── (Chỉ build những service có commit thay đổi)
       │
       ▼
[AWS OIDC Authentication] ── (Assume IAM Role không dùng access key)
       │
       ▼
[Docker Multi-Stage Build] ─ (Tối ưu kích thước image, strip build tools)
       │
       ▼
[Trivy Vulnerability Scan] ── (Quét CVE HIGH/CRITICAL trước khi release)
       │
       ▼
[Push to Amazon ECR] ─────── (Đẩy image gắn tag commit SHA & latest)
       │
       ▼
[ECS Rolling Deployment] ─── (Cập nhật Task Definition, thay thế task mượt mà)
       │
       ▼
[Post-Deploy Verification] ── (Chạy Smoke Test kiểm tra sức khỏe hệ thống)
```

---

## 📂 5. Cấu trúc Thư mục Dự án (Directory Layout)

```text
sagelms-aws-cloud/
├── apps/
│   └── web/                         # Frontend React 18 SPA (Vite + Tailwind + Nginx)
├── services/                        # 9 Microservices Backend
│   ├── gateway/                     # Spring Cloud Gateway (Port 8080)
│   ├── auth-service/                # Authentication & User Management (Port 8081)
│   ├── course-service/              # Courses & Enrollment Management (Port 8082)
│   ├── content-service/             # Lessons & S3 Storage Adapter (Port 8083)
│   ├── progress-service/            # Learning Progress Tracker (Port 8084)
│   ├── assessment-service/          # Quizzes & Assessments (Port 8085)
│   ├── challenge-service/           # Coding Challenges (Port 8086)
│   ├── ai-tutor-service/            # AI Tutor RAG with Gemini (Port 8087)
│   └── worker/                      # Background Tasks Worker
├── infra/
│   ├── aws/
│   │   └── opentofu/                # Mã nguồn Hạ tầng OpenTofu (IaC)
│   │       ├── bootstrap/           # Khởi tạo S3 Remote State & DynamoDB Locks
│   │       ├── modules/             # 15 Reusable Modules (network, alb, ecs, rds, vpc-endpoints...)
│   │       └── envs/dev/            # Orchestration môi trường Dev hoàn chỉnh
│   ├── database/                    # SQL Flyway migrations & Seed Data scripts
│   └── docker/                      # Docker Compose phục vụ chạy Local Offline
├── scripts/
│   └── aws/
│       ├── manage-cost.ps1          # Script Sleep Mode / Start Mode tiết kiệm chi phí
│       ├── smoke-test.ps1           # Bộ kiểm thử 5/5 kịch bản tích hợp tự động
│       └── seed-data.ps1            # Script nạp dữ liệu demo vào RDS Fargate
├── docs/                            # Toàn bộ tài liệu kỹ thuật & Nhật ký triển khai
│   ├── aws/
│   │   ├── PHASE_2_PRODUCTION_PLAN.md                     # Kế hoạch Production Phase 2
│   │   ├── DEPLOYMENT_CHRONICLE_AND_CONSOLE_GUIDE.md      # Cẩm nang bảng điều khiển AWS
│   │   ├── ENGINEERING_CHRONICLE_LESSONS_LEARNED.md       # Bài học kỹ thuật & Xử lý lỗi
│   │   ├── COST_OPTIMIZATION_AND_RESOURCE_SCHEDULING.md   # Hướng dẫn tối ưu chi phí
│   │   ├── VPC_ENDPOINTS_HYBRID_EGRESS_GUIDE.md           # Hướng dẫn VPC Endpoints & Hybrid Egress
│   │   ├── SRE_MONITORING_AND_SNS_ALERTING_GUIDE.md       # Cẩm nang giám sát SRE & Cảnh báo Email SNS
│   │   └── DATABASE_SEED_CHRONICLE_AND_GUIDE.md           # Hướng dẫn seed dữ liệu & pgvector
└── .github/workflows/               # GitHub Actions CI/CD Pipelines
    ├── cd-aws.yml                   # Pipeline CD deploy ECR & ECS Fargate
    ├── ci-pr.yml                    # Pipeline CI kiểm tra PR (Gitleaks, Tests)
    └── infra-plan-aws.yml           # Pipeline OpenTofu Plan & Validation
```

### 📚 5.1 Cẩm Nang Kỹ Thuật & Vận Hành Chuyên Sâu (Technical Chronicles & Guides)

| Tài liệu Hướng dẫn | Nội dung & Giá trị Kỹ thuật |
|---|---|
| 🔗 [VPC_ENDPOINTS_HYBRID_EGRESS_GUIDE.md](docs/aws/VPC_ENDPOINTS_HYBRID_EGRESS_GUIDE.md) | **Kiến trúc Hybrid Egress (AWS PrivateLink & Gateway Endpoint):** Tách luồng nội bộ ECR, S3, Secrets Manager, CloudWatch Logs chạy qua PrivateLink, chỉ giữ NAT Gateway cho Gemini API; hướng dẫn kiểm tra Console và phân giải Private DNS. |
| 🔗 [SRE_MONITORING_AND_SNS_ALERTING_GUIDE.md](docs/aws/SRE_MONITORING_AND_SNS_ALERTING_GUIDE.md) | **Thiết lập Giám sát SRE & Cảnh báo Sự cố (CloudWatch + SNS):** Cấu hình 5 Metric Alarms (ALB 5XX, Host chết, CPU, Memory, RDS), luồng bắn Email tức thì qua Amazon SNS Topic `sagelms-dev-alerts`, kịch bản test giả lập sự cố. |
| 🔗 [DEPLOYMENT_CHRONICLE_AND_CONSOLE_GUIDE.md](docs/aws/DEPLOYMENT_CHRONICLE_AND_CONSOLE_GUIDE.md) | **Cẩm nang Bảng điều khiển AWS Console:** Hướng dẫn trực quan từng bước tra cứu và giám sát ECS Cluster, Service Connect, Target Groups, ACM Certificate và CloudWatch Dashboard. |
| 🔗 [ENGINEERING_CHRONICLE_LESSONS_LEARNED.md](docs/aws/ENGINEERING_CHRONICLE_LESSONS_LEARNED.md) | **Nhật ký Kỹ thuật & Bài học Kinh nghiệm:** Tổng hợp chi tiết các lỗi nan giải (Cloudflare SSL redirect loop, Docker Multi-stage, Service Connect DNS, Flyway migration) và giải pháp khắc phục triệt để. |
| 🔗 [COST_OPTIMIZATION_AND_RESOURCE_SCHEDULING.md](docs/aws/COST_OPTIMIZATION_AND_RESOURCE_SCHEDULING.md) | **Chiến lược Tối ưu Chi phí Đám mây (FinOps):** Cơ chế Sleep/Start Mode thông minh (`manage-cost.ps1`) tự động tắt/bật tài nguyên ngoài giờ làm việc, tiết kiệm 60-70% ngân sách AWS. |
| 🔗 [DATABASE_SEED_CHRONICLE_AND_GUIDE.md](docs/aws/DATABASE_SEED_CHRONICLE_AND_GUIDE.md) | **Cẩm nang CSDL PostgreSQL 16 & Seed Data:** Cài đặt tiện ích mở rộng `pgvector`, quy trình nạp 28 khóa học, 126 bài giảng và tài khoản mẫu vào Fargate/RDS. |
| 🔗 [PHASE_2_PRODUCTION_PLAN.md](docs/aws/PHASE_2_PRODUCTION_PLAN.md) | **Kế hoạch Mở rộng Lên Production (Phase 2):** Lộ trình kiến trúc chuẩn bị cho môi trường Production (Multi-AZ RDS Multi-Region, AWS WAF, Redis Cluster, Auto-scaling policies). |

---

## 🚀 6. Hướng dẫn Khởi chạy & Vận hành

### 6.1 Chạy Thử nghiệm Cục bộ (Local Offline với Docker Compose)
Nếu không có tài khoản AWS, bạn vẫn có thể khởi động toàn bộ hệ thống trên máy cá nhân:
```bash
# 1. Khởi động PostgreSQL 16 (pgvector) và Redis 7
docker compose -f infra/docker/docker-compose.yml up -d postgres redis

# 2. Khởi chạy một service bất kỳ (ví dụ: Auth Service)
cd services/auth-service
./mvnw spring-boot:run
```

### 6.2 Triển khai lên AWS bằng OpenTofu
```powershell
# Bước 1: Khởi tạo Remote State (Chỉ chạy 1 lần đầu)
cd infra/aws/opentofu/bootstrap
tofu init && tofu apply -auto-approve

# Bước 2: Triển khai toàn bộ hạ tầng Dev
cd ../envs/dev
tofu init
tofu plan
tofu apply -auto-approve
```

### 6.3 Kiểm thử Hệ thống (Smoke Test)
Kiểm tra sức khỏe 5/5 kịch bản thực tế trên domain thật:
```powershell
.\scripts\aws\smoke-test.ps1 -BaseUrl "https://sagelms.id.vn"
```

---

## 💰 7. Quản lý Chi phí Thông minh (Cost Optimization Protocol)

Để tránh phát sinh chi phí điện toán đám mây ngoài giờ làm việc, dự án được tích hợp sẵn công cụ đưa hệ thống vào **Chế độ Ngủ (Sleep Mode)**:

```powershell
# Cho hệ thống đi ngủ (Scale 9 ECS tasks về 0, tạm dừng RDS PostgreSQL) -> Tiết kiệm 60-70% chi phí
.\scripts\aws\manage-cost.ps1 -Action stop

# Đánh thức hệ thống dậy (Khởi động lại RDS và 9 ECS tasks) -> Sẵn sàng hoạt động trong 2-3 phút
.\scripts\aws\manage-cost.ps1 -Action start

# Kiểm tra trạng thái hiện tại của tài nguyên
.\scripts\aws\manage-cost.ps1 -Action status
```

---

## 📄 8. Giấy phép (License)
Dự án được phát hành theo giấy phép mã nguồn mở [MIT License](LICENSE).
