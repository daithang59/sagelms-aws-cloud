# Hướng Dẫn Kiểm Tra & Vận Hành Kiến Trúc Hybrid Egress (AWS VPC Endpoints)

Tài liệu này tổng hợp toàn bộ quá trình triển khai kiến trúc **Hybrid Egress** cho hệ thống SageLMS, giải thích chi tiết từng bước kỹ thuật đã thực hiện bằng OpenTofu IaC và cung cấp **hướng dẫn từng bước để bạn tự kiểm tra trực tiếp trên AWS Management Console**.

---

## 🏛️ I. Tổng Quan Kiến Trúc & Mục Tiêu

### 1. Bối cảnh trước khi triển khai
* Toàn bộ 9 microservices của SageLMS chạy trên ECS Fargate trong Private App Subnets (`10.20.11.0/24` & `10.20.12.0/24`).
* Trước đây, khi ECS Fargate cần:
  * Kéo container images từ Amazon ECR.
  * Đọc secrets (Database password, JWT secret, Gemini key) từ AWS Secrets Manager.
  * Đẩy logs qua `awslogs` lên Amazon CloudWatch.
  * Tải tài liệu học tập từ Amazon S3.
* **Tất cả các lưu lượng trên đều phải đi vòng qua NAT Gateway ra Internet công cộng.** Điều này làm tăng chi phí Data Transfer của NAT Gateway ($0.059/GB) và không đạt chuẩn bảo mật Private Isolation tuyệt đối.

### 2. Kiến trúc Hybrid Egress sau khi triển khai
* **95%+ Lưu lượng nội bộ AWS:** Được chuyển sang chạy qua **AWS VPC Endpoints (AWS PrivateLink & Gateway Endpoint)**. Toàn bộ lưu lượng ECR, S3, Secrets Manager, CloudWatch Logs đi trên hạ tầng cáp quang riêng của AWS, không bao giờ chạm ra ngoài Internet, không tốn băng thông NAT Gateway.
* **5% Lưu lượng SaaS bên ngoài:** Duy trì NAT Gateway duy nhất cho **AI Tutor Service** gọi ra Google Gemini API (`generativelanguage.googleapis.com`).

```
                               ┌──► S3 Gateway Endpoint ───────────► Amazon S3 (Layers & Materials)
                               ├──► ECR Endpoints (.api & .dkr) ───► Amazon ECR (Pull 9 microservices)
[ECS Private Subnets: 10.20.x] ┼──► Secrets Manager Endpoint ──────► AWS Secrets Manager (JWT, DB)
                               ├──► CloudWatch Logs Endpoint ──────► Amazon CloudWatch (/ecs/...)
                               │
                               └──► NAT Gateway (0.0.0.0/0) ───────► Google Gemini API (SaaS duy nhất)
```

---

## ⚙️ II. Chi Tiết Từng Bước Đã Thực Hiện

### Bước 1: Tra cứu chuẩn kỹ thuật từ AWS Documentation
Theo tài liệu chính thức từ AWS ([*Amazon ECS interface VPC endpoints*](https://docs.aws.amazon.com/AmazonECS/latest/developerguide/vpc-endpoints.html)):
1. ECS Fargate không cần endpoint cho chính service `ecs`, nhưng **bắt buộc cần 2 endpoints cho ECR**:
   * `com.amazonaws.region.ecr.api` (Interface)
   * `com.amazonaws.region.ecr.dkr` (Interface)
2. **S3 Gateway Endpoint là bắt buộc:** Docker image layers của ECR thực tế được lưu trên Amazon S3. Nếu không có S3 Endpoint hoặc NAT Gateway, Fargate sẽ bị timeout khi kéo layer image. S3 Gateway Endpoint hoàn toàn **miễn phí ($0.00)**.
3. **Secrets Manager & CloudWatch Logs:** Cần `secretsmanager` và `logs` để container lấy biến môi trường nhạy cảm và stream logs.
4. **Private DNS:** Bắt buộc bật `private_dns_enabled = true` trên các Interface Endpoints để DNS nội bộ của AWS tự động phân giải domain dịch vụ sang IP Private của Endpoint.

---

### Bước 2: Xây dựng Module OpenTofu `modules/vpc-endpoints`
Để đảm bảo tính độc lập và sạch sẽ của mã nguồn, chúng tôi tạo riêng module:
`infra/aws/opentofu/modules/vpc-endpoints/`:

1. **Security Group chuyên dụng (`aws_security_group.vpc_endpoints`):**
   * Tên: `sagelms-dev-vpce-sg` (ID: `sg-076c20cb9450d6c33`).
   * Ingress: Chỉ mở cổng **TCP 443 (HTTPS)** và **chỉ cho phép nguồn từ Security Group của ECS Tasks** (`sagelms-dev-ecs-sg`).
2. **S3 Gateway Endpoint (`aws_vpc_endpoint.s3`):**
   * Loại: `Gateway`.
   * Gắn trực tiếp vào Route Table của Private App Subnets (`rtb-0707e22f323c69de4`).
3. **4 Interface Endpoints (AWS PrivateLink):**
   * Gắn vào cả 2 Subnets `private_app` (AZ `ap-southeast-1a` và `ap-southeast-1b`) để đảm bảo tính sẵn sàng cao (Multi-AZ High Availability).
   * Bật `private_dns_enabled = true`.

---

### Bước 3: Tích hợp vào Root Dev Environment
1. Cập nhật `infra/aws/opentofu/envs/dev/variables.tf`: Bổ sung cờ `enable_vpc_endpoints = true`.
2. Cập nhật `infra/aws/opentofu/envs/dev/main.tf`: Khởi tạo module `vpc_endpoints`.
3. Cập nhật `infra/aws/opentofu/envs/dev/outputs.tf`: Xuất các ID của VPC Endpoints để dễ quản lý.

---

### Bước 4: Khởi tạo và Áp dụng (Tofu Plan & Apply)
* **Kế hoạch (Plan):** `6 to add, 0 to change, 0 to destroy`.
* **Thực thi (Apply):** Hoàn tất trong **44 giây**, không có lỗi, không ảnh hưởng đến bất kỳ tài nguyên đang chạy nào.

---

## 📋 III. Bảng Danh Mục Tài Nguyên Đã Tạo

| Tên Resource | Loại | Resource ID | Trạng Thái | Vị Trí Triển Khai |
|---|:---:|---|:---:|---|
| **S3 Endpoint** | Gateway | `vpce-0561f863de7f8e87d` | **available** | Route Table `rtb-0707e22f323c69de4` |
| **ECR API Endpoint** | Interface | `vpce-031e6700296f2106b` | **available** | Subnet `subnet-0c944f26...` & `subnet-0e5c247f...` |
| **ECR DKR Endpoint** | Interface | `vpce-0eef3280285263686` | **available** | Subnet `subnet-0c944f26...` & `subnet-0e5c247f...` |
| **Secrets Manager** | Interface | `vpce-0479540742fcc3257` | **available** | Subnet `subnet-0c944f26...` & `subnet-0e5c247f...` |
| **CloudWatch Logs** | Interface | `vpce-070673ee503037be2` | **available** | Subnet `subnet-0c944f26...` & `subnet-0e5c247f...` |
| **VPC Endpoint SG** | Security Group | `sg-076c20cb9450d6c33` | **active** | VPC `vpc-03ee678d9e279317e` |

---

## 🔍 IV. Hướng Dẫn Từng Bước Kiểm Tra Trên AWS Management Console

Bạn có thể đăng nhập vào AWS Console và kiểm tra theo 4 mục dưới đây:

### 1. Kiểm tra danh sách VPC Endpoints
* **Link trực tiếp:** [AWS VPC Endpoints Console (Singapore)](https://ap-southeast-1.console.aws.amazon.com/vpc/home?region=ap-southeast-1#Endpoints:)
* **Các bước kiểm tra:**
  1. Đảm bảo góc trên bên phải đang chọn Region: **Singapore (`ap-southeast-1`)**.
  2. Tại ô tìm kiếm, nhập filter: `sagelms-dev`.
  3. Bạn sẽ thấy danh sách **5 VPC Endpoints**:
     * `sagelms-dev-vpce-s3` (Type: Gateway, Status: Available).
     * `sagelms-dev-vpce-ecr-api` (Type: Interface, Status: Available).
     * `sagelms-dev-vpce-ecr-dkr` (Type: Interface, Status: Available).
     * `sagelms-dev-vpce-secretsmanager` (Type: Interface, Status: Available).
     * `sagelms-dev-vpce-logs` (Type: Interface, Status: Available).
  4. Click vào một Interface Endpoint bất kỳ (ví dụ `sagelms-dev-vpce-secretsmanager`):
     * Tab **Details**: Mục **Private DNS names** hiển thị `Enabled: Yes`.
     * Tab **Subnets**: Hiển thị 2 Subnet thuộc 2 AZ (`ap-southeast-1a` và `ap-southeast-1b`).
     * Tab **Security Groups**: Gắn đúng Security Group `sagelms-dev-vpce-sg`.

---

### 2. Kiểm tra Route Table (Đối với S3 Gateway Endpoint)
* **Link trực tiếp:** [AWS VPC Route Tables Console](https://ap-southeast-1.console.aws.amazon.com/vpc/home?region=ap-southeast-1#RouteTables:)
* **Các bước kiểm tra:**
  1. Tìm Route Table có tên: `sagelms-dev-app-rt-1` (ID: `rtb-0707e22f323c69de4`).
  2. Click vào tab **Routes**:
     * Dòng 1: `10.20.0.0/16` -> Target: `local`.
     * Dòng 2: `0.0.0.0/0` -> Target: `nat-xxxx` (NAT Gateway).
     * **Dòng mới xuất hiện:** `pl-63a5400a (com.amazonaws.ap-southeast-1.s3)` -> Target: **`vpce-0561f863de7f8e87d`**.
  3. Điều này xác nhận mọi request gửi tới S3 từ Private Subnet sẽ tự động rẽ sang S3 Gateway Endpoint mà không đi qua NAT Gateway.

---

### 3. Kiểm tra Card Mạng Ảo (Network Interfaces - ENIs)
* **Link trực tiếp:** [AWS EC2 Network Interfaces Console](https://ap-southeast-1.console.aws.amazon.com/ec2/home?region=ap-southeast-1#NIC:)
* **Các bước kiểm tra:**
  1. Tại ô tìm kiếm, nhập filter: `sagelms-dev-vpce`.
  2. Bạn sẽ thấy **8 Network Interfaces (ENIs)** được tạo ra (4 Interface Endpoints x 2 AZs).
  3. Cột **Primary private IPv4 IP** sẽ hiển thị các địa chỉ IP nội bộ thuộc dải `10.20.11.x` và `10.20.12.x`.
  4. Đây chính là các IP Private mà ECS Fargate sẽ kết nối tới khi kéo image hay lấy secrets.

---

### 4. Kiểm tra Security Group của VPC Endpoints
* **Link trực tiếp:** [AWS Security Groups Console](https://ap-southeast-1.console.aws.amazon.com/vpc/home?region=ap-southeast-1#SecurityGroups:)
* **Các bước kiểm tra:**
  1. Tìm Security Group có tên: `sagelms-dev-vpce-sg` (ID: `sg-076c20cb9450d6c33`).
  2. Click vào tab **Inbound rules**:
     * Type: `HTTPS`.
     * Port range: `443`.
     * Source: `sg-xxxx` (ID của `sagelms-dev-ecs-sg`).
  3. Cấu hình này đảm bảo chỉ các task ECS trong cụm mới có quyền gọi vào VPC Endpoints, chặn hoàn toàn truy cập từ bên ngoài.

---

## 💰 V. Hướng Dẫn Quản Lý Chi Phí & Rollback (Khi Cần)

### 1. Chi phí duy trì
* **S3 Gateway Endpoint:** Hoàn toàn **miễn phí ($0.00)**.
* **4 Interface Endpoints:** AWS tính phí **$0.01 / AZ / giờ** (~$7.20 / endpoint / AZ / tháng).
  * Với 2 AZ: 4 endpoints x 2 AZ = 8 ENIs = **~$57.60 / tháng**.

### 2. Cách tạm tắt Endpoints để tiết kiệm tiền (Khi không dùng)
Khi bạn muốn tắt các endpoints này để không bị tính tiền theo giờ, bạn chỉ cần sửa 1 dòng trong file [envs/dev/variables.tf](file:///c:/sagelms/infra/aws/opentofu/envs/dev/variables.tf):
```hcl
variable "enable_vpc_endpoints" {
  type    = bool
  default = false  # Đổi từ true -> false
}
```
Sau đó chạy:
```powershell
cd infra/aws/opentofu/envs/dev
tofu apply -auto-approve
```
OpenTofu sẽ tự động hủy 4 Interface Endpoints và Security Group (tiết kiệm 100% tiền), khi nào cần dùng lại chỉ việc đổi thành `true` và apply lại.

### 3. Lệnh Rollback hoàn toàn về trạng thái ban đầu
Nếu bạn muốn xóa sạch toàn bộ các endpoints này ngay lập tức qua dòng lệnh:
```powershell
cd infra/aws/opentofu/envs/dev
tofu destroy -target=module.vpc_endpoints -auto-approve
```
Hệ thống sẽ xóa sạch 6 tài nguyên vừa tạo trong 30 giây mà không ảnh hưởng tới bất kỳ thành phần nào khác.
