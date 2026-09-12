# Cẩm Nang Thiết Lập Giám Sát SRE & Hệ Thống Cảnh Báo Tự Động (CloudWatch + Amazon SNS)

Tài liệu này hướng dẫn chi tiết toàn bộ kiến trúc giám sát độ tin cậy (**SRE - Site Reliability Engineering**) và hệ thống phát cảnh báo sự cố tự động (**Incident Alerting Pipeline**) được xây dựng bằng **OpenTofu (IaC)** trên nền tảng **Amazon CloudWatch** và **Amazon SNS (Simple Notification Service)** cho dự án SageLMS.

Kèm theo đó là **hướng dẫn từng bước kiểm tra và kích hoạt thử nghiệm trực tiếp trên AWS Management Console** để bạn dễ dàng nắm bắt và vận hành.

---

## 🏛️ I. Tổng Quan Kiến Trúc Giám Sát & Cảnh Báo

### 1. Vấn đề thực tế trong vận hành Microservices
Trong mô hình 9 microservices chạy trên AWS ECS Fargate và RDS:
* Nếu dịch vụ Gateway sập hoặc target host bị chết (`UnHealthyHostCount > 0`), người dùng sẽ nhận lỗi 502/504 Bad Gateway.
* Nếu tải hệ thống đột biến khiến CPU hoặc Memory của Fargate Cluster vượt quá 85%, ứng dụng sẽ phản hồi chậm hoặc bị OOM (Out Of Memory) Kill.
* Nếu database RDS quá tải (`CPUUtilization > 80%`), toàn bộ các dịch vụ gọi CSDL sẽ bị nghẽn connection pool.
* **Nếu không có cơ chế cảnh báo chủ động (Push Notification):** Đội ngũ kỹ sư chỉ biết sự cố khi người dùng phàn nàn.

### 2. Mô hình Luồng Dữ liệu Cảnh báo (Alerting Pipeline)

```text
  ┌────────────────────────────────────────────────────────────────────────┐
  │                           AWS Cloud Resources                          │
  │  ALB (5XX, Unhealthy) │ ECS Cluster (CPU, RAM) │ RDS PostgreSQL (CPU)  │
  └───────────────────────────────────┬────────────────────────────────────┘
                                      │ CloudWatch Metrics (Mỗi 60s)
                                      ▼
  ┌────────────────────────────────────────────────────────────────────────┐
  │                       Amazon CloudWatch Alarms                         │
  │  1. sagelms-dev-alb-high-5xx        (Ngưỡng 5XX > 10 / 2 mins)         │
  │  2. sagelms-dev-alb-unhealthy-hosts (Ngưỡng Host chết > 0 / 2 mins)    │
  │  3. sagelms-dev-ecs-cpu-high        (Ngưỡng ECS CPU > 85% / 3 mins)    │
  │  4. sagelms-dev-ecs-memory-high     (Ngưỡng ECS RAM > 85% / 3 mins)    │
  │  5. sagelms-dev-rds-cpu-high        (Ngưỡng RDS CPU > 80% / 3 mins)    │
  └───────────────────────────────────┬────────────────────────────────────┘
                                      │ Trigger: ALARM (Sự cố) / OK (Phục hồi)
                                      ▼
  ┌────────────────────────────────────────────────────────────────────────┐
  │                    Amazon SNS Topic: sagelms-dev-alerts                │
  │               (arn:aws:sns:ap-southeast-1:900069968619:...)            │
  └───────────────────────────────────┬────────────────────────────────────┘
                                      │ Email Protocol (Push Notification)
                                      ▼
                       ┌─────────────────────────────┐
                       │   daithanghuynhle@gmail.com │
                       │    (Đã xác nhận Subscription)│
                       └─────────────────────────────┘
```

---

## ⚙️ II. Chi Tiết Triển Khai Bằng OpenTofu IaC

Toàn bộ hệ thống giám sát và thông báo được khai báo tập trung trong module:  
`infra/aws/opentofu/modules/monitoring/`:

### 1. Amazon SNS Topic & Email Subscription
```hcl
# 1. Tạo Topic thông báo sự cố
resource "aws_sns_topic" "alerts" {
  name         = "${var.name_prefix}-alerts"
  display_name = "SageLMS Alerts"

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-alerts"
  })
}

# 2. Đăng ký email người trực SRE
resource "aws_sns_topic_subscription" "email" {
  count     = var.alert_email != "" ? 1 : 0
  topic_arn = aws_sns_topic.alerts.arn
  protocol  = "email"
  endpoint  = var.alert_email
}
```

### 2. Danh mục 5 CloudWatch Metric Alarms

| Tên Alarm | Metric Name | Namespace | Điều Kiện Kích Hoạt | Ý Nghĩa Nghiệp Vụ |
|---|---|---|---|---|
| `sagelms-dev-alb-high-5xx` | `HTTPCode_Target_5XX_Count` | `AWS/ApplicationELB` | Sum > 10 trong 2 chu kỳ (2 phút) | Cảnh báo khi backend trả về lỗi máy chủ hàng loạt cho người dùng. |
| `sagelms-dev-alb-unhealthy-hosts` | `UnHealthyHostCount` | `AWS/ApplicationELB` | Max > 0 trong 2 chu kỳ (2 phút) | Cảnh báo ngay lập tức khi Spring Cloud Gateway hoặc bất kỳ target container nào rớt health check (`/actuator/health`). |
| `sagelms-dev-ecs-cpu-high` | `CPUUtilization` | `AWS/ECS` | Avg > 85% trong 3 chu kỳ (3 phút) | Cảnh báo cụm ECS Fargate bị nghẽn xử lý tính toán, cần scale-out task. |
| `sagelms-dev-ecs-memory-high` | `MemoryUtilization` | `AWS/ECS` | Avg > 85% trong 3 chu kỳ (3 phút) | Cảnh báo nguy cơ tràn RAM / rò rỉ bộ nhớ (OOM crash). |
| `sagelms-dev-rds-cpu-high` | `CPUUtilization` | `AWS/RDS` | Avg > 80% trong 3 chu kỳ (3 phút) | Cảnh báo CSDL PostgreSQL quá tải truy vấn / thiếu index. |

> [!NOTE]
> Tất cả 5 Alarms đều được cấu hình cả `alarm_actions` và `ok_actions`:
> * Khi rơi vào trạng thái nguy cấp (**ALARM**): Bắn email báo động kèm chi tiết số liệu vi phạm.
> * Khi hệ thống phục hồi bình thường (**OK**): Bắn email xác nhận trạng thái bình ổn trở lại.

---

## 🔍 III. Hướng Dẫn Từng Bước Kiểm Tra Trên AWS Console

Dưới đây là các bước để bạn tự kiểm tra toàn bộ cấu hình trực tiếp trên giao diện AWS Console:

### 1. Kiểm tra Amazon SNS Topic & Subscription
* **URL:** [Amazon SNS Console (Singapore)](https://ap-southeast-1.console.aws.amazon.com/sns/v3/home?region=ap-southeast-1#/topics)
* **Các bước xem:**
  1. Vào menu bên trái chọn **Topics**.
  2. Tìm topic: `sagelms-dev-alerts`.
  3. Bấm vào chi tiết topic:
     * **ARN:** `arn:aws:sns:ap-southeast-1:900069968619:sagelms-dev-alerts`
     * **Display name:** `SageLMS Alerts`
  4. Cuộn xuống tab **Subscriptions**, bạn sẽ thấy:
     * **Protocol:** `Email`
     * **Endpoint:** `daithanghuynhle@gmail.com`
     * **Status:** `Confirmed` (Kèm theo Subscription ID hợp lệ `2c958048-cfd7-46fc-90b9-343db3fc57ce`).

---

### 2. Kiểm tra Danh Sách 5 CloudWatch Alarms
* **URL:** [CloudWatch Alarms Console](https://ap-southeast-1.console.aws.amazon.com/cloudwatch/home?region=ap-southeast-1#alarmsV2:)
* **Các bước xem:**
  1. Đảm bảo Region là **Singapore (`ap-southeast-1`)**.
  2. Tại ô tìm kiếm hoặc danh sách Alarms, bạn sẽ thấy 5 Alarms đều có tiền tố `sagelms-dev-`:
     * `sagelms-dev-alb-high-5xx`
     * `sagelms-dev-alb-unhealthy-hosts`
     * `sagelms-dev-ecs-cpu-high`
     * `sagelms-dev-ecs-memory-high`
     * `sagelms-dev-rds-cpu-high`
  3. Tất cả đang ở trạng thái xanh lá: **`OK`**.
  4. Bấm vào một Alarm bất kỳ (ví dụ: `sagelms-dev-alb-unhealthy-hosts`):
     * Tab **Details**: Xem đồ thị metric thời gian thực, chu kỳ 1 phút.
     * Tab **Actions**: Kiểm tra mục `Whenever this alarm is in state ALARM` -> Gửi tới `sagelms-dev-alerts`.
     * Mục `Whenever this alarm is in state OK` -> Gửi tới `sagelms-dev-alerts`.

---

### 3. Kiểm tra Dashboard Vận Hành (CloudWatch Operations Dashboard)
* **URL:** [CloudWatch Dashboard: sagelms-dev-operations](https://ap-southeast-1.console.aws.amazon.com/cloudwatch/home?region=ap-southeast-1#dashboards:name=sagelms-dev-operations)
* **Thông tin quan sát được:**
  * Biểu đồ tổng lượng Request vào Application Load Balancer.
  * Tỷ lệ lỗi 4XX và 5XX.
  * Target Response Time (Latency tính bằng mili-giây).
  * Mức sử dụng CPU và Memory của cụm ECS Fargate.
  * CPU Utilization và Storage Free Space của RDS PostgreSQL.

---

## 🧪 IV. Hướng Dẫn Tái Hiện / Test Thử Tình Huống Thật

Bạn có thể chủ động kiểm thử luồng phát cảnh báo bất kỳ lúc nào mà không cần làm sập ứng dụng thật:

### Kịch bản: Giả lập kích hoạt Báo Động (ALARM State)
Chạy lệnh sau qua AWS CLI trong PowerShell:
```powershell
aws cloudwatch set-alarm-state `
  --alarm-name "sagelms-dev-alb-unhealthy-hosts" `
  --state-value ALARM `
  --state-reason "Kiem tra dot xuat luong canh bao SRE SNS Email" `
  --region ap-southeast-1
```
* **Kết quả:** Ngay lập tức trong vòng 5-10 giây, hộp thư `daithanghuynhle@gmail.com` sẽ nhận email với tiêu đề:
  `ALARM: "sagelms-dev-alb-unhealthy-hosts" in Asia Pacific (Singapore)`
  thông báo chi tiết lý do và thời gian kích hoạt.

### Kịch bản: Khôi phục trạng thái Bình Thường (OK State)
Sau khi nhận mail, đưa hệ thống trở lại trạng thái an toàn:
```powershell
aws cloudwatch set-alarm-state `
  --alarm-name "sagelms-dev-alb-unhealthy-hosts" `
  --state-value OK `
  --state-reason "Da xu ly xong su co gia lap, he thong tro lai binh thuong" `
  --region ap-southeast-1
```
* **Kết quả:** Hộp thư nhận tiếp email thứ hai xác nhận:
  `OK: "sagelms-dev-alb-unhealthy-hosts" in Asia Pacific (Singapore)`

---

## 📌 V. Tóm Tắt Giá Trị Cho Dự Án
1. **Tuân thủ Chuẩn SRE Quốc tế:** Hệ thống không chỉ chạy tốt mà còn có khả năng tự giám sát và báo động khi có biến cố.
2. **Không phát sinh chi phí:** SNS Topic và Email Notification nằm trọn vẹn trong AWS Free Tier (1.000 email thông báo miễn phí mỗi tháng).
3. **Mã nguồn hóa hoàn toàn (IaC):** Khi chuyển từ môi trường `dev` sang `prod`, chỉ cần đổi biến `alert_email` là có ngay toàn bộ hạ tầng cảnh báo chuẩn mực.
