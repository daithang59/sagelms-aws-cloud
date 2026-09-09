# Cẩm Nang Tối Ưu Chi Phí & Bật/Tắt Tài Nguyên AWS (SageLMS Cost Control Guide)

> **Mục tiêu:** Giúp bạn nắm rõ cấu trúc chi phí hàng tháng của hạ tầng SageLMS trên AWS, biết chính xác tài nguyên nào có thể dừng (Stop) được, tài nguyên nào bắt buộc chạy liên tục và cung cấp công cụ tự động hóa bật/tắt để tiết kiệm tối đa ngân sách đám mây.

---

# MỤC LỤC
1. [Bảng Phân Tích Chi Phí Hạ Tầng SageLMS Hàng Tháng](#1-bảng-phân-tích-chi-phí-hạ-tầng-sagelms-hàng-tháng)
2. [Tài Nguyên Nào Dừng Được & Tài Nguyên Nào Không?](#2-tài-nguyên-nào-dừng-được--tài-nguyên-nào-không)
3. [Chiến Lược 1: "Chế Độ Ngủ" Qua Đêm & Cuối Tuần (Sleep Mode - Khuyên Dùng)](#3-chiến-lược-1-chế-độ-ngủ-qua-đêm--cuối-tuần-sleep-mode)
   - [Cách 1: Dùng Script Tự Động Hóa 1-Click (scripts/aws/manage-cost.ps1)](#cách-1-dùng-script-tự-động-hóa-1-click)
   - [Cách 2: Thực Hiện Bằng Lệnh AWS CLI Thủ Công](#cách-2-thực-hiện-bằng-lệnh-aws-cli-thủ-công)
   - [Cách 3: Thao Tác Trên AWS Management Console (Click-by-Click)](#cách-3-thao-tác-trên-aws-management-console)
4. [Chiến Lược 2: "Đóng Băng Hoàn Toàn" Khi Nghỉ Dài Hạn (Deep Freeze - Tofu Destroy)](#4-chiến-lược-2-đóng-băng-hoàn-toàn-khi-nghỉ-dài-hạn-deep-freeze)
5. [Tóm Tắt Bảng So Sánh Giữa 2 Chiến Lược](#5-tóm-tắt-bảng-so-sánh-giữa-2-chiến-lược)

---

# 1. Bảng Phân Tích Chi Phí Hạ Tầng SageLMS Hàng Tháng

Dưới đây là ước tính chi phí thực tế tại Region Singapore (`ap-southeast-1`) khi hệ thống chạy 24/7 trong 1 tháng (720 giờ):

| Nhóm Tài Nguyên | Thành phần kỹ thuật | Đơn giá / Cơ chế tính phí | Chi phí 24/7 (1 tháng) | Có thể STOP được không? |
| :--- | :--- | :--- | :---: | :---: |
| **ECS Fargate** | 9 Microservices Tasks (mỗi task 0.25 vCPU, 0.5 GB RAM) | $0.04048/vCPU-giờ + $0.004445/GB-giờ | **~$80.00** | **CÓ** (Scale desired_count = 0) |
| **RDS PostgreSQL** | `db.t4g.micro` (Compute) + 20 GB gp3 SSD | Compute: ~$0.021/giờ + Storage: $0.115/GB/tháng | **~$17.30** | **CÓ** (Stop DB Instance) |
| **NAT Gateway** | 1 NAT Gateway trong Public Subnet | $0.059/giờ duy trì + Data transfer | **~$43.00** | **KHÔNG** (Chỉ có thể Delete/Destroy) |
| **ALB** | Internet-facing Application Load Balancer | $0.025/giờ + LCU metric | **~$18.00** | **KHÔNG** (Chỉ có thể Delete/Destroy) |
| **ElastiCache** | Redis 7.1 (`cache.t4g.micro`) | $0.016/giờ | **~$11.50** | **KHÔNG** (AWS không hỗ trợ Stop Redis) |
| **Dịch Vụ Khác** | KMS CMK, Secrets Manager (5 secrets), ECR, S3, CloudWatch Logs | $1/KMS key + $0.40/secret + $0.025/GB S3 | **~$5.00** | Rất nhỏ, giữ nguyên |
| **TỔNG CỘNG** | | | **~$174.80 / tháng** | |

---

# 2. Tài Nguyên Nào Dừng Được & Tài Nguyên Nào Không?

### ✅ Những tài nguyên DỪNG ĐƯỢC (Tiết kiệm được ~60-70% ngân sách):
1. **ECS Fargate Containers:** Khi bạn chuyển `desired_count` từ `1` về `0`, Fargate lập tức tắt container và **ngừng tính tiền vCPU & RAM ngay lập tức** (Compute cost = $0).
2. **Amazon RDS PostgreSQL:** AWS cung cấp tính năng **Stop DB Instance**. Khi ở trạng thái `Stopped`, bạn **không bị tính tiền Compute** (tiết kiệm $15/tháng), chỉ phải trả chi phí lưu trữ ổ đĩa 20GB SSD gp3 (~$2.30/tháng) để bảo toàn dữ liệu.

### ❌ Những tài nguyên KHÔNG THỂ "Tạm Dừng" (Chỉ có thể XÓA):
1. **NAT Gateway:** AWS tính phí duy trì cổng mạng $0.059/giờ liên tục chừng nào tài nguyên còn tồn tại, bất kể bạn có truyền dữ liệu hay không.
2. **Application Load Balancer (ALB):** Tương tự NAT Gateway, AWS tính phí duy trì $0.025/giờ.
3. **ElastiCache Redis:** Khác với RDS, AWS ElastiCache **không có nút Stop**. Muốn không mất tiền Redis thì bắt buộc phải xóa cụm cache.

---

# 3. Chiến Lược 1: "Chế Độ Ngủ" Qua Đêm & Cuối Tuần (Sleep Mode)

> 🌟 **KHUYÊN DÙNG HÀNG NGÀY:**
> Sau khi hết giờ làm việc hoặc vào cuối tuần, bạn chuyển hệ thống sang "Chế độ ngủ". 
> - **Tiết kiệm:** Giảm ngay **~$95.00/tháng** tiền Compute Fargate và RDS.
> - **An toàn tuyệt đối:** Dữ liệu database, tài liệu S3, cấu hình DNS, URL ALB, chứng chỉ SSL và Secret vẫn giữ nguyên vẹn 100%.
> - **Thời gian bật lại:** Chỉ mất **1 - 2 phút**.

---

### Cách 1: Dùng Script Tự Động Hóa 1-Click (`scripts/aws/manage-cost.ps1`)

Dự án đã tích hợp sẵn script điều khiển thông minh tại [`scripts/aws/manage-cost.ps1`](file:///c:/sagelms/scripts/aws/manage-cost.ps1):

#### 1. Kiểm tra trạng thái hiện tại:
```powershell
.\scripts\aws\manage-cost.ps1 -Action status
```
*Script sẽ in ra bảng trạng thái của RDS và số lượng running tasks của cả 9 microservices.*

#### 2. Tắt hệ thống khi nghỉ (Sleep Mode):
```powershell
.\scripts\aws\manage-cost.ps1 -Action stop
```
*Script sẽ tự động:*
- Lần lượt scale 9 ECS services (`web`, `gateway`, `auth`, `course`, ...) về `desired_count = 0`.
- Gửi lệnh `stop-db-instance` tạm dừng RDS PostgreSQL `sagelms-dev-rds`.

#### 3. Bật lại hệ thống khi tiếp tục làm việc:
```powershell
.\scripts\aws\manage-cost.ps1 -Action start
```
*Script sẽ tự động:*
- Gửi lệnh `start-db-instance` cho RDS và chờ AWS xác nhận database đã sẵn sàng (`available`).
- Tự động scale lại 9 ECS services lên `desired_count = 1`.
- Sau 1-2 phút, toàn bộ ứng dụng và Web UI hoạt động trở lại bình thường!

---

### Cách 2: Thực Hiện Bằng Lệnh AWS CLI Thủ Công

Nếu bạn muốn tự chạy lệnh terminal mà không dùng script:

#### Để DỪNG (Stop / Scale to 0):
```powershell
# 1. Scale 9 services về 0
$services = "web", "gateway", "auth-service", "course-service", "content-service", "progress-service", "assessment-service", "challenge-service", "ai-tutor-service"
foreach ($s in $services) {
    aws ecs update-service --cluster sagelms-dev-ecs --service $s --desired-count 0 --region ap-southeast-1
}

# 2. Dừng Database RDS
aws rds stop-db-instance --db-instance-identifier sagelms-dev-rds --region ap-southeast-1
```

#### Để BẬT LẠI (Start / Scale to 1):
```powershell
# 1. Bật Database RDS và chờ sẵn sàng
aws rds start-db-instance --db-instance-identifier sagelms-dev-rds --region ap-southeast-1
aws rds wait db-instance-available --db-instance-identifier sagelms-dev-rds --region ap-southeast-1

# 2. Scale 9 services lên lại 1
$services = "web", "gateway", "auth-service", "course-service", "content-service", "progress-service", "assessment-service", "challenge-service", "ai-tutor-service"
foreach ($s in $services) {
    aws ecs update-service --cluster sagelms-dev-ecs --service $s --desired-count 1 --region ap-southeast-1
}
```

---

### Cách 3: Thao Tác Trên AWS Management Console

#### 1. Dừng / Bật RDS PostgreSQL:
1. Mở AWS Console -> tìm dịch vụ **RDS** (Region: **Singapore**).
2. Vào mục **Databases** -> Tích chọn `sagelms-dev-rds`.
3. Nhấp vào menu nút **Actions** ở góc trên bên phải:
   - Để tắt: Chọn **Stop temporarily**.
   - Để bật lại: Chọn **Start**.

> ⚠️ **Lưu ý của AWS về RDS Stop:**
> AWS chỉ cho phép trạng thái `Stopped` tối đa **7 ngày liên tục**. Nếu sau 7 ngày bạn không bật lại, AWS sẽ tự động Start instance lên để thực hiện các tác vụ bảo trì hệ điều hành. Do đó, nếu nghỉ quá 7 ngày, bạn chỉ cần chạy lệnh Stop lại một lần nữa.

#### 2. Scale ECS Services về 0 / lên 1:
1. Mở AWS Console -> tìm dịch vụ **ECS** -> chọn cụm **`sagelms-dev-ecs`**.
2. Tại tab **Services**, tích chọn một service (ví dụ `web`) -> Nhấp nút **Update service**.
3. Tại ô **Desired tasks**, sửa số `1` thành số `0` (để tắt) hoặc từ `0` thành `1` (để bật lại) -> Nhấp **Update**.

---

# 4. Chiến Lược 2: "Đóng Băng Hoàn Toàn" Khi Nghỉ Dài Hạn (Deep Freeze)

> ❄️ **ÁP DỤNG KHI:**
> Bạn bảo vệ đồ án/nghiệm thu xong, hoặc tạm dừng dự án trong nhiều tuần/nhiều tháng và muốn **chi phí gần như bằng $0** (chỉ còn tốn vài cent tiền lưu trữ file code/image trên S3 và ECR).

### Cách thực hiện bằng OpenTofu:

#### 1. Hủy toàn bộ hạ tầng dev:
```powershell
cd infra/aws/opentofu/envs/dev

# Hủy toàn bộ 120 tài nguyên AWS (xóa cả ALB, NAT Gateway, ECS, RDS, Redis)
tofu destroy -auto-approve
```
*Sau lệnh này:* Mọi tài nguyên tính phí theo giờ biến mất hoàn toàn. Tiền đám mây giảm xuống mức tối thiểu (gần như $0).

#### 2. Khôi phục lại khi cần demo tiếp:
Vì toàn bộ hạ tầng đã được chuẩn hóa thành mã (IaC), việc dựng lại toàn bộ hệ thống nguyên vẹn như cũ cực kỳ đơn giản:
```powershell
cd infra/aws/opentofu/envs/dev

# 1. Dựng lại toàn bộ 120 tài nguyên AWS
tofu apply -auto-approve

# 2. Chạy lại task seed dữ liệu để nạp lại 28 khóa học vào RDS mới
# (Sử dụng script seeder đã được chuẩn bị sẵn)
```
*Thời gian khôi phục:* Khoảng **10 - 15 phút** tự động hoàn toàn.

---

# 5. Tóm Tắt Bảng So Sánh Giữa 2 Chiến Lược

| Tiêu chí so sánh | Chiến lược 1: Sleep Mode (Khuyên Dùng) | Chiến lược 2: Deep Freeze (tofu destroy) |
| :--- | :--- | :--- |
| **Mức tiết kiệm chi phí** | Giảm **~60% - 70%** (tiết kiệm ~$95/tháng) | Giảm **~98%** (tiết kiệm ~$170/tháng) |
| **Tài nguyên bị dừng** | 9 ECS Fargate Tasks + RDS Database | Toàn bộ (ECS, RDS, NAT, ALB, Redis) |
| **Dữ liệu Database** | **Giữ nguyên 100%** | Bị xóa (cần seed lại từ file SQL) |
| **Địa chỉ URL & ALB** | **Giữ nguyên không đổi** | Bị hủy, khi tạo lại sẽ có URL mới |
| **Thời gian bật lại** | **1 - 2 phút** | **10 - 15 phút** |
| **Thao tác thực hiện** | Chạy `.\scripts\aws\manage-cost.ps1 -Action stop/start` | Chạy `tofu destroy` / `tofu apply` |
| **Mục đích sử dụng** | Nghỉ qua đêm, ngày cuối tuần, giờ không code | Tạm dừng dự án nhiều tuần, bảo vệ đồ án xong |
