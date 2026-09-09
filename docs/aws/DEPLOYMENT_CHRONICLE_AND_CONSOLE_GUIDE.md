# Sơ Đồ & Nhật Ký Triển Khai Toàn Diện Hệ Thống SageLMS Trên AWS Cloud
## Cùng Cẩm Nang Hướng Dẫn Giám Sát Chi Tiết Trên AWS Management Console

> **Mục đích tài liệu:**
> Tài liệu này được biên soạn nhằm giải thích **tường tận 100%** toàn bộ các bước, các lệnh, cú pháp, tham số, quyết định cấu hình và cơ chế hoạt động của từng dịch vụ trong hệ sinh thái SageLMS trên AWS Cloud (`ap-southeast-1`).
> Đồng thời cung cấp cẩm nang **"Click-by-Click"** (từng bước nhấp chuột) trên giao diện Web AWS Management Console để bạn tự tay kiểm tra, giám sát và vận hành toàn bộ khối lượng công việc (workloads).

---

# MỤC LỤC
1. [Sơ Đồ Kiến Trúc Hệ Thống (End-to-End Architecture)](#1-sơ-đồ-kiến-trúc-hệ-thống)
2. [Chi Tiết 9 Microservices & Cơ Chế Hoạt Động](#2-chi-tiết-9-microservices--cơ-chế-hoạt-động)
3. [Nhật Ký Lệnh & Cấu Hình Đã Thực Thi (Chronology of Commands)](#3-nhật-ký-lệnh--cấu-hình-đã-thực-thi)
4. [Các Sự Cố Kỹ Thuật Đã Xử Lý Khi Triển Khai Thực Tế](#4-các-sự-cố-kỹ-thuật-đã-xử-lý-khi-triển-khai-thực-tế)
5. [Cẩm Nang Hướng Dẫn Thao Tác Trên AWS Management Console](#5-cẩm-nang-hướng-dẫn-thao-tác-trên-aws-management-console)
6. [Các Lệnh Kiểm Thử & Giám Sát Từ Terminal](#6-các-lệnh-kiểm-thử--giám-sát-từ-terminal)

---

# 1. Sơ Đồ Kiến Trúc Hệ Thống

```mermaid
flowchart TB
    subgraph Internet ["INTERNET (Public)"]
        User["Người dùng / Trình duyệt"]
        Dev["Developer / CI/CD"]
    end

    subgraph AWS_Cloud ["AWS Cloud (Region: ap-southeast-1 - Singapore)"]
        subgraph VPC ["VPC: 10.20.0.0/16 (sagelms-dev-vpc)"]
            
            subgraph Public_Subnets ["Public Subnets (AZ-a: 10.20.1.0/24, AZ-b: 10.20.2.0/24)"]
                ALB["Application Load Balancer\nsagelms-dev-alb\n(Port 80 HTTP / 443 HTTPS)"]
                NAT["NAT Gateway\n(Cho phép Private Subnet ra Internet tải package)"]
                IGW["Internet Gateway"]
            end

            subgraph Private_App_Subnets ["Private App Subnets (AZ-a: 10.20.11.0/24, AZ-b: 10.20.12.0/24)"]
                subgraph ECS_Cluster ["ECS Cluster Fargate (sagelms-dev-ecs)"]
                    TG_Web["Target Group Web\n(Port 8080)"] --> Web["sagelms/web\nVue 3 + Vite + Nginx\n(10.20.11.118:8080)"]
                    TG_GW["Target Group Gateway\n(Port 8080)"] --> GW["sagelms/gateway\nSpring Cloud Gateway\n(10.20.11.24:8080)"]

                    subgraph Service_Connect ["ECS Service Connect Mesh (sagelms.local)"]
                        GW -->|Envoy Proxy\n127.255.0.3:8081| Auth["auth-service:8081\n(Spring Boot)"]
                        GW -->|Envoy Proxy:8082| Course["course-service:8082\n(Spring Boot)"]
                        GW -->|Envoy Proxy:8083| Content["content-service:8083\n(Spring Boot + AWS SDK v2)"]
                        GW -->|Envoy Proxy:8084| Progress["progress-service:8084\n(Spring Boot)"]
                        GW -->|Envoy Proxy:8085| Assessment["assessment-service:8085\n(Spring Boot)"]
                        GW -->|Envoy Proxy:8086| Challenge["challenge-service:8086\n(Node.js Fastify)"]
                        GW -->|Envoy Proxy:8087| AITutor["ai-tutor-service:8087\n(Python FastAPI)"]
                    end
                end
            end

            subgraph Private_Data_Subnets ["Private Data Subnets (AZ-a: 10.20.21.0/24, AZ-b: 10.20.22.0/24)"]
                RDS[("Amazon RDS PostgreSQL 16.9\n+ pgvector extension\nsagelms-dev-rds:5432")]
                Redis[("Amazon ElastiCache Redis 7.1\nsagelms-dev-redis:6379")]
            end
        end

        subgraph AWS_Managed_Services ["AWS Managed Services"]
            S3["Amazon S3 Bucket\nsagelms-dev-materials-73434781\n(Mã hóa SSE-KMS)"]
            KMS["AWS KMS\nCustomer Managed Key (CMK)"]
            SM["AWS Secrets Manager\n(DB, JWT, Gateway secrets)"]
            CW["Amazon CloudWatch\n(Logs + Alarms + Dashboard)"]
            ECR["Amazon ECR\n(9 Container Repositories)"]
        end
    end

    User -->|HTTP Request| ALB
    ALB -->|Đường dẫn: /*| TG_Web
    ALB -->|Đường dẫn: /api/v1/*| TG_GW

    Auth -->|Flyway / JPA| RDS
    Course -->|JPA Queries| RDS
    Content -->|Lưu trữ file khóa học| S3
    Content -->|Mã hóa file| KMS
    Auth -->|Lưu Session & Revoked Tokens| Redis
    GW -->|Lấy JWT Secret| SM
    Auth -->|Lấy DB User/Password & JWT Secret| SM
    ECS_Cluster -.->|Đẩy Log container| CW
```

---

# 2. Chi Tiết 9 Microservices & Cơ Chế Hoạt Động

Mỗi service trong hệ thống đảm nhiệm một trách nhiệm nghiệp vụ chuyên biệt (Separation of Concerns), được đóng gói thành container độc lập và kết nối mạng nội bộ bảo mật:

| # | Tên Microservice | Ngôn ngữ & Framework | Cổng nội bộ | Trách nhiệm nghiệp vụ chính | Cơ sở dữ liệu / Lưu trữ |
|---|---|---|:---:|---|---|
| **1** | **`sagelms/web`** | Vue 3, Vite, TypeScript, Nginx | `8080` | Giao diện người dùng Web SPA (Single Page Application). Phục vụ HTML/CSS/JS tĩnh thông qua Nginx unprivileged non-root. | Không dùng DB trực tiếp. Gọi API qua Gateway. |
| **2** | **`sagelms/gateway`** | Java 17, Spring Boot, Spring Cloud Gateway WebFlux | `8080` | Cổng API tập trung duy nhất (API Gatekeeper). Kiểm tra tính hợp lệ của JWT Token, áp dụng CORS, rate-limiting, và định tuyến traffic đến các service nội bộ. | Không dùng DB. Đọc bí mật JWT từ AWS Secrets Manager. |
| **3** | **`sagelms/auth-service`** | Java 17, Spring Boot, Spring Security, Hibernate | `8081` | Quản lý định danh (IAM): Đăng ký, đăng nhập, cấp phát JWT accessToken và refreshToken, phân quyền (Admin, Instructor, Student). | **RDS PostgreSQL 16** (Schema `auth`), **ElastiCache Redis** (Blacklist token). |
| **4** | **`sagelms/course-service`** | Java 17, Spring Boot, Spring Data JPA | `8082` | Quản lý danh mục khóa học, chương trình học (Curriculum), bài giảng, phân loại danh mục, trạng thái xuất bản khóa học. | **RDS PostgreSQL 16** (Schema `course`). |
| **5** | **`sagelms/content-service`** | Java 17, Spring Boot, AWS SDK v2 (`s3`) | `8083` | Quản lý tài liệu học tập, slide bài giảng, file PDF. Upload và download an toàn qua Amazon S3 với mã hóa SSE-KMS. | **Amazon S3** (`sagelms-dev-materials-*`), **AWS KMS**. |
| **6** | **`sagelms/progress-service`** | Java 17, Spring Boot, Spring Data JPA | `8084` | Theo dõi tiến độ học tập của sinh viên: tỷ lệ hoàn thành bài học, đánh dấu bài học đã xem, cấp chứng chỉ. | **RDS PostgreSQL 16** (Schema `progress`). |
| **7** | **`sagelms/assessment-service`** | Java 17, Spring Boot | `8085` | Quản lý câu hỏi trắc nghiệm, bài kiểm tra (Quiz/Exam), chấm điểm tự động và lưu trữ lịch sử làm bài. | **RDS PostgreSQL 16** (Schema `assessment`). |
| **8** | **`sagelms/challenge-service`** | Node.js, Fastify, TypeScript | `8086` | Nền tảng thử thách lập trình trực tuyến (Coding Challenges): nhận code sinh viên gửi, kích hoạt môi trường sandbox chấm điểm. | **RDS PostgreSQL 16** (Schema `challenge`). |
| **9** | **`sagelms/ai-tutor-service`** | Python 3.11, FastAPI, LangChain / Gemini | `8087` | Trợ lý ảo AI thông minh (AI Tutor): trả lời thắc mắc của sinh viên dựa trên tài liệu khóa học qua kỹ thuật RAG (Retrieval-Augmented Generation). | **RDS PostgreSQL 16** với extension **`pgvector`** để lưu trữ vector embedding. |

---

# 3. Nhật Ký Lệnh & Cấu Hình Đã Thực Thi

Dưới đây là toàn bộ các lệnh đã chạy, kèm theo mục đích và ý nghĩa kỹ thuật chi tiết:

### Giai Đoạn 0: Dọn dẹp & Khởi tạo Git Mới
```powershell
# 1. Xóa các tài nguyên GCP, Kubernetes và báo cáo luận văn cũ để tinh giản repo
Remove-Item -Recurse -Force infra/k8s/
Remove-Item -Recurse -Force infra/opentofu/
Remove-Item -Recurse -Force report/

# 2. Khởi tạo kho chứa Git mới tinh không kế thừa commit cũ
git init -b main
git remote add origin https://github.com/daithang59/sagelms-aws-cloud.git
git add .
git commit -m "feat(aws): initialize clean repository for AWS Cloud migration"
git push -u origin main
```
*Ý nghĩa:* Giải phóng hơn 200MB dung lượng file nhị phân của Terraform GCP cũ và file PDF luận văn, tạo một kho Git sạch cho kiến trúc AWS.

---

### Giai Đoạn 1: S3 Adapter Cho `content-service`
Thêm dependency AWS SDK v2 vào file [services/content-service/pom.xml](file:///c:/sagelms/services/content-service/pom.xml):
```xml
<dependency>
    <groupId>software.amazon.awssdk</groupId>
    <artifactId>s3</artifactId>
    <version>2.29.50</version>
</dependency>
```
Viết lớp `S3FileStorageService.java` áp dụng interface `FileStorageService` để đẩy file lên Amazon S3 kèm header mã hóa server-side `ServerSideEncryption.AWS_KMS`.
```powershell
# Chạy toàn bộ unit test của content-service
./mvnw.cmd test -f services/content-service/pom.xml
```
*Kết quả:* 29/29 bài kiểm tra chạy thành công 100%.

---

### Giai Đoạn 2: Khởi tạo Remote State Backend (Bootstrap)
Để quản lý hạ tầng bằng mã (IaC) một cách chuyên nghiệp và an toàn trong nhóm làm việc, ta tạo một S3 bucket riêng để chứa file `terraform.tfstate` và một bảng DynamoDB để "khóa" (lock) trạng thái khi có người đang chạy lệnh:
```powershell
cd infra/aws/opentofu/bootstrap

# Khởi tạo provider AWS
tofu init

# Áp dụng tạo S3 Bucket & DynamoDB Lock Table
tofu apply -auto-approve
```
*Tài nguyên được tạo ra:*
- S3 Bucket: `sagelms-tofu-state-900069968619-2652189e` (bật Versioning để lưu lịch sử và mã hóa AES256).
- DynamoDB Table: `sagelms-tofu-locks` (khóa trạng thái bằng thuộc tính `LockID`).

---

### Giai Đoạn 3: Triển Khai Toàn Bộ Hạ Tầng AWS (Môi trường `dev`)
Sau khi kích hoạt backend S3 trong file [infra/aws/opentofu/envs/dev/backend.tf](file:///c:/sagelms/infra/aws/opentofu/envs/dev/backend.tf):
```powershell
cd infra/aws/opentofu/envs/dev

# Khởi tạo và kết nối state từ xa về S3
tofu init

# Triển khai toàn bộ 120 tài nguyên AWS
tofu apply -auto-approve
```
*14 Module OpenTofu được triển khai bao gồm:*
1. **`network`**: VPC 2 AZs, Subnet Public, Subnet Private App, Subnet Private Data, NAT Gateway, Route Tables.
2. **`security`**: 4 Security Groups (ALB mở 80/443; ECS chỉ nhận từ ALB; RDS/Redis chỉ nhận từ ECS).
3. **`kms`**: Khóa Customer Managed Key (CMK) tự động xoay vòng key hàng năm.
4. **`s3`**: Bucket tài liệu `sagelms-dev-materials-*` chặn hoàn toàn truy cập công khai (Block Public Access).
5. **`secrets`**: Tạo 5 nhóm bí mật trên Secrets Manager (mật khẩu DB, chuỗi mã hóa JWT, shared key).
6. **`iam`**: OIDC Provider liên kết GitHub Actions, ECS Task Execution Role, ECS Task Roles.
7. **`rds`**: PostgreSQL 16.9 với `pgvector` trên subnet riêng biệt.
8. **`elasticache`**: Cụm cache Redis 7.1.
9. **`ecr`**: 9 kho chứa container image có chính sách tự dọn dẹp giữ lại 30 images gần nhất.
10. **`ecs-cluster`**: Cụm Fargate `sagelms-dev-ecs` tích hợp tính năng Container Insights.
11. **`service-connect`**: Namespace `sagelms.local` định tuyến nội bộ thông qua Envoy proxy.
12. **`alb`**: Bộ cân bằng tải internet-facing định tuyến đường dẫn `/api/v1/*` và `/*`.
13. **`monitoring`**: 9 CloudWatch Log Groups, 3 Alarms (5xx errors, unhealthiness, CPU) và 1 Operations Dashboard.
14. **`ecs-service`**: Task Definition và Service Fargate cho từng microservice.

---

### Giai Đoạn 4: Build và Push 9 Docker Images Lên ECR
Sử dụng script PowerShell tự động hóa [scripts/aws/build-and-push-all.ps1](file:///c:/sagelms/scripts/aws/build-and-push-all.ps1):
```powershell
# Đăng nhập Docker vào AWS ECR Registry
aws ecr get-login-password --region ap-southeast-1 | docker login --username AWS --password-stdin 900069968619.dkr.ecr.ap-southeast-1.amazonaws.com

# Chạy build và push toàn bộ 9 images
.\scripts\aws\build-and-push-all.ps1 -Region "ap-southeast-1" -AccountId "900069968619"
```
*Các lệnh Docker thực thi ngầm bên trong script:*
```powershell
# Ví dụ build và push web:
docker build -t 900069968619.dkr.ecr.ap-southeast-1.amazonaws.com/sagelms/web:latest -f apps/web/Dockerfile .
docker push 900069968619.dkr.ecr.ap-southeast-1.amazonaws.com/sagelms/web:latest

# Ví dụ build và push gateway:
docker build -t 900069968619.dkr.ecr.ap-southeast-1.amazonaws.com/sagelms/gateway:latest -f services/gateway/Dockerfile .
docker push 900069968619.dkr.ecr.ap-southeast-1.amazonaws.com/sagelms/gateway:latest

# Tương tự cho auth-service, course-service, content-service, progress-service, assessment-service, challenge-service, ai-tutor-service
```

---

# 4. Các Sự Cố Kỹ Thuật Đã Xử Lý Khi Triển Khai Thực Tế

Trong môi trường thực tế của AWS, chúng ta đã phát hiện và xử lý chuẩn xác 3 vấn đề kỹ thuật:

### 1. Phiên Bản PostgreSQL trên AWS RDS Singapore
- **Triệu chứng:** Khi chạy `tofu apply` với `engine_version = "16.4"`, AWS API trả về lỗi: `InvalidParameterCombination: Cannot find version 16.4 for postgres`.
- **Nguyên nhân:** AWS đã nâng mức hỗ trợ tối thiểu của PostgreSQL 16 tại khu vực `ap-southeast-1` lên phiên bản `16.9`.
- **Cách xử lý:** Cập nhật biến `engine_version` trong file [infra/aws/opentofu/modules/rds/variables.tf](file:///c:/sagelms/infra/aws/opentofu/modules/rds/variables.tf) thành `"16.9"`. Quá trình tạo RDS sau đó hoàn thành suôn sẻ.

### 2. Cổng Lắng Nghe Của Container Web Frontend (Nginx Non-Root)
- **Triệu chứng:** Container `sagelms/web` bị Target Group đánh dấu là `unhealthy` khi kiểm tra trên cổng 80.
- **Nguyên nhân:** Dockerfile của Web sử dụng image cơ sở `nginxinc/nginx-unprivileged:alpine`. Vì lý do bảo mật, người dùng không có quyền root trong Linux không được bind vào các cổng dưới 1024, do đó Nginx bên trong container lắng nghe ở cổng **8080** thay vì 80.
- **Cách xử lý:** 
  1. Cập nhật `container_port = 8080` trong cấu hình ECS Service Web tại [infra/aws/opentofu/envs/dev/main.tf](file:///c:/sagelms/infra/aws/opentofu/envs/dev/main.tf).
  2. Do AWS ECS không cho phép thay đổi cổng container trên một service đã tạo mà không recreate, ta dùng lệnh hủy service cũ và khởi tạo service mới:
     ```powershell
     aws ecs delete-service --cluster sagelms-dev-ecs --service web --force
     tofu apply -target=module.svc_web -auto-approve
     ```
  3. Kết quả: Target Group `sagelms-dev-tg-web` chuyển sang trạng thái **`healthy`** ngay lập tức.

### 3. Đường Dẫn Kiểm Tra Sức Khỏe (Health Check Path) Của API Gateway
- **Triệu chứng:** ALB báo lỗi unhealthy cho Target Group Gateway khi gọi đường dẫn `/api/v1/actuator/health`.
- **Nguyên nhân:** Trong Spring Boot Actuator, endpoint kiểm tra sức khỏe mặc định nằm ở gốc `/actuator/health`. Vì Gateway đứng ở tầng cửa khẩu mạng, các request vào `/api/v1/*` được bảo vệ bởi bộ lọc xác thực bảo mật.
- **Cách xử lý:** Điều chỉnh cấu hình trong file [infra/aws/opentofu/modules/alb/main.tf](file:///c:/sagelms/infra/aws/opentofu/modules/alb/main.tf):
  ```hcl
  health_check {
    path = "/actuator/health"
    port = "traffic-port"
  }
  ```
  Target Group `sagelms-dev-tg-gateway` lập tức đạt trạng thái **`healthy`**.

---

# 5. Cẩm Nang Hướng Dẫn Thao Tác Trên AWS Management Console

Dưới đây là hướng dẫn **Click-by-Click** chi tiết từng bước trên giao diện Console AWS để bạn tự mình xem và kiểm tra mọi thành phần đã triển khai:

> ⚠️ **LƯU Ý ĐẦU TIÊN KHI MỞ CONSOLE:**
> Luôn nhìn lên góc trên bên phải màn hình cạnh tên tài khoản của bạn, đảm bảo vùng hiển thị là **Singapore (`ap-southeast-1`)**. Nếu đang ở vùng khác (như N. Virginia `us-east-1`), bạn sẽ không thấy tài nguyên nào.

---

## Bước 1: Xem Cụm Máy Chủ Container (Amazon ECS)
1. Trên thanh tìm kiếm trên cùng của AWS Console, gõ **`ECS`** -> chọn **Elastic Container Service**.
2. Tại menu bên trái, nhấp vào **Clusters** -> Bạn sẽ thấy cụm **`sagelms-dev-ecs`**.
3. Bấm vào tên cụm `sagelms-dev-ecs`:
   - **Tab Services:** Bạn sẽ thấy danh sách đầy đủ 9 service (`web`, `gateway`, `auth-service`, `course-service`, v.v.). Cột **Desired tasks** và **Running tasks** đều hiển thị là `1 / 1` màu xanh lá cây.
   - **Tab Tasks:** Xem danh sách 9 task Fargate đang chạy thực tế. Mỗi task được cấp một địa chỉ IP riêng trong dải Private IP của VPC (ví dụ `10.20.11.24`).
   - **Xem chi tiết 1 Service (ví dụ `gateway`):**
     + Nhấp vào service `gateway` -> Vào tab **Tasks** -> Nhấp vào chuỗi mã Task ID (ví dụ: `08824b4344...`).
     + Cuộn xuống phần **Containers**: Bạn sẽ thấy có 2 container đang chạy song song:
       1. `gateway`: Container Spring Boot chính.
       2. `ecs-service-connect-...`: Container Sidecar Envoy Proxy tự động quản lý kết nối Service Connect.
     + Nhấp vào tab **Logs** ngay trong task: Bạn sẽ thấy log khởi động của Spring Cloud Gateway thời gian thực!

---

## Bước 2: Xem Bảng Giám Sát Tập Trung (CloudWatch Dashboard)
1. Trên thanh tìm kiếm, gõ **`CloudWatch`** -> chọn dịch vụ CloudWatch.
2. Tại menu bên trái, nhấp vào mục **Dashboards**.
3. Nhấp vào dashboard có tên: **`sagelms-dev-operations`**.
4. Bạn sẽ thấy giao diện giám sát tổng quan thời gian thực gồm nhiều biểu đồ trực quan:
   - **ALB Request Count:** Số lượng yêu cầu người dùng gửi vào hệ thống.
   - **ALB 5xx & 4xx Errors:** Số lỗi máy chủ hoặc lỗi client.
   - **Target Response Time:** Thời gian phản hồi của Gateway và Web (tính bằng mili-giây).
   - **ECS CPU & Memory Utilization:** Tỷ lệ phần trăm tiêu thụ CPU và RAM của cụm ECS Fargate.
5. **Xem Log Chi Tiết Từng Service:**
   - Tại menu bên trái của CloudWatch, nhấp vào **Log groups**.
   - Gõ vào ô tìm kiếm: `/ecs/sagelms-dev/`.
   - Bạn sẽ thấy 9 nhóm log tương ứng với 9 service:
     + `/ecs/sagelms-dev/web`
     + `/ecs/sagelms-dev/gateway`
     + `/ecs/sagelms-dev/auth-service`
     + `/ecs/sagelms-dev/course-service`
     + ...
   - Nhấp vào bất kỳ nhóm nào, chọn Log Stream mới nhất để đọc toàn bộ nhật ký ứng dụng (ví dụ log SQL Flyway migration, log HTTP access, v.v.).

---

## Bước 3: Xem Bộ Cân Bằng Tải (Application Load Balancer)
1. Trên thanh tìm kiếm, gõ **`EC2`** -> chọn dịch vụ EC2.
2. Cuộn menu bên trái xuống dưới cùng, tìm mục **Load Balancing**:
   - Nhấp vào **Load Balancers**:
     + Bạn sẽ thấy **`sagelms-dev-alb`** với trạng thái **Active**.
     + Dưới tab **Description**, bạn sẽ thấy mục **DNS name**: `sagelms-dev-alb-1733302261.ap-southeast-1.elb.amazonaws.com`. Đây chính là địa chỉ public của trang web!
     + Chuyển sang tab **Listeners and rules**: Nhấp vào listener **HTTP:80** -> Nhấp vào **View/edit rules**:
       * Bạn sẽ thấy Rule 1: Nếu đường dẫn là `/api/v1/*` -> Forward đến Target Group `sagelms-dev-tg-gateway`.
       * Default Rule: Nếu là các đường dẫn còn lại `/*` -> Forward đến Target Group `sagelms-dev-tg-web`.
   - Nhấp vào **Target Groups** (menu bên trái):
     + Nhấp vào `sagelms-dev-tg-web` -> Vào tab **Targets** -> Bạn sẽ thấy IP của task Web đang ở trạng thái **`healthy`** (cổng 8080).
     + Nhấp vào `sagelms-dev-tg-gateway` -> Vào tab **Targets** -> Bạn sẽ thấy IP của task Gateway đang ở trạng thái **`healthy`** (cổng 8080).

---

## Bước 4: Xem Cơ Sở Dữ Liệu (Amazon RDS PostgreSQL)
1. Trên thanh tìm kiếm, gõ **`RDS`** -> chọn dịch vụ Relational Database Service.
2. Tại menu bên trái, nhấp vào **Databases**:
   - Bạn sẽ thấy database instance: **`sagelms-dev-rds`** với trạng thái **Available**.
3. Nhấp vào tên `sagelms-dev-rds`:
   - Tab **Connectivity & security**:
     + **Endpoint:** `sagelms-dev-rds.cpsam0iime8f.ap-southeast-1.rds.amazonaws.com`
     + **Port:** `5432`
     + **Subnets:** Nằm hoàn toàn trong 2 Private Data Subnets (không có Public IP, bảo vệ an toàn 100% trước tấn công từ Internet).
   - Tab **Configuration**:
     + **Engine version:** `PostgreSQL 16.9`
     + **Instance class:** `db.t4g.micro` (kiến trúc ARM Graviton tiết kiệm chi phí tối đa).
   - Tab **Monitoring**:
     + Xem biểu đồ CPU, dung lượng lưu trữ còn trống, và số lượng kết nối kết nối từ các microservice (DB Connections).

---

## Bước 5: Xem Bộ Nhớ Đệm Cache (Amazon ElastiCache Redis)
1. Trên thanh tìm kiếm, gõ **`ElastiCache`**.
2. Tại menu bên trái, nhấp vào **Redis clusters** (hoặc Redis OSS / Valkey):
   - Bạn sẽ thấy cluster: **`sagelms-dev-redis`** với trạng thái **Available**.
3. Bấm vào cluster để xem:
   - **Primary endpoint:** `sagelms-dev-redis.hmidgw.0001.apse1.cache.amazonaws.com:6379`.
   - Nằm trong cụm Subnet Group riêng trong mạng Private Data, chỉ chấp nhận kết nối từ Security Group của ECS.

---

## Bước 6: Xem Kho Lưu Trữ File & Khóa Mã Hóa (Amazon S3 & AWS KMS)
1. **Kiểm tra S3 Bucket:**
   - Trên thanh tìm kiếm, gõ **`S3`** -> chọn S3.
   - Bạn sẽ thấy 2 bucket:
     1. `sagelms-tofu-state-900069968619-2652189e`: Bucket chứa trạng thái OpenTofu.
     2. `sagelms-dev-materials-73434781`: Bucket chứa tài liệu khóa học do `content-service` quản lý.
   - Nhấp vào `sagelms-dev-materials-73434781` -> Tab **Properties**:
     + Mục **Default encryption**: Hiển thị là `AWS Key Management Service (AWS KMS)` và sử dụng Customer Managed Key riêng của dự án.
     + Mục **Block Public Access**: Toàn bộ 4 tùy chọn chặn truy cập công khai đều được bật `On`.
2. **Kiểm tra Khóa KMS:**
   - Trên thanh tìm kiếm, gõ **`KMS`** -> chọn Key Management Service.
   - Menu bên trái chọn **Customer managed keys**.
   - Bạn sẽ thấy key có alias: `alias/sagelms-dev-key`.
   - Bấm vào key -> Xem tab **Key rotation**: Tùy chọn tự động xoay vòng khóa mỗi 365 ngày đã được bật.

---

## Bước 7: Xem Quản Lý Bí Mật An Toàn (AWS Secrets Manager)
1. Trên thanh tìm kiếm, gõ **`Secrets Manager`**.
2. Danh sách hiển thị 5 nhóm secret được mã hóa:
   - `sagelms/dev/database`: Chứa username và mật khẩu ngẫu nhiên của database do OpenTofu tự sinh.
   - `sagelms/dev/jwt`: Chứa chuỗi khóa bí mật ký JWT token (HS256).
   - `sagelms/dev/gateway`: Chứa khóa shared secret giữa Gateway và microservices.
   - `sagelms/dev/internal-api`: Chứa token xác thực nội bộ.
   - `sagelms/dev/gemini`: Chứa API key của Google Gemini cho AI Tutor.
3. *Cách xem giá trị:* Nhấp vào `sagelms/dev/database` -> cuộn xuống phần **Secret value** -> nhấp nút **Retrieve secret value**. Bạn sẽ thấy mật khẩu mà không cần phải ghi cứng trong mã nguồn code!

---

## Bước 8: Xem Kho Chứa Image Container (Amazon ECR)
1. Trên thanh tìm kiếm, gõ **`ECR`** -> chọn Elastic Container Registry.
2. Tại menu bên trái, nhấp vào **Repositories**.
3. Bạn sẽ thấy danh sách đầy đủ 9 repositories:
   - `sagelms/web`
   - `sagelms/gateway`
   - `sagelms/auth-service`
   - `sagelms/course-service`
   - `sagelms/content-service`
   - `sagelms/progress-service`
   - `sagelms/assessment-service`
   - `sagelms/challenge-service`
   - `sagelms/ai-tutor-service`
4. Bấm vào một repo bất kỳ (ví dụ `sagelms/web`):
   - Bạn sẽ thấy image có Image tag là `latest`.
   - Cột **Vulnerability scan** hiển thị kết quả quét lỗ hổng bảo mật tự động khi push image.

---

# 6. Các Lệnh Kiểm Thử & Giám Sát Từ Terminal

Bạn có thể chạy các lệnh sau ngay trong terminal PowerShell trên máy của mình để kiểm tra hệ thống bất cứ lúc nào:

### 1. Chạy Bộ Kiểm Thử Khói Tự Động (Smoke Test)
```powershell
.\scripts\aws\smoke-test.ps1 -BaseUrl "http://sagelms-dev-alb-1733302261.ap-southeast-1.elb.amazonaws.com"
```
Lệnh này sẽ tự động:
1. Kiểm tra Web Frontend (`/healthz`) -> HTTP 200.
2. Kiểm tra Web SPA UI (`/`) -> HTTP 200.
3. Kiểm tra tính năng chặn của Gateway khi chưa đăng nhập (`/api/v1/courses`) -> HTTP 401 Unauthorized.
4. Gửi yêu cầu đăng nhập bằng JSON hợp lệ -> Lấy JWT Token từ Auth Service.
5. Dùng Bearer Token vừa lấy để gọi API danh mục khóa học -> HTTP 200 Thành công.

### 2. Xem Log Thời Gian Thực Của Bất Kỳ Service Nào Qua AWS CLI
```powershell
# Xem log mới nhất của Gateway
aws logs tail /ecs/sagelms-dev/gateway --follow

# Xem log mới nhất của Auth Service
aws logs tail /ecs/sagelms-dev/auth-service --follow

# Xem log mới nhất của AI Tutor Service
aws logs tail /ecs/sagelms-dev/ai-tutor-service --follow
```

### 3. Kiểm Tra Trạng Thái Của 9 Task Trên Cụm ECS
```powershell
aws ecs describe-services --cluster sagelms-dev-ecs `
  --services web gateway auth-service course-service content-service progress-service assessment-service challenge-service ai-tutor-service `
  --query "services[*].[serviceName,runningCount,desiredCount]" --output table
```
