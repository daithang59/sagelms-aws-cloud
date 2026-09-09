# Sơ Đồ & Cẩm Nang Triển Khai Toàn Diện Hệ Thống SageLMS Trên AWS Cloud
## Giải Thích Tường Tận 100% Khái Niệm, Lệnh Thực Thi, Cơ Chế Hoạt Động & Hướng Dẫn Console

> **Mục đích tài liệu:**
> Tài liệu này được biên soạn nhằm giải thích **cực kỳ chi tiết và có hệ thống** toàn bộ các khái niệm kỹ thuật, kiến trúc phần mềm, nguyên lý đám mây, các dòng lệnh đã chạy, cú pháp, tham số và các quyết định thiết kế trong quá trình đưa hệ sinh thái **SageLMS** lên nền tảng **AWS Cloud (`ap-southeast-1`)**.
> 
> Cho dù bạn là developer, DevOps engineer hay kiến trúc sư hệ thống, tài liệu này sẽ giúp bạn hiểu rõ: **Làm cái gì? Tại sao phải làm như vậy? Cơ chế bên dưới hoạt động ra sao?** Đồng thời cung cấp cẩm nang thực hành **"Click-by-Click"** trên AWS Management Console.

---

# MỤC LỤC
1. [Sơ Đồ Kiến Trúc Hệ Thống (End-to-End Architecture)](#1-sơ-đồ-kiến-trúc-hệ-thống)
2. [Chi Tiết 9 Microservices: Trách Nhiệm Nghiệp Vụ & Cơ Chế Hoạt Động](#2-chi-tiết-9-microservices-trách-nhiệm-nghiệp-vụ--cơ-chế-hoạt-động)
3. [Cẩm Nang & Nhật Ký Lệnh Triển Khai Chuyên Sâu (Deep-Dive Chronicle)](#3-cẩm-nang--nhật-ký-lệnh-triển-khai-chuyên-sâu)
   - [Giai Đoạn 0: Dọn Dẹp Mã Nguồn Cũ & Khởi Tạo Git Mới](#giai-đoạn-0-dọn-dẹp-mã-nguồn-cũ--khởi-tạo-git-mới)
   - [Giai Đoạn 1: S3 Storage Adapter & Tính Độc Lập Hạ Tầng (content-service)](#giai-đoạn-1-s3-storage-adapter--tính-độc-lập-hạ-tầng-content-service)
   - [Giai Đoạn 2: Khởi Tạo Remote State Backend Với S3 & DynamoDB Lock (Bootstrap)](#giai-đoạn-2-khởi-tạo-remote-state-backend-với-s3--dynamodb-lock-bootstrap)
   - [Giai Đoạn 3: Triển Khai 14 Module Hạ Tầng Mạng, Bảo Mật, Lưu Trữ & Điện Toán (Môi Trường dev)](#giai-đoạn-3-triển-khai-14-module-hạ-tầng-mạng-bảo-mật-lưu-trữ--điện-toán-môi-trường-dev)
   - [Giai Đoạn 4: Đóng Gói (Containerization) & Đẩy 9 Docker Images Lên AWS ECR](#giai-đoạn-4-đóng-gói-containerization--đẩy-9-docker-images-lên-aws-ecr)
   - [Giai Đoạn 5: Nạp Dữ Liệu Mẫu (Database Seeding) Vào AWS RDS Trong Private Subnet](#giai-đoạn-5-nạp-dữ-liệu-mẫu-database-seeding-vào-aws-rds-trong-private-subnet)
4. [Các Sự Cố Kỹ Thuật Thực Tế Đã Xử Lý (Troubleshooting & Root Causes)](#4-các-sự-cố-kỹ-thuật-thực-tế-đã-xử-lý)
5. [Cẩm Nang Hướng Dẫn Thao Tác Trên AWS Management Console (Click-by-Click)](#5-cẩm-nang-hướng-dẫn-thao-tác-trên-aws-management-console)
   - [8 Bước Kiểm Tra Toàn Diện Các Dịch Vụ](#bước-1-xem-cụm-máy-chủ-container-amazon-ecs)
   - [Những Điểm Kiến Trúc Đắt Giá Cần Khám Phá Trên Console](#những-điểm-kiến-trúc-đắt-giá-cần-khám-phá-trên-console)
6. [Các Thí Nghiệm Thực Hành Tay Cực Hay Trên Console (Hands-On Lab Experiments)](#6-các-thí-nghiệm-thực-hành-tay-cực-hay-trên-console)
7. [Các Lệnh Kiểm Thử & Giám Sát Từ Terminal](#7-các-lệnh-kiểm-thử--giám-sát-từ-terminal)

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
                IGW["Internet Gateway\n(Cửa ngõ ra vào Internet)"]
            end

            subgraph Private_App_Subnets ["Private App Subnets (AZ-a: 10.20.11.0/24, AZ-b: 10.20.12.0/24)"]
                subgraph ECS_Cluster ["ECS Cluster Fargate (sagelms-dev-ecs)"]
                    TG_Web["Target Group Web\n(Port 8080)"] --> Web["sagelms/web\nVue 3 + Vite + Nginx\n(10.20.11.118:8080)"]
                    TG_GW["Target Group Gateway\n(Port 8080)"] --> GW["sagelms/gateway\nSpring Cloud Gateway\n(10.20.11.24:8080)"]

                    subgraph Service_Connect ["ECS Service Connect Mesh (sagelms.local)"]
                        GW -->|Envoy Proxy:8081| Auth["auth-service:8081\n(Spring Boot)"]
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

# 2. Chi Tiết 9 Microservices: Trách Nhiệm Nghiệp Vụ & Cơ Chế Hoạt Động

Mỗi service trong hệ thống đảm nhiệm một trách nhiệm nghiệp vụ duy nhất (**Single Responsibility Principle**), được đóng gói thành container độc lập và chỉ giao tiếp với nhau qua mạng nội bộ:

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

# 3. Cẩm Nang & Nhật Ký Lệnh Triển Khai Chuyên Sâu

---

### Giai Đoạn 0: Dọn Dẹp Mã Nguồn Cũ & Khởi Tạo Git Mới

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

#### 🔍 Giải thích khái niệm & Ý nghĩa kỹ thuật:
1. **Tại sao phải xóa `infra/k8s/` và `infra/opentofu/` cũ?**
   - Trước đây dự án dùng mã triển khai Kubernetes và OpenTofu cho Google Cloud Platform (GCP). Khi chuyển đổi sang kiến trúc AWS-native (ECS Fargate, RDS, ElastiCache, ALB), việc giữ lại các file hạ tầng GCP sẽ gây xung đột biến, nhầm lẫn tài nguyên và làm loãng codebase.
2. **Tại sao xóa thư mục `report/`?**
   - Thư mục `report/` chứa mã nguồn LaTeX và file PDF luận văn tốt nghiệp nặng hơn 7.4MB. Trong quản lý mã nguồn Git, việc lưu trữ các file nhị phân (binary files) dung lượng lớn sẽ làm phình to thư mục `.git`, làm chậm tốc độ `git clone`, `git fetch` của các pipeline CI/CD sau này.
3. **Khởi tạo Git mới (`git init -b main`):**
   - Giúp dự án có một lịch sử commit tinh gọn, phản ánh chính xác từng bước chuyển đổi sang AWS mà không bị rối bởi hàng trăm commit thử nghiệm cũ.

---

### Giai Đoạn 1: S3 Storage Adapter & Tính Độc Lập Hạ Tầng (`content-service`)

Thêm dependency AWS SDK v2 vào file [services/content-service/pom.xml](file:///c:/sagelms/services/content-service/pom.xml):
```xml
<dependency>
    <groupId>software.amazon.awssdk</groupId>
    <artifactId>s3</artifactId>
    <version>2.29.50</version>
</dependency>
```

Tạo interface trừu tượng và các implementation tương ứng:
- Interface: [`FileStorageService.java`](file:///c:/sagelms/services/content-service/src/main/java/dev/sagelms/content/service/storage/FileStorageService.java)
- Cài đặt chạy Local: [`LocalFileStorageService.java`](file:///c:/sagelms/services/content-service/src/main/java/dev/sagelms/content/service/storage/LocalFileStorageService.java) (Lưu file vào thư mục ổ đĩa cục bộ)
- Cài đặt chạy AWS: [`S3FileStorageService.java`](file:///c:/sagelms/services/content-service/src/main/java/dev/sagelms/content/service/storage/S3FileStorageService.java) (Đẩy file lên Amazon S3 với mã hóa SSE-KMS)
- Cấu hình Spring Bean: [`S3Config.java`](file:///c:/sagelms/services/content-service/src/main/java/dev/sagelms/content/config/S3Config.java)

Chạy kiểm thử tự động xác thực:
```powershell
./mvnw.cmd test -f services/content-service/pom.xml
```
*Kết quả:* 29/29 bài unit test chạy thành công 100%.

#### 🔍 Giải thích khái niệm & Ý nghĩa kỹ thuật chuyên sâu:

1. **Adapter Pattern (Mẫu thiết kế Adapter) là gì và tại sao bắt buộc phải dùng?**
   - **Vấn đề:** Nếu bạn viết code nghiệp vụ (Controller/Service) gọi trực tiếp các lệnh upload của Amazon S3 (ví dụ `s3Client.putObject(...)`), mã nguồn của bạn sẽ bị **"Vendor Lock-in"** (dính chặt vào AWS). Khi một lập trình viên mới tải dự án về máy chạy `docker compose` ở môi trường local không có tài khoản AWS, toàn bộ ứng dụng sẽ bị crash ngay lập tức vì không thể kết nối tới S3.
   - **Giải pháp (Adapter Pattern):** Ta tạo một giao diện chuẩn (Interface) mang tên `FileStorageService` với các hàm cơ bản: `uploadFile()`, `downloadFile()`, `deleteFile()`.
     + **Khi chạy Local:** Spring Boot tự động kích hoạt `LocalFileStorageService` (lưu file vào thư mục `uploads/` trên ổ cứng máy tính).
     + **Khi triển khai lên AWS Cloud:** Nhờ cấu hình `@ConditionalOnProperty(name = "storage.provider", havingValue = "s3")`, Spring Boot chuyển sang nạp `S3FileStorageService`.
     + **Ý nghĩa:** Tầng nghiệp vụ xử lý bài giảng hoàn toàn **không quan tâm** file đang nằm ở đâu. Code sạch, linh hoạt, dễ kiểm thử và độc lập 100% với nhà cung cấp đám mây.

2. **Dependency trong `pom.xml` là gì?**
   - Trong hệ sinh thái Java, `pom.xml` (Project Object Model) là file cấu hình trung tâm của công cụ quản lý dự án **Apache Maven**.
   - Một **Dependency** là một thư viện mã nguồn do bên thứ ba (ở đây là chính AWS) đóng gói sẵn. Khi khai báo thẻ `<dependency>`, Maven sẽ tự động tải thư viện tương ứng từ kho lưu trữ trung tâm (Maven Central Repository) về máy và gắn vào classpath của dự án để code Java có thể gọi được các hàm của thư viện đó mà ta không cần phải tự tải file `.jar` thủ công.

3. **Tại sao dùng AWS SDK v2 (`software.amazon.awssdk`) thay vì AWS SDK v1 (`com.amazonaws`)?**
   - **Kiến trúc Module hóa (Modularity):** Ở SDK v1, khi muốn dùng S3 bạn thường phải kéo theo gần như toàn bộ SDK khổng lồ, làm tăng kích thước file `.jar` và thời gian khởi động container. SDK v2 cho phép chỉ import đúng module `s3` (`software.amazon.awssdk:s3`), giúp container nhẹ hơn rõ rệt.
   - **Non-blocking I/O hiệu năng cao:** SDK v2 được viết lại hoàn toàn trên nền tảng Netty HTTP Client hỗ trợ cơ chế I/O bất đồng bộ (Non-blocking I/O), xử lý hàng nghìn luồng tải file song song mà không làm nghẽn thread pool của server.
   - **Immutable Clients & Fluent API:** Mọi cấu hình client trong SDK v2 đều được xây dựng qua builder pattern bất biến (`S3Client.builder().region(...).build()`), đảm bảo an toàn đa luồng (Thread-safe).
   - **Tránh lỗi thời:** AWS đã chính thức đưa AWS SDK Java v1 vào giai đoạn End-of-Support. Sử dụng SDK v2 là yêu cầu bắt buộc đối với các dự án hiện đại.

4. **Mã hóa Server-Side Encryption (SSE-KMS) là gì và hoạt động thế nào?**
   - **Khái niệm:** Là cơ chế mã hóa dữ liệu tự động tại tầng lưu trữ của Amazon S3 trước khi ghi xuống đĩa cứng vật lý của trung tâm dữ liệu AWS, và tự động giải mã khi người dùng được cấp quyền tải về.
   - **Khác biệt giữa SSE-S3 và SSE-KMS:**
     + `SSE-S3`: AWS tự quản lý khóa mã hóa. Bạn không thể kiểm soát ai đã dùng khóa, không thể xoay vòng khóa theo ý muốn.
     + `SSE-KMS`: Sử dụng khóa **Customer Managed Key (CMK)** do chính bạn tạo trong dịch vụ **AWS KMS**. Bạn có toàn quyền thiết lập chính sách truy cập (chỉ cho phép `content-service` giải mã, cấm mọi service khác), bật tự động xoay khóa mỗi năm một lần và mọi thao tác giải mã file đều được ghi vết (audit log) chi tiết trên AWS CloudTrail.

5. **Lệnh `./mvnw.cmd test` là gì?**
   - `mvnw` viết tắt của **Maven Wrapper**. Đây là một tiện ích thông minh cho phép biên dịch và chạy dự án Java mà **không cần máy tính phải cài đặt sẵn Maven**.
   - Script `mvnw.cmd` sẽ tự động tải đúng phiên bản Maven được chỉ định trong dự án về bộ nhớ đệm tạm thời và thực thi lệnh `test`.
   - Lệnh này kích hoạt bộ kiểm thử tự động (Unit Test) kiểm tra xem `S3FileStorageService` có sinh đúng đường dẫn S3, có đính kèm đúng header mã hóa KMS hay không trước khi ta đóng gói container.

---

### Giai Đoạn 2: Khởi Tạo Remote State Backend Với S3 & DynamoDB Lock (Bootstrap)

```powershell
cd infra/aws/opentofu/bootstrap

# 1. Khởi tạo plugin OpenTofu AWS Provider
tofu init

# 2. Áp dụng tạo S3 Bucket & DynamoDB Lock Table
tofu apply -auto-approve
```
*Tài nguyên được tạo ra:*
- S3 Bucket: `sagelms-tofu-state-900069968619-2652189e` (bật Versioning để lưu lịch sử các phiên bản hạ tầng và bật mã hóa AES256).
- DynamoDB Table: `sagelms-tofu-locks` (khóa trạng thái hạ tầng bằng khóa chính `LockID`).

#### 🔍 Giải thích khái niệm & Ý nghĩa kỹ thuật chuyên sâu:

1. **State File (`terraform.tfstate`) trong Infrastructure as Code (IaC) là gì?**
   - OpenTofu/Terraform hoạt động theo cơ chế **Declarative** (khai báo kết quả mong muốn). Để biết được trên AWS hiện đã có những tài nguyên gì (VPC nào, RDS nào, ID là bao nhiêu) nhằm tránh tạo trùng lặp, OpenTofu phải lưu một bản ghi nhớ trạng thái gọi là **State File**.
   - Nếu không có file này, mỗi lần chạy OpenTofu sẽ tưởng rằng chưa có gì và cố gắng tạo mới, dẫn đến lỗi trùng lặp tài nguyên.

2. **Tại sao KHÔNG ĐƯỢC lưu file State trên máy tính cá nhân hay commit lên GitHub?**
   - **Nguy cơ lộ lọt bí mật:** File State chứa toàn bộ thông tin nhạy cảm ở dạng plain text (ví dụ mật khẩu ban đầu của RDS, metadata của IAM Role). Đưa file này lên GitHub là thảm họa an ninh.
   - **Xung đột làm việc nhóm:** Nếu bạn sửa hạ tầng ở máy A, đồng nghiệp sửa ở máy B, State file trên 2 máy sẽ lệch nhau dẫn đến việc đè hạ tầng của nhau làm sập hệ thống.
   - **Mất mát dữ liệu:** Nếu ổ cứng máy tính cá nhân bị hỏng, toàn bộ quyền kiểm soát hạ tầng trên AWS sẽ bị mất dấu.

3. **Cơ chế Remote State trên S3 & Khóa Trạng Thái (State Locking) bằng DynamoDB:**
   - **Remote State trên S3:** Đưa file State lên S3 bucket có bật tính năng **Versioning**. Mỗi khi hạ tầng thay đổi, S3 lưu lại một phiên bản cũ. Nếu lệnh cấu hình sai gây hỏng hạ tầng, ta có thể rollback về State phiên bản trước đó ngay lập tức.
   - **DynamoDB State Locking:** Hãy tưởng tượng nếu 2 kỹ sư DevOps (hoặc 2 pipeline CI/CD) cùng bấm lệnh `tofu apply` cùng một giây. Cả hai sẽ cùng đọc State cũ và cùng ghi đè lên AWS, gây ra hiện tượng **Race Condition** làm hỏng trạng thái hạ tầng.
     + Khi bật DynamoDB Lock: Ngay khi bạn chạy lệnh, OpenTofu ghi một khóa tạm thời mang tên `LockID` vào bảng DynamoDB.
     + Bất kỳ ai khác chạy lệnh trong lúc này sẽ nhận được thông báo: *"State is currently locked by user X, please wait"*. Khi lệnh của bạn chạy xong, khóa được tự động giải phóng an toàn 100%.

4. **`tofu init` vs `tofu apply` làm việc gì?**
   - `tofu init`: Quét các file cấu hình `.tf`, kiểm tra xem bạn đang dùng cloud provider nào (ở đây là AWS), sau đó tải driver/plugin chính thức của AWS từ registry về thư mục ẩn `.terraform/`.
   - `tofu apply`: Đọc toàn bộ code hạ tầng của bạn, so sánh với State hiện tại trên Cloud, lập ra một bản kế hoạch hành động (Execution Plan) và gọi AWS API để tạo tài nguyên thực tế. Cờ `-auto-approve` bỏ qua bước hỏi xác nhận `yes/no` để phù hợp với việc tự động hóa.

---

### Giai Đoạn 3: Triển Khai 14 Module Hạ Tầng Mạng, Bảo Mật, Lưu Trữ & Điện Toán (Môi Trường `dev`)

Cấu hình backend S3 trong file [infra/aws/opentofu/envs/dev/backend.tf](file:///c:/sagelms/infra/aws/opentofu/envs/dev/backend.tf):
```hcl
terraform {
  backend "s3" {
    bucket         = "sagelms-tofu-state-900069968619-2652189e"
    key            = "envs/dev/terraform.tfstate"
    region         = "ap-southeast-1"
    dynamodb_table = "sagelms-tofu-locks"
    encrypt        = true
  }
}
```

Thực thi triển khai toàn bộ 120 tài nguyên AWS:
```powershell
cd infra/aws/opentofu/envs/dev

# 1. Khởi tạo và kết nối state từ xa về S3 Backend
tofu init

# 2. Triển khai toàn bộ 120 tài nguyên AWS
tofu apply -auto-approve
```

#### 🔍 Phân Tích Chuyên Sâu 14 Module OpenTofu Đã Được Triển Khai:

```mermaid
graph TD
    subgraph "Mạng & Bảo Mật (Network & Security)"
        M1["1. network\n(VPC, 6 Subnets, NAT, IGW)"]
        M2["2. security\n(4 Security Groups)"]
        M3["3. kms\n(Customer Managed Key)"]
        M5["5. secrets\n(5 Secrets Manager Groups)"]
        M6["6. iam\n(OIDC, Task Execution & Task Roles)"]
    end

    subgraph "Lưu Trữ & Dữ Liệu (Storage & Data)"
        M4["4. s3\n(Materials Bucket)"]
        M7["7. rds\n(PostgreSQL 16.9 + pgvector)"]
        M8["8. elasticache\n(Redis 7.1 Cache)"]
        M9["9. ecr\n(9 Container Repositories)"]
    end

    subgraph "Điện Toán & Điều Phối (Compute & Routing)"
        M10["10. ecs-cluster\n(Fargate Cluster)"]
        M11["11. service-connect\n(CloudMap sagelms.local)"]
        M12["12. alb\n(Load Balancer & Target Groups)"]
        M13["13. monitoring\n(CloudWatch Logs & Dashboard)"]
        M14["14. ecs-service\n(9 Microservices Definitions)"]
    end

    M1 --> M2 --> M10
    M3 --> M4
    M3 --> M5
    M5 --> M14
    M6 --> M14
    M7 --> M14
    M8 --> M14
    M9 --> M14
    M11 --> M14
    M12 --> M14
```

1. **Module `network` (Kiến trúc mạng 3 tầng - 3-Tier VPC Architecture):**
   - **VPC (`10.20.0.0/16`):** Vùng mạng đám mây ảo cô lập hoàn toàn với bên ngoài.
   - **Public Subnets (`10.20.1.0/24`, `10.20.2.0/24`):** Nối trực tiếp với Internet Gateway (IGW). Chỉ đặt **ALB** và **NAT Gateway**.
   - **Private App Subnets (`10.20.11.0/24`, `10.20.12.0/24`):** Nơi chạy 9 container ECS Fargate. Không có Public IP. Khi container cần ra ngoài Internet (gọi Gemini API, tải package), traffic đi qua NAT Gateway ở Public Subnet.
   - **Private Data Subnets (`10.20.21.0/24`, `10.20.22.0/24`):** Nơi đặt RDS PostgreSQL và ElastiCache Redis. Hoàn toàn **không có bảng định tuyến ra Internet** (kể cả qua NAT Gateway), đảm bảo database được bảo vệ ở cấp độ an toàn cao nhất.

2. **Module `security` (Tường lửa Security Groups phân tầng):**
   - Hoạt động theo nguyên tắc **Least Privilege** (Đặc quyền tối thiểu) và **Stateful Firewall**:
     + `alb-sg`: Mở cổng `80` (HTTP) và `443` (HTTPS) cho toàn thế giới (`0.0.0.0/0`).
     + `ecs-sg`: Chỉ chấp nhận traffic HTTP từ `alb-sg` gửi sang và chấp nhận traffic nội bộ giữa các service với nhau trên cổng `8080 - 8087`.
     + `rds-sg`: Chỉ mở cổng `5432` cho duy nhất các container thuộc `ecs-sg`. Hacker từ ngoài Internet hoàn toàn không thể chạm tới cổng database.
     + `redis-sg`: Tương tự, chỉ mở cổng `6379` cho `ecs-sg`.

3. **Module `kms` (Quản lý khóa mã hóa):**
   - Khởi tạo Customer Managed Key (CMK) với bí danh `alias/sagelms-dev-key`.
   - Bật tính năng **Key Rotation** (tự động đổi khóa mã hóa mới sau mỗi 365 ngày mà không làm hỏng dữ liệu cũ đã mã hóa).

4. **Module `s3` (Kho tài liệu khóa học):**
   - Tạo bucket `sagelms-dev-materials-73434781` áp dụng mã hóa SSE-KMS.
   - Bật toàn bộ 4 tùy chọn **Block Public Access** để ngăn chặn nguy cơ cấu hình sai làm lộ file ra ngoài Internet.

5. **Module `secrets` (Quản lý chuỗi bí mật tập trung):**
   - Thay vì lưu username/password của Database, chuỗi ký JWT Secret hay API Key của Gemini trong code hoặc file `.env` thô dễ bị lộ, module này tạo 5 nhóm bí mật trên **AWS Secrets Manager**:
     + `/sagelms-dev/database`
     + `/sagelms-dev/jwt`
     + `/sagelms-dev/gateway`
     + `/sagelms-dev/internal`
     + `/sagelms-dev/gemini`
   - Mật khẩu database được sinh tự động bằng hàm sinh chuỗi ngẫu nhiên của OpenTofu với độ phức tạp cao.

6. **Module `iam` (Phân quyền danh tính & Bảo mật không cần mật khẩu):**
   - **GitHub Actions OIDC Provider:** Cho phép pipeline CI/CD của GitHub xác thực trực tiếp với AWS bằng JWT Token ngắn hạn (**OpenID Connect**). Không cần phải lưu trữ cặp `AWS_ACCESS_KEY_ID` / `AWS_SECRET_ACCESS_KEY` vĩnh viễn trên GitHub repo (loại bỏ 100% rủi ro bị hacker đánh cắp key).
   - **ECS Task Execution Role:** Quyền dành cho hệ điều hành nền tảng ECS Agent (cho phép kéo image từ ECR, ghi log vào CloudWatch, đọc secret từ Secrets Manager để inject vào container khi khởi động).
   - **ECS Task Role:** Quyền dành riêng cho ứng dụng Java/Python chạy bên trong container (ví dụ cấp quyền cho `content-service` được đọc/ghi vào S3 bucket thông qua SDK).

7. **Module `rds` (Cơ sở dữ liệu quan hệ PostgreSQL 16.9):**
   - Cung cấp database instance `sagelms-dev-rds` sử dụng engine PostgreSQL phiên bản mới nhất `16.9`.
   - Hỗ trợ cài đặt extension **`pgvector`** phục vụ cho tác vụ AI Tutor tìm kiếm tài liệu tương đồng ngữ nghĩa.
   - Lưu trữ mã hóa trên ổ đĩa SSD gp3 với tính năng tự động co giãn dung lượng (Storage Autoscaling).

8. **Module `elasticache` (Bộ nhớ đệm tốc độ cao Redis 7.1):**
   - Cung cấp cluster `sagelms-dev-redis` phục vụ lưu trữ blacklist JWT tokens khi người dùng đăng xuất và cache dữ liệu phiên làm việc với độ trễ dưới 1 mili-giây.

9. **Module `ecr` (Kho lưu trữ Docker Image riêng tư):**
   - Tạo 9 kho chứa container tương ứng với 9 microservices.
   - Bật tính năng **Scan on Push**: Tự động quét tìm kiếm các lỗ hổng bảo mật (CVE) trong hệ điều hành của image mỗi khi có lệnh push mới.
   - Cấu hình **Lifecycle Policy**: Tự động xóa các image cũ, chỉ giữ lại 30 image mới nhất để tránh lãng phí dung lượng lưu trữ S3 của ECR.

10. **Module `ecs-cluster` (Cụm máy chủ điều phối container Fargate):**
    - Tạo cụm `sagelms-dev-ecs` chạy trên nền tảng **AWS Fargate** (Serverless Container).
    - Bật **Container Insights**: Tự động thu thập các metric chi tiết như mức tiêu thụ CPU, RAM, Network I/O của từng container đẩy sang CloudWatch.

11. **Module `service-connect` (Mạng lưới giao tiếp nội bộ Service Mesh):**
    - Tạo CloudMap namespace `sagelms.local`.
    - **Cơ chế hoạt động:** Mỗi task ECS được AWS tự động gắn một container phụ (**Sidecar Envoy Proxy**). Khi `gateway` muốn gọi `auth-service`, nó chỉ cần gửi request đến địa chỉ `http://auth-service:8081`. Envoy proxy cục bộ sẽ tự động khám phá địa chỉ IP nội bộ của `auth-service` và chuyển tiếp gói tin với độ trễ cực thấp, không cần phải đi vòng ra ngoài Internet hay qua ALB.

12. **Module `alb` (Bộ cân bằng tải ứng dụng Internet-Facing):**
    - Nhận toàn bộ traffic từ người dùng Internet tại cổng 80/443.
    - **Path-based Routing (Định tuyến theo đường dẫn URL):**
      + Nếu request bắt đầu bằng `/api/v1/*` -> Chuyển tiếp tới Target Group của **API Gateway** (`sagelms-dev-tg-gateway`).
      + Toàn bộ các request còn lại `/*` -> Chuyển tiếp tới Target Group của **Web Frontend** (`sagelms-dev-tg-web`).
    - Định kỳ thực hiện **Health Check**: Kiểm tra xem container có phản hồi HTTP 200 hay không, nếu container bị treo sẽ tự động ngừng dẫn traffic vào đó.

13. **Module `monitoring` (Giám sát toàn diện CloudWatch):**
    - Tạo 9 CloudWatch Log Groups tương ứng với 9 service, cấu hình thời gian lưu trữ log 30 ngày.
    - Cấu hình 3 Alarms quan trọng: Cảnh báo khi ALB xuất hiện lỗi 5xx, cảnh báo khi Target Group có service bị unhealthy, cảnh báo khi CPU của ECS vượt quá 80%.
    - Tạo một Dashboard tập trung `sagelms-dev-operations` hiển thị biểu đồ thời gian thực.

14. **Module `ecs-service` (Khai báo Task Definition & Vòng đời Service):**
    - **Task Definition:** Bản vẽ kỹ thuật quy định cấu hình của từng container (bao nhiêu CPU, bao nhiêu MB RAM, biến môi trường nào, lấy secret nào từ Secrets Manager, ghi log vào đâu).
    - **ECS Service:** Bộ điều khiển đảm bảo duy trì số lượng container mong muốn (`desired_count = 1`). Nếu một container bị lỗi tắt đột ngột (OOM hoặc crash), ECS Service sẽ tự động khởi động một container mới thay thế ngay lập tức (**Self-healing**).

---

### Giai Đoạn 4: Đóng Gói (Containerization) & Đẩy 9 Docker Images Lên AWS ECR

```powershell
# 1. Lấy token xác thực từ AWS IAM và đăng nhập Docker CLI vào ECR Registry
aws ecr get-login-password --region ap-southeast-1 | `
  docker login --username AWS --password-stdin 900069968619.dkr.ecr.ap-southeast-1.amazonaws.com

# 2. Chạy script tự động hóa build và push toàn bộ 9 images
.\scripts\aws\build-and-push-all.ps1 -Region "ap-southeast-1" -AccountId "900069968619"
```

#### 🔍 Giải thích khái niệm & Ý nghĩa kỹ thuật chuyên sâu:

1. **Lệnh `aws ecr get-login-password` làm việc gì?**
   - Khác với Docker Hub dùng username/password cố định, AWS ECR yêu cầu bảo mật cao hơn bằng cách sử dụng **Authentication Token tạm thời có hạn trong 12 tiếng**.
   - Lệnh này gọi lên dịch vụ AWS IAM, dùng quyền của tài khoản quản trị viên máy cục bộ để lấy một chuỗi mã xác thực đã được mã hóa base64, sau đó truyền thẳng qua toán tử pipeline (`|`) vào lệnh `docker login` để cấp phép cho Docker Engine trên máy của bạn được quyền đẩy image lên ECR.

2. **Kỹ thuật Docker Multi-Stage Build trong Dockerfile của các service:**
   - Trong các Dockerfile của Spring Boot (như [`services/course-service/Dockerfile`](file:///c:/sagelms/services/course-service/Dockerfile)), ta sử dụng kỹ thuật **Multi-stage Build** chia làm 2 giai đoạn:
     + **Stage 1 (Build):** Dùng image `eclipse-temurin:17-jdk-alpine` có chứa đầy đủ trình biên dịch Java JDK, Maven Wrapper để tải dependency và biên dịch code thành file `app.jar`.
     + **Stage 2 (Runtime):** Chỉ dùng image siêu gọn `eclipse-temurin:17-jre-alpine` (chỉ có môi trường thực thi JRE, không có trình biên dịch) và copy duy nhất file `app.jar` từ Stage 1 sang.
   - **Ý nghĩa:**
     + Giảm kích thước image từ hơn **850MB xuống chỉ còn khoảng 200MB**.
     + Tăng cường bảo mật: Image môi trường production hoàn toàn không chứa mã nguồn gốc, không có công cụ build, giảm thiểu tối đa bề mặt tấn công của hacker.

---

### Giai Đoạn 5: Nạp Dữ Liệu Mẫu (Database Seeding) Vào AWS RDS Trong Private Subnet

Chi tiết toàn bộ quy trình này được ghi lại tại tài liệu: [docs/aws/DATABASE_SEED_CHRONICLE_AND_GUIDE.md](file:///c:/sagelms/docs/aws/DATABASE_SEED_CHRONICLE_AND_GUIDE.md).

#### 🔍 Tóm tắt cơ chế cốt lõi:
- **Thách thức:** Database RDS nằm trong Private Subnet, không mở ra Internet, không thể chạy `psql` từ máy local.
- **Giải pháp Cloud-Native:**
  1. Đóng gói các file SQL (`seed-core-dev.sql`, `seed-demo-extra-lessons.sql`) vào container `postgres:16-alpine`.
  2. Đẩy image lên ECR tag `sagelms/course-service:db-seeder`.
  3. Dùng lệnh `aws ecs run-task` khởi chạy một **Ephemeral ECS Fargate Task** chạy bên trong cùng VPC Private App Subnet.
  4. Task tự động lấy mật khẩu từ Secrets Manager, kết nối vào RDS nội bộ, nạp thành công 28 khóa học, 126 bài học, 12 tài khoản và 25 lượt ghi danh, sau đó tự hủy.

---

# 4. Các Sự Cố Kỹ Thuật Thực Tế Đã Xử Lý

Trong quá trình triển khai hạ tầng thực tế trên AWS, chúng ta đã phát hiện và xử lý chuẩn xác 4 vấn đề kỹ thuật:

### 1. Phiên Bản PostgreSQL trên AWS RDS Singapore
- **Triệu chứng:** Khi chạy `tofu apply` với `engine_version = "16.4"`, AWS API báo lỗi: `InvalidParameterCombination: Cannot find version 16.4 for postgres`.
- **Nguyên nhân:** AWS định kỳ nâng cấp các phiên bản cơ sở dữ liệu để vá lỗ hổng. Tại thời điểm triển khai ở khu vực Singapore (`ap-southeast-1`), phiên bản tối thiểu được AWS hỗ trợ cho dòng PostgreSQL 16 đã là `16.9`.
- **Cách xử lý:** Cập nhật biến `engine_version` trong file [infra/aws/opentofu/modules/rds/variables.tf](file:///c:/sagelms/infra/aws/opentofu/modules/rds/variables.tf) thành `"16.9"`.

### 2. Cổng Lắng Nghe Của Container Web Frontend (Nginx Non-Root)
- **Triệu chứng:** Container `sagelms/web` bị Target Group đánh dấu là `unhealthy` khi kiểm tra trên cổng 80.
- **Nguyên nhân:** Image gốc của Web là `nginxinc/nginx-unprivileged:alpine`. Trong hệ điều hành Linux, người dùng không có quyền root (non-root user) vì lý do an toàn không được phép mở các cổng mạng nhỏ hơn 1024. Do đó Nginx trong image này mặc định lắng nghe ở cổng **8080** thay vì 80.
- **Cách xử lý:** Cập nhật `container_port = 8080` trong cấu hình ECS Service Web tại [infra/aws/opentofu/envs/dev/main.tf](file:///c:/sagelms/infra/aws/opentofu/envs/dev/main.tf). Xóa service cũ và tạo lại service mới. Target group lập tức chuyển sang trạng thái **`healthy`**.

### 3. Đường Dẫn Health Check Của API Gateway
- **Triệu chứng:** ALB báo lỗi unhealthy cho Target Group Gateway khi gọi đường dẫn `/api/v1/actuator/health`.
- **Nguyên nhân:** Spring Boot Actuator mặc định mở endpoint kiểm tra sức khỏe tại gốc `/actuator/health`. Gateway đứng ở cửa ngõ, các request đi vào `/api/v1/*` đều bị chặn lại để bắt buộc xác thực token JWT, khiến ALB không thể kiểm tra được.
- **Cách xử lý:** Điều chỉnh cấu hình trong file [infra/aws/opentofu/modules/alb/main.tf](file:///c:/sagelms/infra/aws/opentofu/modules/alb/main.tf) trỏ đúng đường dẫn `path = "/actuator/health"`.

### 4. Lỗi Hàm `gen_salt` Của Extension `pgcrypto` Khi Seed Dữ Liệu
- **Triệu chứng:** Khi Seeder task chạy câu lệnh SQL mã hóa mật khẩu `crypt('Admin123!', gen_salt('bf', 10))` thì báo lỗi `function gen_salt(unknown, integer) does not exist`.
- **Nguyên nhân:** Khi service `assessment-service` chạy Flyway migration V1, nó đã kích hoạt extension `pgcrypto` trong schema `assessment`. Khi seeder task kết nối vào database bằng user `sagelms`, biến `search_path` mặc định chỉ tìm kiếm trong `"$user", public`, không tìm thấy các hàm mã hóa nằm trong schema `assessment`.
- **Cách xử lý:** 
  + Di chuyển extension `pgcrypto` về schema dùng chung `public`: `ALTER EXTENSION pgcrypto SET SCHEMA public;`.
  + Thiết lập rõ ràng `SET search_path TO "$user", public, assessment, auth, course, content, challenge;` ở đầu file SQL. Quá trình seed sau đó thành công 100%.

---

# 5. Cẩm Nang Hướng Dẫn Thao Tác Trên AWS Management Console

Dưới đây là hướng dẫn **Click-by-Click** (từng bước nhấp chuột) trên giao diện Web AWS Management Console để bạn tự tay kiểm tra mọi tài nguyên đã triển khai:

> ⚠️ **LƯU Ý ĐẦU TIÊN KHI MỞ CONSOLE:**
> Luôn nhìn lên góc trên bên phải màn hình cạnh tên tài khoản của bạn, đảm bảo vùng hiển thị là **Singapore (`ap-southeast-1`)**. Nếu đang ở vùng khác (như N. Virginia `us-east-1`), bạn sẽ không thấy tài nguyên nào.

---

## Bước 1: Xem Cụm Máy Chủ Container (Amazon ECS)
1. Trên thanh tìm kiếm trên cùng của AWS Console, gõ **`ECS`** -> chọn **Elastic Container Service**.
2. Tại menu bên trái, nhấp vào **Clusters** -> Bạn sẽ thấy cụm **`sagelms-dev-ecs`**.
3. Bấm vào tên cụm `sagelms-dev-ecs`:
   - **Tab Services:** Danh sách 9 service (`web`, `gateway`, `auth-service`, v.v.) hiển thị cột **Desired tasks** và **Running tasks** đều là `1 / 1` màu xanh lá cây.
   - **Tab Tasks:** Xem danh sách 9 task Fargate đang chạy thực tế với IP nội bộ riêng biệt (ví dụ `10.20.11.24`).
   - **Xem chi tiết 1 Service (ví dụ `gateway`):**
     + Nhấp vào service `gateway` -> Vào tab **Tasks** -> Nhấp vào mã Task ID.
     + Phần **Containers**: Có 2 container chạy song song: container Spring Boot chính và container `ecs-service-connect-...` (Envoy Proxy sidecar).
     + Tab **Logs**: Xem toàn bộ log khởi động thời gian thực của Spring Cloud Gateway.

---

## Bước 2: Xem Bảng Giám Sát Tập Trung (CloudWatch Dashboard)
1. Trên thanh tìm kiếm, gõ **`CloudWatch`** -> chọn dịch vụ CloudWatch.
2. Tại menu bên trái, nhấp vào mục **Dashboards**.
3. Nhấp vào dashboard có tên: **`sagelms-dev-operations`**.
4. Bạn sẽ thấy giao diện giám sát tổng quan thời gian thực gồm các biểu đồ:
   - **ALB Request Count:** Số lượng yêu cầu người dùng gửi vào hệ thống.
   - **ALB 5xx & 4xx Errors:** Thống kê lỗi hệ thống hoặc lỗi người dùng.
   - **Target Response Time:** Thời gian phản hồi của Gateway và Web (mili-giây).
   - **ECS CPU & Memory Utilization:** Tỷ lệ phần trăm tiêu thụ CPU và RAM của cụm ECS Fargate.
5. **Xem Log Chi Tiết Từng Service:**
   - Tại menu bên trái của CloudWatch, nhấp vào **Log groups**.
   - Gõ vào ô tìm kiếm: `/ecs/sagelms-dev/`.
   - Nhấp vào bất kỳ nhóm log nào (ví dụ `/ecs/sagelms-dev/course-service`) để đọc toàn bộ nhật ký ứng dụng.

---

## Bước 3: Xem Bộ Cân Bằng Tải (Application Load Balancer)
1. Trên thanh tìm kiếm, gõ **`EC2`** -> chọn dịch vụ EC2.
2. Cuộn menu bên trái xuống dưới cùng, tìm mục **Load Balancing**:
   - Nhấp vào **Load Balancers**:
     + Bạn sẽ thấy **`sagelms-dev-alb`** với trạng thái **Active**.
     + Dưới tab **Description**, mục **DNS name** hiển thị: `sagelms-dev-alb-1733302261.ap-southeast-1.elb.amazonaws.com`. Đây chính là địa chỉ public của hệ thống.
     + Tab **Listeners and rules**: Nhấp vào listener **HTTP:80** -> Nhấp vào **View/edit rules**:
       * Rule 1: Nếu đường dẫn là `/api/v1/*` -> Forward đến Target Group `sagelms-dev-tg-gateway`.
       * Default Rule: Nếu là các đường dẫn còn lại `/*` -> Forward đến Target Group `sagelms-dev-tg-web`.
   - Nhấp vào **Target Groups** (menu bên trái):
     + `sagelms-dev-tg-web`: Trạng thái **`healthy`** (cổng 8080).
     + `sagelms-dev-tg-gateway`: Trạng thái **`healthy`** (cổng 8080).

---

## Bước 4: Xem Cơ Sở Dữ Liệu (Amazon RDS PostgreSQL)
1. Trên thanh tìm kiếm, gõ **`RDS`** -> chọn dịch vụ Relational Database Service.
2. Tại menu bên trái, nhấp vào **Databases**:
   - Bạn sẽ thấy database instance: **`sagelms-dev-rds`** với trạng thái **Available**.
3. Nhấp vào tên `sagelms-dev-rds`:
   - Tab **Connectivity & security**: Endpoint `sagelms-dev-rds.cpsam0iime8f.ap-southeast-1.rds.amazonaws.com`, cổng `5432`, nằm trong Private Data Subnet không có IP công khai.
   - Tab **Configuration**: Engine `PostgreSQL 16.9`, Instance class `db.t4g.micro` (ARM Graviton tiết kiệm điện năng và chi phí).
   - Tab **Monitoring**: Biểu đồ CPU, dung lượng lưu trữ trống và số lượng kết nối từ các microservices.

---

## Bước 5: Xem Bộ Nhớ Đệm Cache (Amazon ElastiCache Redis)
1. Trên thanh tìm kiếm, gõ **`ElastiCache`**.
2. Tại menu bên trái, nhấp vào **Redis clusters** (hoặc Redis OSS / Valkey):
   - Bạn sẽ thấy cluster: **`sagelms-dev-redis`** với trạng thái **Available**.
3. Bấm vào cluster để xem:
   - Primary endpoint: `sagelms-dev-redis.hmidgw.0001.apse1.cache.amazonaws.com:6379`.
   - Nằm trong cụm Subnet Group riêng trong mạng Private Data, chỉ chấp nhận kết nối từ Security Group của ECS.

---

## Bước 6: Xem Kho Lưu Trữ File & Khóa Mã Hóa (Amazon S3 & AWS KMS)
1. **Kiểm tra S3 Bucket:**
   - Trên thanh tìm kiếm, gõ **`S3`** -> chọn S3.
   - Bạn sẽ thấy 2 bucket:
     1. `sagelms-tofu-state-900069968619-2652189e`: Chứa State của OpenTofu.
     2. `sagelms-dev-materials-73434781`: Chứa tài liệu bài giảng của `content-service`.
   - Nhấp vào `sagelms-dev-materials-73434781` -> Tab **Properties**:
     + Mục **Default encryption**: Sử dụng `AWS Key Management Service (AWS KMS)` với Customer Managed Key riêng.
     + Mục **Block Public Access**: Toàn bộ 4 tùy chọn chặn truy cập công khai đều được bật `On`.
2. **Kiểm tra Khóa KMS:**
   - Trên thanh tìm kiếm, gõ **`KMS`** -> chọn Key Management Service.
   - Menu bên trái chọn **Customer managed keys** -> key `alias/sagelms-dev-key`.
   - Tab **Key rotation**: Tùy chọn tự động xoay vòng khóa mỗi năm đã được kích hoạt.

---

## Bước 7: Xem Quản Lý Bí Mật An Toàn (AWS Secrets Manager)
1. Trên thanh tìm kiếm, gõ **`Secrets Manager`**.
2. Danh sách hiển thị 5 nhóm secret được mã hóa:
   - `/sagelms-dev/database`: Username và mật khẩu ngẫu nhiên của database.
   - `/sagelms-dev/jwt`: Khóa bí mật ký JWT token (HS256).
   - `/sagelms-dev/gateway`: Khóa shared secret giữa Gateway và microservices.
   - `/sagelms-dev/internal`: Token xác thực liên lạc nội bộ.
   - `/sagelms-dev/gemini`: API key của Google Gemini cho AI Tutor.
3. *Cách xem giá trị:* Nhấp vào `/sagelms-dev/database` -> cuộn xuống phần **Secret value** -> nhấp nút **Retrieve secret value**. Bạn sẽ thấy mật khẩu mà không cần phải ghi cứng trong mã nguồn code!

---

## Bước 8: Xem Kho Chứa Image Container (Amazon ECR)
1. Trên thanh tìm kiếm, gõ **`ECR`** -> chọn Elastic Container Registry.
2. Tại menu bên trái, nhấp vào **Repositories**.
3. Bạn sẽ thấy danh sách đầy đủ 9 repositories:
   - `sagelms/web`, `sagelms/gateway`, `sagelms/auth-service`, `sagelms/course-service`, `sagelms/content-service`, `sagelms/progress-service`, `sagelms/assessment-service`, `sagelms/challenge-service`, `sagelms/ai-tutor-service`.
4. Bấm vào một repo bất kỳ (ví dụ `sagelms/web`):
   - Image tag là `latest`.
   - Cột **Vulnerability scan** hiển thị kết quả quét lỗ hổng bảo mật tự động khi push image.

---

## Những Điểm Kiến Trúc Đắt Giá Cần Khám Phá Trên Console

Dành cho kỹ sư muốn hiểu sâu sắc bản chất hạ tầng đang vận hành:

### 1. VPC Resource Map — Bản Đồ Trực Quan Hóa Dòng Chảy Gói Tin
- **Bản chất kiến trúc:** Để hiểu rõ cách các subnet cô lập nhau, AWS Console cung cấp tính năng đồ họa cực hay.
- **Thao tác:** Vào **VPC** -> Click **Your VPCs** -> Chọn **`sagelms-dev-vpc`** -> Xem ngay tab đầu tiên **Resource map**:
  + **Public Subnets:** Được nối thẳng với Route Table dẫn ra **Internet Gateway (IGW)** -> Do đó ALB đặt ở đây mới có Public IP tiếp nhận truy cập Internet.
  + **Private App Subnets:** Nối với Route Table dẫn vào **NAT Gateway** -> Giúp các container Fargate không có Public IP nhưng vẫn gọi được ra ngoài tải package hay gọi Gemini API.
  + **Private Data Subnets (RDS & Redis):** Route Table chỉ có duy nhất dòng `local`, **hoàn toàn không có đường ra IGW hay NAT Gateway**! Đây là chuẩn kiến trúc **Air-gapped** bảo vệ cơ sở dữ liệu an toàn cấp ngân hàng.

### 2. Security Group Chaining — Bảo Mật Bằng "ID" Thay Vì "IP"
- **Bản chất kiến trúc:** Trong môi trường container, các task ECS sinh ra và chết đi liên tục khiến IP thay đổi ngẫu nhiên. Làm sao để RDS chỉ chấp nhận kết nối từ ECS mà không mở nhầm cho kẻ lạ?
- **Thao tác:** Vào **VPC** -> **Security Groups** -> Click **`sagelms-dev-rds-sg`** -> Tab **Inbound rules**:
  + Cột **Source** không phải là dải IP tĩnh (như `10.20.x.x`), mà là một ID: **`sg-xxxx (sagelms-dev-ecs-sg)`**!
  + **Cơ chế:** Đây là **Security Group Referencing**. AWS ảo hóa card mạng (ENI) để kiểm tra: Gói tin muốn vào cổng `5432` của RDS bắt buộc phải xuất phát từ card mạng mang Security Group của ECS. Dù IP container đổi liên tục, luật an ninh vẫn giữ vững 100%.

### 3. ECS Fargate & Service Connect — Mạng Lưới Service Mesh Siêu Nhẹ
- **Bản chất kiến trúc:** Để các microservices gọi nhau không cần qua ALB công khai, AWS tự động tiêm một container phụ (**Sidecar Envoy Proxy**) vào từng task.
- **Thao tác:**
  + Vào **ECS** -> Cụm `sagelms-dev-ecs` -> Tab **Tasks** -> Click Task ID của `gateway`.
  + Cuộn xuống phần **Containers**: Bạn sẽ thấy **2 container** sống chung 1 Task: `gateway` (Spring Boot chính) và `ecs-service-connect-...` (Envoy Proxy sidecar).
  + Tab **Configuration**: Mục **Network mode** là **`awsvpc`** -> Mỗi task được cấp riêng một card mạng ảo ENI và Private IP độc lập trong VPC y như một máy chủ EC2 thực thụ!
  + Vào dịch vụ **AWS Cloud Map** -> Namespace **`sagelms.local`**: Bạn sẽ thấy toàn bộ danh bạ dịch vụ nội bộ. Khi Gateway gọi `http://auth-service:8081`, Envoy proxy tự động phân giải IP đích nội bộ với độ trễ < 1 mili-giây.

### 4. Application Load Balancer — Định Tuyến Layer 7 & Thuật Toán Health Check
- **Bản chất kiến trúc:** ALB phân tích cú pháp HTTP Request để chia đôi traffic thông minh:
  + Vào **EC2** -> **Load Balancers** -> `sagelms-dev-alb` -> Tab **Listeners and rules** -> Rule của port 80:
    * Rule 1: `/api/v1/*` -> Forward sang Gateway Target Group.
    * Default Rule: `/*` -> Forward sang Web Target Group.
  + Vào **Target Groups** -> `sagelms-dev-tg-gateway` -> Tab **Health checks**:
    * **Path:** `/actuator/health` | **Healthy threshold:** `2` (2 lần liên tiếp HTTP 200 mới xem là sống) | **Unhealthy threshold:** `3` (3 lần lỗi thì tự cách ly container) | **Interval:** `30s`.

### 5. Zero-Code Secret Injection Vào Task Definition
- **Bản chất kiến trúc:** Ứng dụng không cần viết một dòng code nào để kết nối vào Secrets Manager.
- **Thao tác:** Vào **ECS** -> **Task definitions** -> Click `auth-service` -> Tab **JSON**:
  + Xem phần `"secrets"`: Mỗi secret trỏ tới một ARN trong AWS Secrets Manager.
  + **Cơ chế:** Khi task vừa khởi động, chính ECS Agent nền tảng (thông qua `Task Execution Role`) tự động bay lên Secrets Manager giải mã khóa bằng KMS và truyền thẳng vào bộ nhớ RAM của container dưới dạng biến môi trường.

---

# 6. Các Thí Nghiệm Thực Hành Tay Cực Hay Trên Console

Dưới đây là 3 thí nghiệm thực hành tay bạn có thể tự làm ngay trên Console để tích lũy kinh nghiệm xử lý sự cố thực tế:

### 🧪 Thí Nghiệm 1: Trải Nghiệm Khả Năng Tự Hồi Phục (Self-Healing) Của ECS Fargate
- **Ý tưởng:** Điều gì xảy ra khi một container bị sập đột ngột (do lỗi code tràn bộ nhớ OOM hoặc lỗi hệ thống)?
- **Thao tác:**
  1. Mở 2 tab trình duyệt:
     - Tab 1: Mở trang web [http://sagelms-dev-alb-1733302261.ap-southeast-1.elb.amazonaws.com/](http://sagelms-dev-alb-1733302261.ap-southeast-1.elb.amazonaws.com/)
     - Tab 2: Vào **ECS Console** -> Cụm `sagelms-dev-ecs` -> Tab **Tasks**.
  2. Tại Tab 2, tích chọn task của **`web`** -> Bấm nút **Stop selected** (Xác nhận Stop).
  3. Ngay lập tức quan sát tab **Tasks** và tab **Events**:
     - Task cũ chuyển sang trạng thái `STOPPED`.
     - Trong tích tắc, ECS Controller phát hiện `Running Count (0) < Desired Count (1)`.
     - ECS tự động phát lệnh khởi động task mới: `service web has started 1 tasks`.
     - Fargate cấp phát container mới, gán IP mới, tự đăng ký vào Target Group, vượt qua health check và chuyển sang `RUNNING`.
  4. F5 lại Tab 1: Trang web vẫn truy cập bình thường! Đây là cơ chế tự phục hồi hoàn toàn tự động không cần con người can thiệp.

### 🧪 Thí Nghiệm 2: Tự Tay Co Giãn Tải (Auto-Scaling Thủ Công) Trên Console
- **Ý tưởng:** Vào mùa thi, lượng sinh viên truy cập tăng đột biến, bạn cần tăng gấp đôi năng lực phục vụ của frontend ngay lập tức.
- **Thao tác:**
  1. Vào **ECS** -> Cụm `sagelms-dev-ecs` -> Tab **Services**.
  2. Tích chọn service **`web`** -> Bấm **Update service**.
  3. Tại mục **Desired tasks**, đổi từ `1` thành **`2`** -> Bấm **Update** ở cuối trang.
  4. Vào ngay **Target Groups** (`sagelms-dev-tg-web`) -> Tab **Targets**:
     - Bạn sẽ thấy một IP container mới xuất hiện với trạng thái `initial`.
     - Sau 20 giây, trạng thái chuyển thành **`healthy`**.
     - Kể từ thời điểm này, ALB sẽ tự động chia đều tải 50% cho container 1 và 50% cho container 2!
  5. *(Sau khi thử xong, bạn cập nhật Desired tasks về lại `1` để tiết kiệm chi phí).*

### 🧪 Thí Nghiệm 3: Kiểm Chứng Bảo Mật Zero-Trust Bằng AWS VPC Reachability Analyzer
- **Ý tưởng:** Làm sao chứng minh được với giảng viên hoặc chuyên gia bảo mật là Database RDS của bạn hoàn toàn bất khả xâm phạm từ Internet?
- **Thao tác:**
  1. Gõ tìm kiếm **`VPC`** trên Console -> Menu bên trái chọn **Reachability Analyzer**.
  2. Bấm nút **Create and analyze path**:
     - **Source type:** Chọn `Internet Gateways` -> Chọn Internet Gateway của dự án.
     - **Destination type:** Chọn `Network Interfaces` -> Chọn card mạng của `sagelms-dev-rds`.
     - **Destination port:** Nhập `5432`.
     - **Protocol:** `TCP`.
  3. Bấm **Create and analyze path** -> Chờ 10 giây:
     - AWS trả về kết quả: **Status: `NOT REACHABLE` (Không thể tiếp cận)!**
     - Biểu đồ phân tích của AWS chỉ rõ gói tin đã bị chặn đứng vì Route Table không có đường đi và Security Group từ chối truy cập.

---

# 7. Các Lệnh Kiểm Thử & Giám Sát Từ Terminal

Bạn có thể chạy các lệnh sau ngay trong terminal PowerShell trên máy của mình để kiểm tra hệ thống bất cứ lúc nào:

### 1. Chạy Bộ Kiểm Thử Khói Tự Động (Smoke Test)
```powershell
.\scripts\aws\smoke-test.ps1 -BaseUrl "http://sagelms-dev-alb-1733302261.ap-southeast-1.elb.amazonaws.com"
```
Lệnh này sẽ tự động kiểm tra 5 tiêu chí:
1. Web Frontend (`/healthz`) -> HTTP 200.
2. Web UI Root (`/`) -> HTTP 200.
3. Gateway chặn truy cập khi chưa đăng nhập (`/api/v1/courses`) -> HTTP 401 Protected.
4. Gửi request đăng nhập JSON -> Nhận JWT Access Token từ Auth Service.
5. Dùng Bearer Token gọi API khóa học -> HTTP 200 (Trả về danh mục khóa học đã seed).

### 2. Xem Log Thời Gian Thực Của Bất Kỳ Service Nào Qua AWS CLI
```powershell
# Xem log mới nhất của Gateway
aws logs tail /ecs/sagelms-dev/gateway --follow

# Xem log mới nhất của Course Service
aws logs tail /ecs/sagelms-dev/course-service --follow

# Xem log mới nhất của Auth Service
aws logs tail /ecs/sagelms-dev/auth-service --follow
```

### 3. Kiểm Tra Trạng Thái Sức Khỏe Của 9 Task Trên Cụm ECS
```powershell
aws ecs describe-services --cluster sagelms-dev-ecs `
  --services web gateway auth-service course-service content-service progress-service assessment-service challenge-service ai-tutor-service `
  --query "services[*].[serviceName,runningCount,desiredCount]" --output table
```
