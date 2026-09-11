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

### 🔑 Tài khoản Demo (Đã seed sẵn trong CSDL)
- **Quản trị viên (Admin):** `admin@sagelms.edu.vn` | Mật khẩu: `Password123!`
- **Giảng viên (Instructor):** `instructor@sagelms.edu.vn` | Mật khẩu: `Password123!`
- **Học viên (Student):** `student@sagelms.edu.vn` | Mật khẩu: `Password123!`

---

## 🏛️ 1. Kiến trúc Tổng thể (Architecture Diagram)

Hệ thống kết hợp 3 trụ cột chính: **CI/CD Pipeline Tự động**, **Lớp Biên & Bảo mật (Edge / DNS)** và **Hạ tầng Cloud-Native AWS (VPC Multi-AZ)**:

```mermaid
flowchart TB
    %% ==========================================
    %% SUBGRAPH 1: CI/CD PIPELINE
    %% ==========================================
    subgraph CICD["🚀 CI/CD Automation Pipeline (GitHub Actions)"]
        Dev["👨‍💻 Developer\n(Git Push main)"] -->|Trigger push| GHA["GitHub Actions Runner\n(.github/workflows/cd-aws.yml)"]
        GHA -->|1. AssumeRoleWithWebIdentity| STS["AWS STS\n(GitHub OIDC Role)"]
        STS -.->|Short-lived Token| GHA
        GHA -->|2. Docker Build & Multi-stage| Bld["Image Builder"]
        Bld -->|3. Vulnerability Scan| Trivy["Trivy Security Scanner\n(Severity: HIGH,CRITICAL)"]
        Trivy -->|4. Push Image| ECR["Amazon ECR\n(9 Repositories)"]
        GHA -->|5. Deploy & Update Service| ECS_Deploy["Amazon ECS Service\n(Fargate Rolling Update)"]
    end

    %% ==========================================
    %% SUBGRAPH 2: EDGE & NETWORK
    %% ==========================================
    subgraph Edge["🌍 Edge Layer & Global DNS"]
        Client["📱 End-Users / Browsers"]
        CF["Cloudflare Edge Network\n- DNS CNAME Flattening (@)\n- Proxy & DDoS Protection\n- Full (strict) SSL/TLS"]
        Client -->|HTTPS :443| CF
        Client -.->|HTTP :80| CF
    end

    %% ==========================================
    %% SUBGRAPH 3: AWS CLOUD INFRASTRUCTURE
    %% ==========================================
    subgraph AWS["☁️ AWS Cloud (Region: ap-southeast-1 / Singapore)"]
        subgraph VPC["VPC: sagelms-dev-vpc (10.0.0.0/16)"]
            
            %% Public Subnets
            subgraph PublicSubnets["🌐 Public Subnets (AZ-1a & AZ-1b)"]
                IGW["Internet Gateway"]
                NAT["NAT Gateway\n(Elastic IP)"]
                ALB["Application Load Balancer (ALB)\n- HTTPS :443 (ACM Certificate)\n- HTTP :80 (301 Redirect -> HTTPS)"]
            end

            %% Private App Subnets
            subgraph PrivateApp["🔒 Private App Subnets (AZ-1a & AZ-1b)"]
                subgraph ECS_Cluster["Amazon ECS Cluster: sagelms-dev-ecs (AWS Fargate)"]
                    Web["🖥️ Web SPA\n(React 18 + Nginx)\nPort: 8080"]
                    Gateway["🚪 API Gateway\n(Spring Cloud Gateway)\nPort: 8080"]
                    
                    subgraph SC["ECS Service Connect (Namespace: sagelms.local)"]
                        Auth["🔐 Auth Service\n(Port: 8081)"]
                        Course["📚 Course Service\n(Port: 8082)"]
                        Content["📁 Content Service\n(Port: 8083)"]
                        Progress["📈 Progress Service\n(Port: 8084)"]
                        Assess["📝 Assessment Service\n(Port: 8085)"]
                        Challenge["💻 Challenge Service\n(Port: 8086)"]
                        AI["🤖 AI Tutor Service\n(FastAPI + Gemini RAG)\nPort: 8087"]
                    end
                end
            end

            %% Private Data Subnets
            subgraph PrivateData["🗄️ Private Data Subnets (AZ-1a & AZ-1b)"]
                RDS[("🐘 Amazon RDS PostgreSQL 16.13\n(+ pgvector extension)\nPort: 5432")]
                Redis[("⚡ Amazon ElastiCache\n(Redis 7.1 Cluster)\nPort: 6379")]
            end
        end

        %% Managed Cloud Services
        subgraph AWS_Services["🛡️ AWS Managed & Security Services"]
            S3["🪣 Amazon S3\n(sagelms-dev-materials)\nPrivate Bucket"]
            KMS["🔑 AWS KMS\n(Customer Managed Key)\nSSE-KMS Encryption"]
            Secrets["🤫 AWS Secrets Manager\n(JWT, DB, API Keys)"]
            CW["📊 Amazon CloudWatch\n- Log Groups (/ecs/...)\n- Metric Alarms (5XX, CPU, Health)\n- Operations Dashboard"]
            ACM["📜 AWS Certificate Manager (ACM)\n(sagelms.id.vn)"]
        end
    end

    %% Traffic Routing
    CF -->|HTTPS Traffic| ALB
    ACM -.->|TLS Certificate| ALB
    ALB -->|Path: /, /healthz, /assets/*| Web
    ALB -->|Path: /api/v1/*| Gateway
    
    %% Internal Service Connect Communication
    Gateway -->|HTTP sagelms.local| Auth
    Gateway -->|HTTP sagelms.local| Course
    Gateway -->|HTTP sagelms.local| Content
    Gateway -->|HTTP sagelms.local| Progress
    Gateway -->|HTTP sagelms.local| Assess
    Gateway -->|HTTP sagelms.local| Challenge
    Gateway -->|HTTP sagelms.local| AI

    %% Data Connections
    Auth & Course & Progress & Assess & Challenge -->|Read/Write 5432| RDS
    Gateway & Auth -->|Cache/Token 6379| Redis
    Content -->|Upload Documents| S3
    S3 -.->|SSE-KMS Encryption| KMS
    
    %% Security & Config Injections
    Secrets -.->|Inject at runtime| Gateway & Auth & AI
    PrivateApp -->|Outbound traffic / External API| NAT --> IGW
    AI -->|Gemini API Query via NAT| ExtAI["🌐 Google Gemini API"]

    %% Deploy Connection
    ECS_Deploy -.->|Update Tasks| ECS_Cluster
    ECR -.->|Pull Images| ECS_Cluster
    ECS_Cluster -.->|Stdout/Stderr| CW
```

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

### 3. Bảo mật Đa tầng (Defense-in-Depth)
- **Phân tách 3 lớp mạng Subnet:**
  - `Public Subnets`: Chỉ đặt Application Load Balancer và NAT Gateway.
  - `Private App Subnets`: Toàn bộ 9 microservices chạy hoàn toàn trong mạng kín, không thể truy cập trực tiếp từ Internet.
  - `Private Data Subnets`: Cơ sở dữ liệu RDS và ElastiCache được bảo vệ ở lớp sâu nhất, chỉ chấp nhận kết nối từ Security Group của ECS Tasks.
- **Zero Static Credentials (IAM OIDC Provider):**
  - Không lưu bất kỳ `AWS_ACCESS_KEY_ID` hay `AWS_SECRET_ACCESS_KEY` dài hạn nào trên GitHub Secrets.
  - GitHub Actions xác thực thông qua **OIDC Federation Token** với AWS STS, tự động cấp quyền tạm thời (Short-lived token) để deploy.
- **Mã hóa Dữ liệu (Encryption Everywhere):**
  - Dữ liệu tĩnh (Data-at-Rest): S3 Bucket được mã hóa bởi Customer Managed Key (CMK) với **AWS KMS**; RDS PostgreSQL và ElastiCache đều bật mã hóa lưu trữ.
  - Dữ liệu truyền tải (Data-in-Transit): Bắt buộc HTTPS/TLS 1.3 qua ACM Certificate và Cloudflare Edge.

### 4. Cơ sở dữ liệu Chuẩn Production
- **Amazon RDS PostgreSQL 16.13** (đã nâng cấp giải quyết dứt điểm cảnh báo deprecation 16.9 của AWS).
- Tích hợp extension **`pgvector`** sẵn sàng cho việc lưu trữ embeddings phục vụ tìm kiếm ngữ nghĩa của AI Tutor.
- Đã nạp sẵn bộ dữ liệu khởi tạo (Seed Data): 28 khóa học, 126 bài giảng, 12 người dùng phân quyền đầy đủ.

### 5. Khả năng Quan sát Toàn diện (Observability)
- Toàn bộ logs ứng dụng được đẩy tự động vào **CloudWatch Log Groups** với thời gian lưu trữ 14 ngày.
- 3 Alarms chủ động theo dõi: Lỗi ALB 5XX, số lượng Unhealthy Hosts, ngưỡng ECS CPU > 85%.
- **CloudWatch Operations Dashboard** cung cấp góc nhìn toàn cảnh về hiệu năng và lưu lượng thực tế.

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
│   │       ├── modules/             # 14 Reusable Modules (network, alb, ecs, rds...)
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
│   │   └── COST_OPTIMIZATION_AND_RESOURCE_SCHEDULING.md   # Hướng dẫn tối ưu chi phí
└── .github/workflows/               # GitHub Actions CI/CD Pipelines
    ├── cd-aws.yml                   # Pipeline CD deploy ECR & ECS Fargate
    ├── ci-pr.yml                    # Pipeline CI kiểm tra PR (Gitleaks, Tests)
    └── infra-plan-aws.yml           # Pipeline OpenTofu Plan & Validation
```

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
