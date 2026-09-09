# Nhật Ký & Cẩm Nang Chi Tiết: Quá Trình Seed Dữ Liệu Vào AWS RDS PostgreSQL
## Hệ Thống SageLMS Cloud Platform (AWS Region: ap-southeast-1)

> **Mục đích tài liệu:**
> Tài liệu này ghi lại **100% chi tiết** toàn bộ quá trình nghiên cứu, thiết kế giải pháp kiến trúc, từng dòng lệnh đã thực thi, cú pháp, tham số, sự cố kỹ thuật gặp phải và cách khắc phục khi thực hiện nạp dữ liệu mẫu (Database Seeding) vào cơ sở dữ liệu **AWS RDS PostgreSQL 16.9** của hệ thống SageLMS.

---

# MỤC LỤC
1. [Bối Cảnh & Thách Thức Kiến Trúc Mạng](#1-bối-cảnh--thách-thức-kiến-trúc-mạng)
2. [Sơ Đồ Luồng Hoạt Động Của Ephemeral Seeder](#2-sơ-đồ-luồng-hoạt-động-của-ephemeral-seeder)
3. [Dữ Liệu Seed Có Sẵn Trong Dự Án](#3-dữ-liệu-seed-có-sẵn-trong-dự-án)
4. [Nhật Ký Chi Tiết Toàn Bộ Lệnh Đã Thực Thi (Chronology of Commands)](#4-nhật-ký-chi-tiết-toàn-bộ-lệnh-đã-thực-thi)
   - [Bước 1: Khám Phá & Kiểm Tra Hiện Trạng Dữ Liệu](#bước-1-khám-phá--kiểm-tra-hiện-trạng-dữ-liệu)
   - [Bước 2: Xây Dựng Container Seeder Gọn Nhẹ](#bước-2-xây-dựng-container-seeder-gọn-nhẹ)
   - [Bước 3: Đẩy Image Lên AWS ECR](#bước-3-đẩy-image-lên-aws-ecr)
   - [Bước 4: Đăng Ký ECS Task Definition & Khởi Chạy](#bước-4-đăng-ký-ecs-task-definition--khởi-chạy)
5. [Sự Cố Kỹ Thuật & Cách Khắc Phục Triệt Để](#5-sự-cố-kỹ-thuật--cách-khắc-phục-triệt-để)
6. [Các Lệnh Kiểm Thử & Xác Minh Trực Tiếp (Live Verification)](#6-các-lệnh-kiểm-thử--xác-minh-trực-tiếp)
7. [Dọn Dẹp Tài Nguyên & Đồng Bộ Git](#7-dọn-dẹp-tài-nguyên--đồng-bộ-git)
8. [Danh Sách Tài Khoản Thử Nghiệm Sau Khi Seed](#8-danh-sách-tài-khoản-thử-nghiệm-sau-khi-seed)

---

# 1. Bối Cảnh & Thách Thức Kiến Trúc Mạng

Trong kiến trúc đám mây chuẩn Enterprise của SageLMS trên AWS:
- Cơ sở dữ liệu **AWS RDS PostgreSQL** (`sagelms-dev-rds.cpsam0iime8f.ap-southeast-1.rds.amazonaws.com:5432`) được triển khai trong **Private Data Subnets** (`10.20.21.0/24`, `10.20.22.0/24`) và cấu hình `publicly_accessible = false`.
- RDS Security Group (`sagelms-dev-rds-sg`) chỉ mở cổng `5432` cho duy nhất Security Group của các ECS Task (`sagelms-dev-ecs-sg`).
- Vì vậy, **không thể dùng `psql` trực tiếp từ máy tính cá nhân** qua Internet để kết nối vào RDS (do không có IP công khai và không có bảng định tuyến từ Internet Gateway vào Private Subnet).

### Lựa chọn giải pháp: Ephemeral ECS Fargate Seeder Task
Thay vì tạo máy chủ Bastion Host tốn kém hoặc mở cổng DB ra ngoài Internet (vi phạm an ninh), giải pháp chuẩn Cloud-Native là:
1. Đóng gói các file SQL và script thực thi vào một Docker Image siêu nhẹ dựa trên `public.ecr.aws/docker/library/postgres:16-alpine`.
2. Đăng ký một ECS Task Definition tạm thời và khởi chạy bằng `aws ecs run-task` dưới chế độ **AWS Fargate** trong cùng **Private App Subnet**.
3. Task này tự động nhận diện thông tin kết nối và mật khẩu từ **AWS Secrets Manager**, kết nối nội bộ vào RDS qua mạng VPC tốc độ cao, thực thi toàn bộ script SQL, in báo cáo kiểm thử ra CloudWatch Logs rồi tự động dừng (`STOPPED`).

---

# 2. Sơ Đồ Luồng Hoạt Động Của Ephemeral Seeder

```mermaid
sequenceDiagram
    autonumber
    actor Admin as Quản Trị Viên / Terminal
    participant Docker as Local Docker Engine
    participant ECR as AWS ECR (course-service:db-seeder)
    participant ECS as AWS ECS Fargate Cluster
    participant SM as AWS Secrets Manager
    participant RDS as AWS RDS PostgreSQL (Private Data Subnet)
    participant CW as AWS CloudWatch Logs
    participant ALB as Internet ALB / Gateway

    Admin->>Docker: 1. Build image từ postgres:16-alpine + đóng gói các file SQL
    Admin->>ECR: 2. docker push image lên ECR
    Admin->>ECS: 3. aws ecs register-task-definition & run-task (Fargate, Private Subnet)
    ECS->>SM: 4. Resolve PGPASSWORD & PGUSER từ secret /sagelms-dev/database
    ECS->>RDS: 5. pg_isready & psql -f seed-core-dev.sql (Tạo 12 users, 28 courses, 25 enrollments)
    ECS->>RDS: 6. psql -f seed-demo-extra-lessons.sql (Nạp 63 bài học demo)
    ECS->>RDS: 7. psql -f verify-*.sql (Chạy bộ kiểm thử toàn vẹn dữ liệu)
    ECS->>CW: 8. Ghi log kết quả chi tiết & Task kết thúc (Exit Code 0)
    Admin->>ALB: 9. Kiểm tra live qua HTTP GET /api/v1/courses (Trả về 28 courses)
```

---

# 3. Dữ Liệu Seed Có Sẵn Trong Dự Án

Toàn bộ các file seed data đã được định nghĩa sẵn trong thư mục [`infra/database/`](file:///c:/sagelms/infra/database):

| Tên File | Kích Thước | Nội Dung Dữ Liệu Nạp |
| :--- | :--- | :--- |
| **[`seed-core-dev.sql`](file:///c:/sagelms/infra/database/seed-core-dev.sql)** | 87 KB | - **12 người dùng** (Admin, 6 Giảng viên chuyên ngành, 4 Học viên, các trạng thái duyệt).<br>- **28 khóa học** phân bổ đủ các ngành (Spring Boot, React, Kubernetes, AI/Data, Cloud Security...).<br>- **25 lượt ghi danh** với các trạng thái `ACTIVE`, `COMPLETED`, `DROPPED`, `PENDING`.<br>- **63 bài học** định dạng `TEXT`, `VIDEO`, `PDF`, `LINK`.<br>- **6 thử thách**, 9 bộ câu hỏi, 20 câu hỏi trắc nghiệm/tự luận, 33 lựa chọn và 8 lượt nộp bài mẫu. |
| **[`seed-demo-extra-lessons.sql`](file:///c:/sagelms/infra/database/seed-demo-extra-lessons.sql)** | 35 KB | Bổ sung thêm **63 bài học nội dung văn bản tiếng Việt chi tiết** vào 22 khóa học, giúp giao diện Web UI hiển thị phong phú bài giảng thực tế. |
| **[`verify-core-dev.sql`](file:///c:/sagelms/infra/database/verify-core-dev.sql)** | 13 KB | Bộ câu lệnh truy vấn kiểm tra số lượng bản ghi và kiểm tra tính toàn vẹn khóa ngoại, email, password hash. |
| **[`verify-demo-extra-lessons.sql`](file:///c:/sagelms/infra/database/verify-demo-extra-lessons.sql)** | 3.9 KB | Kiểm tra số lượng bài học văn bản mở rộng, kiểm tra không bị rỗng text hoặc thiếu quan hệ khóa học. |
| **[`README.md`](file:///c:/sagelms/infra/database/README.md)** | 5.6 KB | Tài liệu hướng dẫn sử dụng và bảng danh sách tài khoản/mật khẩu mặc định. |

---

# 4. Nhật Ký Chi Tiết Toàn Bộ Lệnh Đã Thực Thi

### Bước 1: Khám Phá & Kiểm Tra Hiện Trạng Dữ Liệu

#### 1. Tìm kiếm file seed trong toàn bộ mã nguồn:
```powershell
Get-ChildItem -Path . -Recurse -Filter "*seed*" -File | Select-Object FullName
```
*Mục đích:* Xác định các file dữ liệu mẫu có sẵn trong workspace.

#### 2. Kiểm tra danh mục khóa học trên môi trường AWS trước khi seed:
```powershell
$loginRes = Invoke-RestMethod -Uri "http://sagelms-dev-alb-1733302261.ap-southeast-1.elb.amazonaws.com/api/v1/auth/login" `
  -Method Post -ContentType "application/json" -Body '{"email":"admin@sagelms.dev","password":"Admin123!"}'
$token = $loginRes.accessToken
$courses = Invoke-RestMethod -Uri "http://sagelms-dev-alb-1733302261.ap-southeast-1.elb.amazonaws.com/api/v1/courses" `
  -Headers @{ Authorization = "Bearer $token" }
$courses | ConvertTo-Json
```
*Kết quả:* Trả về `totalElements: 0` (Database AWS RDS hoàn toàn trống rỗng).

#### 3. Kiểm tra nhật ký Flyway Migration trên CloudWatch Logs:
```powershell
aws logs filter-log-events --log-group-name "/ecs/sagelms-dev/course-service" `
  --filter-pattern "Flyway" --region ap-southeast-1 --query "events[*].message"

aws logs filter-log-events --log-group-name "/ecs/sagelms-dev/challenge-service" `
  --filter-pattern "Migrating schema" --region ap-southeast-1 --query "events[*].message"

aws logs filter-log-events --log-group-name "/ecs/sagelms-dev/content-service" `
  --filter-pattern "Migrating schema" --region ap-southeast-1 --query "events[*].message"
```
*Mục đích:* Xác nhận toàn bộ các bảng thuộc schema `auth`, `course`, `content`, `challenge` đã được Flyway khởi tạo hoàn tất từ V1 đến V4, đủ điều kiện để nạp seed data.

#### 4. Lấy thông tin mạng và định danh Secret:
```powershell
# Lấy ID của ECS Security Group
aws ec2 describe-security-groups --filters "Name=group-name,Values=sagelms-dev-ecs-sg" `
  --query "SecurityGroups[0].GroupId" --output text
# Kết quả: sg-062bcd2818bac894f

# Lấy ID của các Private App Subnets
aws ec2 describe-subnets --filters "Name=tag:Tier,Values=private-app" `
  --query "Subnets[*].SubnetId" --output text
# Kết quả: subnet-0c944f2686e03336e, subnet-0e5c247fec9a918f4

# Lấy ARN chính xác của Secret cơ sở dữ liệu
aws secretsmanager describe-secret --secret-id "/sagelms-dev/database" `
  --region ap-southeast-1 --query "ARN" --output text
# Kết quả: arn:aws:secretsmanager:ap-southeast-1:900069968619:secret:/sagelms-dev/database-7hfuY4
```

---

### Bước 2: Xây Dựng Container Seeder Gọn Nhẹ

#### 1. Tạo thư mục làm việc và sao chép các file SQL:
```powershell
New-Item -ItemType Directory -Force -Path "infra/aws/seeder"
Copy-Item "infra/database/*.sql" "infra/aws/seeder/"
```

#### 2. Soạn thảo script thực thi `infra/aws/seeder/run-seed.sh`:
```sh
#!/bin/sh
set -e

echo "=== SageLMS Database Seeder ==="
echo "Target DB Host: ${PGHOST}:${PGPORT:-5432}"
echo "Database: ${PGDATABASE}"
echo "User: ${PGUSER}"

echo "Waiting for PostgreSQL to be ready..."
until pg_isready -h "$PGHOST" -p "${PGPORT:-5432}" -U "$PGUSER"; do
  echo "PostgreSQL is unavailable - sleeping 2s"
  sleep 2
done

echo "PostgreSQL is ready! Starting seed process..."

echo "--> Running seed-core-dev.sql..."
psql -v ON_ERROR_STOP=1 -f /seeds/seed-core-dev.sql

echo "--> Running seed-demo-extra-lessons.sql..."
psql -v ON_ERROR_STOP=1 -f /seeds/seed-demo-extra-lessons.sql

echo "--> Running verify-core-dev.sql..."
psql -f /seeds/verify-core-dev.sql

echo "--> Running verify-demo-extra-lessons.sql..."
psql -f /seeds/verify-demo-extra-lessons.sql

echo "=== SageLMS Database Seeding Complete! ==="
```
*Lưu ý kỹ thuật:* Script sử dụng `pg_isready` để đảm bảo kết nối mạng đến RDS ổn định trước khi chạy `psql`. Cờ `-v ON_ERROR_STOP=1` đảm bảo nếu có bất kỳ câu lệnh SQL nào lỗi thì tiến trình sẽ dừng ngay lập tức thay vì chạy tiếp gây sai lệch dữ liệu.

#### 3. Soạn thảo `infra/aws/seeder/Dockerfile`:
```dockerfile
FROM public.ecr.aws/docker/library/postgres:16-alpine

WORKDIR /seeds

COPY seed-core-dev.sql /seeds/seed-core-dev.sql
COPY seed-demo-extra-lessons.sql /seeds/seed-demo-extra-lessons.sql
COPY verify-core-dev.sql /seeds/verify-core-dev.sql
COPY verify-demo-extra-lessons.sql /seeds/verify-demo-extra-lessons.sql
COPY run-seed.sh /run-seed.sh

# Loại bỏ ký tự xuống dòng CRLF của Windows sang LF của Linux
RUN sed -i 's/\r$//' /run-seed.sh \
 && chmod +x /run-seed.sh

ENTRYPOINT ["/run-seed.sh"]
```

---

### Bước 3: Đẩy Image Lên AWS ECR

#### 1. Đăng nhập Docker CLI vào AWS ECR:
```powershell
aws ecr get-login-password --region ap-southeast-1 | `
  docker login --username AWS --password-stdin 900069968619.dkr.ecr.ap-southeast-1.amazonaws.com
```

#### 2. Build Docker Image:
```powershell
docker build -t 900069968619.dkr.ecr.ap-southeast-1.amazonaws.com/sagelms/course-service:db-seeder infra/aws/seeder
```

#### 3. Push Image lên ECR:
```powershell
docker push 900069968619.dkr.ecr.ap-southeast-1.amazonaws.com/sagelms/course-service:db-seeder
```
*Chiến lược:* Tận dụng ECR repository `sagelms/course-service` có sẵn với tag `:db-seeder` để không cần phải tạo thêm repository ECR mới, đồng thời tận dụng quyền truy cập IAM đã được phân quyền sẵn.

---

### Bước 4: Đăng Ký ECS Task Definition & Khởi Chạy

#### 1. Soạn thảo file cấu hình Task Definition `infra/aws/seeder/task-definition.json`:
```json
{
  "family": "sagelms-dev-db-seeder",
  "networkMode": "awsvpc",
  "requiresCompatibilities": [
    "FARGATE"
  ],
  "cpu": "256",
  "memory": "512",
  "executionRoleArn": "arn:aws:iam::900069968619:role/sagelms-dev-ecs-task-execution-role",
  "containerDefinitions": [
    {
      "name": "seeder",
      "image": "900069968619.dkr.ecr.ap-southeast-1.amazonaws.com/sagelms/course-service:db-seeder",
      "essential": true,
      "environment": [
        {
          "name": "PGHOST",
          "value": "sagelms-dev-rds.cpsam0iime8f.ap-southeast-1.rds.amazonaws.com"
        },
        {
          "name": "PGPORT",
          "value": "5432"
        },
        {
          "name": "PGDATABASE",
          "value": "sagelms"
        }
      ],
      "secrets": [
        {
          "name": "PGUSER",
          "valueFrom": "arn:aws:secretsmanager:ap-southeast-1:900069968619:secret:/sagelms-dev/database-7hfuY4:username::"
        },
        {
          "name": "PGPASSWORD",
          "valueFrom": "arn:aws:secretsmanager:ap-southeast-1:900069968619:secret:/sagelms-dev/database-7hfuY4:password::"
        }
      ],
      "logConfiguration": {
        "logDriver": "awslogs",
        "options": {
          "awslogs-group": "/ecs/sagelms-dev/course-service",
          "awslogs-region": "ap-southeast-1",
          "awslogs-stream-prefix": "seeder"
        }
      }
    }
  ]
}
```

#### 2. Đăng ký Task Definition vào ECS:
```powershell
aws ecs register-task-definition --cli-input-json file://infra/aws/seeder/task-definition.json --region ap-southeast-1
```
*Kết quả:* Tạo thành công revision `sagelms-dev-db-seeder:1`.

#### 3. Khởi chạy Fargate Task một lần (Run-Task):
```powershell
aws ecs run-task `
  --cluster sagelms-dev-ecs `
  --task-definition sagelms-dev-db-seeder:1 `
  --launch-type FARGATE `
  --network-configuration "awsvpcConfiguration={subnets=[subnet-0c944f2686e03336e,subnet-0e5c247fec9a918f4],securityGroups=[sg-062bcd2818bac894f],assignPublicIp=DISABLED}" `
  --region ap-southeast-1
```
*Tham số quan trọng:*
- `--cluster sagelms-dev-ecs`: Chỉ định cluster ECS Fargate của SageLMS.
- `subnets`: Hai Private App Subnets có đường truyền qua NAT Gateway.
- `securityGroups=[sg-062bcd2818bac894f]`: Security group của ECS microservices, cho phép kết nối đến cổng 5432 của RDS PostgreSQL.
- `assignPublicIp=DISABLED`: Task chạy hoàn toàn trong mạng nội bộ, không có IP công khai.

---

# 5. Sự Cố Kỹ Thuật & Cách Khắc Phục Triệt Để

### Lỗi Gặp Phải Ở Lần Chạy Đầu Tiên:
Task kết thúc với `containerExitCode: 3`. Khi đọc log CloudWatch:
```text
psql:/seeds/seed-core-dev.sql:278: ERROR:  function gen_salt(unknown, integer) does not exist
LINE 24:         crypt('Admin123!', gen_salt('bf', 10)),
                                    ^
HINT:  No function matches the given name and argument types. You might need to add explicit type casts.
```

### Phân Tích Nguyên Nhân Gốc Rễ (Root Cause):
1. Extension `pgcrypto` cung cấp hàm mã hóa mật khẩu `crypt()` và `gen_salt()`.
2. Khi `assessment-service` thực hiện Flyway migration V1, service này kết nối với schema mặc định là `assessment` và chạy câu lệnh `CREATE EXTENSION IF NOT EXISTS pgcrypto;`.
3. Do không chỉ định schema cụ thể, PostgreSQL đã cài đặt toàn bộ hàm của `pgcrypto` vào schema `assessment`.
4. Khi Seeder task kết nối vào database dưới user `sagelms`, biến `search_path` mặc định chỉ là `"$user", public`. Do không có `assessment` trong đường dẫn tìm kiếm hàm, PostgreSQL không thể tìm thấy hàm `gen_salt()` và báo lỗi.

### Giải Pháp Khắc Phục:
1. Đưa extension `pgcrypto` sang schema chung `public`:
   ```sql
   DO $$
   BEGIN
       ALTER EXTENSION pgcrypto SET SCHEMA public;
   EXCEPTION WHEN OTHERS THEN
       NULL;
   END $$;
   CREATE EXTENSION IF NOT EXISTS pgcrypto SCHEMA public;
   ```
2. Thiết lập rõ ràng `search_path` ở đầu cả 2 file `seed-core-dev.sql` và `verify-core-dev.sql`:
   ```sql
   SET search_path TO "$user", public, assessment, auth, course, content, challenge;
   ```
3. Cập nhật sửa đổi này vào cả file nguồn [`infra/database/seed-core-dev.sql`](file:///c:/sagelms/infra/database/seed-core-dev.sql) và [`infra/database/verify-core-dev.sql`](file:///c:/sagelms/infra/database/verify-core-dev.sql) để các lần seed sau (kể cả môi trường local Docker) không bao giờ bị lỗi này.

### Kết Quả Chạy Lại Lần 2 (Task ID: `292a2b417f2d4d25a41ef95f21abd7c4`):
```powershell
aws ecs describe-tasks --cluster sagelms-dev-ecs `
  --tasks 292a2b417f2d4d25a41ef95f21abd7c4 `
  --region ap-southeast-1 `
  --query "tasks[0].{lastStatus:lastStatus,containerExitCode:containers[0].exitCode}"
```
*Kết quả:*
```json
{
    "lastStatus": "STOPPED",
    "containerExitCode": 0
}
```
Log CloudWatch của script xác minh (`verify-core-dev.sql`):
```text
courses_missing_instructor: 0
enrollments_missing_relationship: 0
lessons_missing_relationship: 0
challenges_missing_instructor: 0
challenge_sets_missing_relationship: 0
challenge_questions_missing_relationship: 0
challenge_choices_missing_question: 0
challenge_attempts_missing_relationship: 0
challenge_answers_missing_relationship: 0
seed_enrollments: 25 rows
seed_courses: 28 rows
seed_lessons: 126 rows
```
Toàn bộ dữ liệu quan hệ được bảo đảm toàn vẹn 100%.

---

# 6. Các Lệnh Kiểm Thử & Xác Minh Trực Tiếp

### 1. Kiểm tra số lượng khóa học theo từng vai trò qua API Gateway ALB:

```powershell
# --- Kiểm tra với vai trò Admin ---
$adminLogin = Invoke-RestMethod -Uri "http://sagelms-dev-alb-1733302261.ap-southeast-1.elb.amazonaws.com/api/v1/auth/login" `
  -Method Post -ContentType "application/json" -Body '{"email":"admin@sagelms.dev","password":"Admin123!"}'
$adminToken = $adminLogin.accessToken
$adminCourses = Invoke-RestMethod -Uri "http://sagelms-dev-alb-1733302261.ap-southeast-1.elb.amazonaws.com/api/v1/courses?size=100" `
  -Headers @{ Authorization = "Bearer $adminToken" }
Write-Output "Admin Total Courses: $($adminCourses.totalElements)"
# Kết quả: 28 khóa học (Bao gồm PUBLISHED, DRAFT, ARCHIVED)

# --- Kiểm tra với vai trò Học viên ---
$studentLogin = Invoke-RestMethod -Uri "http://sagelms-dev-alb-1733302261.ap-southeast-1.elb.amazonaws.com/api/v1/auth/login" `
  -Method Post -ContentType "application/json" -Body '{"email":"student@sagelms.dev","password":"Student123!"}'
$studentToken = $studentLogin.accessToken
$studentCourses = Invoke-RestMethod -Uri "http://sagelms-dev-alb-1733302261.ap-southeast-1.elb.amazonaws.com/api/v1/courses?size=100" `
  -Headers @{ Authorization = "Bearer $studentToken" }
Write-Output "Student Total Courses: $($studentCourses.totalElements)"
# Kết quả: 21 khóa học (Chỉ hiển thị các khóa PUBLISHED sẵn sàng học)

# --- Kiểm tra với vai trò Giảng viên ---
$instLogin = Invoke-RestMethod -Uri "http://sagelms-dev-alb-1733302261.ap-southeast-1.elb.amazonaws.com/api/v1/auth/login" `
  -Method Post -ContentType "application/json" -Body '{"email":"instructor@sagelms.dev","password":"Instructor123!"}'
$instToken = $instLogin.accessToken
$instCourses = Invoke-RestMethod -Uri "http://sagelms-dev-alb-1733302261.ap-southeast-1.elb.amazonaws.com/api/v1/courses?size=100" `
  -Headers @{ Authorization = "Bearer $instToken" }
Write-Output "Instructor Total Courses: $($instCourses.totalElements)"
# Kết quả: 12 khóa học do giảng viên này làm chủ sở hữu
```

### 2. Kiểm tra chi tiết bài học của khóa học (Content Service):

```powershell
$headers = @{ Authorization = "Bearer $adminToken" }
$lessons = Invoke-RestMethod -Uri "http://sagelms-dev-alb-1733302261.ap-southeast-1.elb.amazonaws.com/api/v1/courses/30000000-0000-0000-0000-000000000001/lessons" `
  -Headers $headers
$lessons | ForEach-Object { "$($_.sortOrder). $($_.title) [$($_.type)]" }
```
*Kết quả xuất ra:*
```text
1. Course overview and local setup [TEXT]
2. Designing REST endpoints [VIDEO]
3. Repository and service layer checklist [PDF]
4. Handling validation and error responses [TEXT]
101. Module demo: request lifecycle trong Spring Boot [TEXT]
102. Module demo: transaction và rollback [TEXT]
103. Module demo: exception handling cho microservice [TEXT]
```

### 3. Chạy toàn diện bộ Smoke Test tự động của SageLMS:

```powershell
.\scripts\aws\smoke-test.ps1 -BaseUrl "http://sagelms-dev-alb-1733302261.ap-southeast-1.elb.amazonaws.com"
```
*Kết quả xuất sắc:*
```text
=============================================
Running SageLMS Smoke Test against: http://sagelms-dev-alb-1733302261.ap-southeast-1.elb.amazonaws.com
=============================================
[1/5] Checking Web Frontend ... PASS (HTTP 200)
[2/5] Checking Web UI Root ... PASS (HTTP 200)
[3/5] Checking Gateway Auth Guard ... PASS (HTTP 401 - Protected correctly by Gateway)
[4/5] Testing Auth Login ... PASS (JWT AccessToken acquired)
[5/5] Checking Authenticated Microservice API (Course Service)... PASS (HTTP 200 - Course catalog loaded, items: 20)
=============================================
Smoke test completed successfully!
=============================================
```

---

# 7. Dọn Dẹp Tài Nguyên & Đồng Bộ Git

Sau khi quá trình seed dữ liệu hoàn tất, việc dọn dẹp các tài nguyên tạm thời được thực hiện ngay lập tức để giữ AWS Account và mã nguồn sạch sẽ:

#### 1. Hủy đăng ký Task Definition tạm trên ECS:
```powershell
aws ecs deregister-task-definition --task-definition sagelms-dev-db-seeder:1 --region ap-southeast-1
```
*Mục đích:* Chuyển trạng thái task definition sang `INACTIVE`, không để tồn tại các definition thừa trên cluster.

#### 2. Xóa thư mục build tạm thời trên máy local:
```powershell
Remove-Item -Recurse -Force "infra/aws/seeder"
```

#### 3. Commit và Push bản vá `pgcrypto` & `search_path` lên GitHub repository:
```powershell
git add infra/database/seed-core-dev.sql infra/database/verify-core-dev.sql
git commit -m "fix(db): ensure pgcrypto extension in public schema and set search_path in seed scripts"
git push origin main
```
*Commit ID:* `5fe88fe` đã được đẩy lên nhánh `main` của `daithang59/sagelms-aws-cloud`.

---

# 8. Danh Sách Tài Khoản Thử Nghiệm Sau Khi Seed

Bạn có thể truy cập Web Frontend tại:
👉 **[http://sagelms-dev-alb-1733302261.ap-southeast-1.elb.amazonaws.com](http://sagelms-dev-alb-1733302261.ap-southeast-1.elb.amazonaws.com)**

Đăng nhập bằng các tài khoản kiểm thử dưới đây:

| Vai trò | Email | Mật khẩu mặc định | Trách nhiệm / Dữ liệu demo sẵn có |
| :--- | :--- | :--- | :--- |
| **Quản trị viên (Admin)** | `admin@sagelms.dev` | `Admin123!` | Quản lý toàn bộ 28 khóa học, phê duyệt đơn đăng ký giảng viên, phân quyền người dùng. |
| **Giảng viên chính** | `instructor@sagelms.dev` | `Instructor123!` | Phụ trách 12 khóa học: Spring Boot, Microservices Security, Docker Compose, Business Analytics... |
| **Giảng viên Frontend** | `frontend.instructor@sagelms.dev` | `Instructor123!` | Phụ trách các khóa React LMS Frontend, Tailwind UI Systems, React Admin Dashboards. |
| **Giảng viên Data & AI** | `data.instructor@sagelms.dev` | `Instructor123!` | Phụ trách khóa Python Data Analytics, SQL Reporting, Machine Learning Basics. |
| **Giảng viên DevOps** | `devops.instructor@sagelms.dev` | `Instructor123!` | Phụ trách khóa Kubernetes Basics, CI/CD Quality Gates, Observability, Cloud Security. |
| **Giảng viên Product** | `product.instructor@sagelms.dev` | `Instructor123!` | Phụ trách khóa Product Discovery, SaaS Marketing, Learning Experience Strategy. |
| **Học viên 1 (Active)** | `student@sagelms.dev` | `Student123!` | Đã ghi danh vào các khóa Spring Boot, React, Python Data; đã hoàn thành khóa Business Analytics. |
| **Học viên 2 (Active)** | `student2@sagelms.dev` | `Student123!` | Đã ghi danh vào Docker Compose, Kubernetes, Mobile App Thinking; có trạng thái chờ duyệt (`PENDING`). |
| **Học viên 3 & 4** | `student3@sagelms.dev`<br>`student4@sagelms.dev` | `Student123!` | Các mẫu học viên bổ sung để kiểm tra biểu đồ tiến độ và xếp hạng lớp học. |
