# Kế Hoạch Triển Khai Hoàn Thiện Hướng 2 (Phase 2)
## Tên Miền Riêng (Custom Domain), Chứng Chỉ HTTPS (SSL/TLS ACM) & CI/CD Tự Động Hóa

> **Mục tiêu:**
> Hoàn thành 5% cuối cùng để chuyển hệ thống SageLMS từ môi trường Lab ALB DNS thô sang môi trường vận hành tiêu chuẩn doanh nghiệp (Production-Grade):
> 1. Gắn tên miền chính thức của bạn (ví dụ: `sagelms.id.vn` hoặc `app.sagelms.id.vn`).
> 2. Kích hoạt chứng chỉ bảo mật HTTPS (SSL/TLS) tự động gia hạn miễn phí qua **AWS Certificate Manager (ACM)**.
> 3. Tự động chuyển hướng toàn bộ traffic HTTP (port 80) sang HTTPS (port 443) bảo mật cao.
> 4. Kích hoạt pipeline **GitHub Actions CI/CD** tự động build và deploy lên AWS mỗi khi bạn `git push`.

---

# MỤC LỤC
1. [Sơ Đồ Luồng Hoạt Động Hướng 2](#1-sơ-đồ-luồng-hoạt-động-hướng-2)
2. [Giai Đoạn 1: Yêu Cầu Chứng Chỉ SSL Trên AWS Certificate Manager (ACM)](#giai-đoạn-1-yêu-cầu-chứng-chỉ-ssl-trên-aws-certificate-manager-acm)
3. [Giai Đoạn 2: Cấu Hình DNS Tại Nhà Cung Cấp Tên Miền Của Bạn](#giai-đoạn-2-cấu-hình-dns-tại-nhà-cung-cấp-tên-miền-của-bạn)
4. [Giai Đoạn 3: Cập Nhật OpenTofu Kích Hoạt HTTPS & Redirect](#giai-đoạn-3-cập-nhật-opentofu-kích-hoạt-https--redirect)
5. [Giai Đoạn 4: Cấu Hình GitHub Actions Secrets Kích Hoạt CI/CD Tự Động](#giai-đoạn-4-cấu-hình-github-actions-secrets-kích-hoạt-cicd-tự-động)
6. [Giai Đoạn 5: Kiểm Thử Toàn Diện Sau Khi Hoàn Tất Hướng 2](#giai-đoạn-5-kiểm-thử-toàn-diện-sau-khi-hoàn-tất-hướng-2)

---

# 1. Sơ Đồ Luồng Hoạt Động Hướng 2

```mermaid
sequenceDiagram
    autonumber
    actor User as Người dùng (Trình duyệt)
    participant DNS as Nhà cung cấp DNS Tên Miền (Cloudflare/Namecheap/Mắt Bão)
    participant ALB as AWS Application Load Balancer (Port 80/443)
    participant ACM as AWS Certificate Manager (SSL/TLS)
    participant ECS as ECS Fargate (Web & Gateway)

    Note over User,DNS: Giai đoạn 1 & 2: Cấu hình Tên Miền & Chứng chỉ
    User->>DNS: Truy vấn https://sagelms.id.vn
    DNS-->>User: Trả về CNAME -> sagelms-dev-alb-1733302261...elb.amazonaws.com

    Note over User,ALB: Giai đoạn 3: Kết nối HTTPS an toàn
    User->>ALB: Gửi yêu cầu HTTP port 80
    ALB-->>User: 301 Moved Permanently -> Chuyển hướng sang https://sagelms.id.vn
    User->>ALB: Bắt tay TLS handshake trên port 443
    ALB->>ACM: Xác thực chứng chỉ SSL hợp lệ
    ALB-->>User: Kết nối được mã hóa TLS 1.3 (Ổ khóa xanh an toàn)
    ALB->>ECS: Chuyển tiếp traffic an toàn vào container Web/Gateway
```

---

# 2. Giai Đoạn 1: Yêu Cầu Chứng Chỉ SSL Trên AWS Certificate Manager (ACM)

AWS cung cấp chứng chỉ SSL công khai **hoàn toàn miễn phí** và **tự động gia hạn hàng năm** mà bạn không cần mua hay gia hạn thủ công.

### Các Bước Thực Hiện Trên AWS Console:
1. Mở trình duyệt, truy cập [AWS Management Console](https://ap-southeast-1.console.aws.amazon.com/acm/home?region=ap-southeast-1#/certificates/list).
2. Đảm bảo góc trên bên phải đang chọn Region là **Singapore (`ap-southeast-1`)** (vì ALB của bạn đặt tại Singapore).
3. Nhấp vào nút màu cam **Request certificate** (hoặc **Yêu cầu chứng chỉ**).
4. Chọn **Request a public certificate** -> Nhấn **Next**.
5. Điền thông tin tên miền:
   - **Fully qualified domain name:** Nhập tên miền của bạn (ví dụ: `sagelms.id.vn`).
   - Nhấn **Add another name to this certificate**: Nhập `*.sagelms.id.vn` (Wildcard này giúp chứng chỉ dùng được cho mọi subdomain như `app.sagelms.id.vn`, `api.sagelms.id.vn`).
6. **Validation method (Phương thức xác thực):** 
   - Chọn **DNS validation - recommended** (Xác thực qua bản ghi DNS).
7. **Key algorithm:** Giữ mặc định `RSA 2048`.
8. Nhấn **Request** ở góc dưới bên phải.
9. Trang danh sách chứng chỉ sẽ hiển thị chứng chỉ vừa tạo với trạng thái **Pending validation** (Đang chờ xác thực).
10. **Bấm vào Certificate ID** vừa tạo:
    - Cuộn xuống bảng **Domains**.
    - Bạn sẽ thấy 2 giá trị rất quan trọng để xác thực quyền sở hữu tên miền:
      * **CNAME name:** (Ví dụ dạng `_a7b8c9...sagelms.id.vn.`)
      * **CNAME value:** (Ví dụ dạng `_x1y2z3...acm-validations.aws.`)
    - *Hãy giữ nguyên màn hình này hoặc copy 2 giá trị trên để sang Giai đoạn 2.*

---

# 3. Giai Đoạn 2: Cấu Hình DNS Tại Nhà Cung Cấp Tên Miền Của Bạn

Đăng nhập vào trang quản trị nơi bạn đã mua tên miền (Cloudflare, Namecheap, GoDaddy, Mắt Bão, PA Vietnam, v.v.) và vào phần **DNS Management** (hoặc **Quản lý bản ghi DNS**).

Bạn cần thêm đúng **2 bản ghi CNAME** sau:

### Bản Ghi 1: Xác Thực Quyền Sở Hữu Với AWS ACM (Để cấp chứng chỉ SSL)
- **Loại bản ghi (Type):** `CNAME`
- **Tên (Host / Name):** Copy giá trị **CNAME name** từ ACM ở Giai đoạn 1 *(Lưu ý: Một số nhà cung cấp như Cloudflare/Namecheap sẽ tự điền phần đuôi tên miền, bạn chỉ cần điền chuỗi ký tự trước tên miền, ví dụ `_a7b8c9...`)*.
- **Giá trị (Target / Value):** Copy toàn bộ giá trị **CNAME value** từ ACM (ví dụ: `_x1y2z3...acm-validations.aws.`).
- **Proxy status:** Nếu dùng Cloudflare, hãy chuyển sang **DNS only** (tắt đám mây màu cam để AWS dễ dàng xác thực trực tiếp).
- **TTL:** Chọn `Auto` hoặc `1 min` / `5 mins`.

> ⏳ Sau khi lưu bản ghi 1 khoảng 2 đến 10 phút, quay lại trang AWS Certificate Manager, bạn sẽ thấy trạng thái chứng chỉ chuyển từ **Pending validation** sang **Issued** (Màu xanh lá cây - Đã cấp thành công!). Hãy copy chuỗi **ARN của chứng chỉ** (ví dụ: `arn:aws:acm:ap-southeast-1:900069968619:certificate/xxxx-xxxx-xxxx`).

### Bản Ghi 2: Định Tuyến Tên Miền Về AWS Application Load Balancer
- **Loại bản ghi (Type):** `CNAME`
- **Tên (Host / Name):** `@` (nếu dùng tên miền gốc `sagelms.id.vn`) hoặc subdomain (ví dụ `app` hoặc `lms`).
- **Giá trị (Target / Value):** 
  `sagelms-dev-alb-1733302261.ap-southeast-1.elb.amazonaws.com`
- **TTL:** Chọn `Auto` hoặc `300`.

---

# 4. Giai Đoạn 3: Cập Nhật OpenTofu Kích Hoạt HTTPS & Redirect

Khi chứng chỉ ACM đã ở trạng thái **Issued**, chúng ta sẽ cấu hình OpenTofu để:
1. Mở thêm Listener HTTPS trên cổng **443** của ALB, gắn kèm chứng chỉ ACM vừa cấp.
2. Cấu hình Listener HTTP trên cổng **80** tự động chuyển hướng (Redirect 301) tất cả các request sang HTTPS để đảm bảo bảo mật tuyệt đối.

### Bước 1: Thêm biến Certificate ARN
Mở file [infra/aws/opentofu/envs/dev/variables.tf](file:///c:/sagelms/infra/aws/opentofu/envs/dev/variables.tf) hoặc truyền trực tiếp vào module ALB trong file [infra/aws/opentofu/envs/dev/main.tf](file:///c:/sagelms/infra/aws/opentofu/envs/dev/main.tf):
```hcl
module "alb" {
  source = "../../modules/alb"

  name_prefix       = local.name_prefix
  vpc_id            = module.network.vpc_id
  public_subnet_ids = module.network.public_subnet_ids
  security_group_id = module.security.alb_security_group_id
  certificate_arn   = "<PASTE_ACM_CERTIFICATE_ARN_VÀO_ĐÂY>"
  tags              = local.common_tags
}
```

### Bước 2: Bổ sung HTTPS Listener trong Module ALB
Trong file [infra/aws/opentofu/modules/alb/main.tf](file:///c:/sagelms/infra/aws/opentofu/modules/alb/main.tf):
- Thêm Listener HTTPS 443 sử dụng `var.certificate_arn`:
```hcl
resource "aws_lb_listener" "https" {
  count             = var.certificate_arn != null ? 1 : 0
  load_balancer_arn = aws_lb.main.arn
  port              = 443
  protocol          = "HTTPS"
  ssl_policy        = "ELBSecurityPolicy-TLS13-1-2-2021-06"
  certificate_arn   = var.certificate_arn

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.web.arn
  }
}
```
- Đổi action mặc định của Listener HTTP 80 thành Redirect sang HTTPS 443:
```hcl
resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.main.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type = "redirect"
    redirect {
      port        = "443"
      protocol    = "HTTPS"
      status_code = "HTTP_301"
    }
  }
}
```

### Bước 3: Áp dụng thay đổi hạ tầng
Mở terminal và chạy:
```powershell
cd infra/aws/opentofu/envs/dev
tofu apply -auto-approve
```
*Thời gian chạy:* Khoảng 30 giây. Ngay sau khi xong, ALB sẽ hỗ trợ đồng thời cả HTTP (tự chuyển hướng) và HTTPS với ổ khóa xanh an toàn.

---

# 5. Giai Đoạn 4: Cấu Hình GitHub Actions Secrets Kích Hoạt CI/CD Tự Động

Trong quá trình khởi tạo ở Phase 2, hạ tầng OpenTofu đã tự động tạo sẵn cho bạn một **IAM Role bảo mật cao theo cơ chế OpenID Connect (OIDC)** để GitHub Actions kết nối trực tiếp vào AWS mà **không cần lưu trữ bất kỳ Access Key hay Secret Key nào trên GitHub**.

### Thông tin Role đã được tạo:
- **Role Name:** `sagelms-dev-github-deploy-role`
- **Role ARN:** `arn:aws:iam::900069968619:role/sagelms-dev-github-deploy-role`

### Các Bước Cấu Hình Trên GitHub:
1. Mở trình duyệt và truy cập vào kho chứa GitHub của bạn:
   👉 **[https://github.com/daithang59/sagelms-aws-cloud](https://github.com/daithang59/sagelms-aws-cloud)**
2. Nhấp vào tab **Settings** (ở thanh menu phía trên).
3. Tại menu bên trái, tìm mục **Security** -> Nhấp vào **Secrets and variables** -> chọn **Actions**.
4. Tại mục **Repository secrets**, nhấp vào nút màu xanh lá cây **New repository secret**:
   - **Name:** `AWS_ROLE_TO_ASSUME`
   - **Secret:** Dán giá trị ARN:
     ```text
     arn:aws:iam::900069968619:role/sagelms-dev-github-deploy-role
     ```
   - Nhấn nút **Add secret**.
5. Thêm một secret thứ 2 (nếu cần chỉ định region):
   - Nhấp lại vào **New repository secret**:
   - **Name:** `AWS_REGION`
   - **Secret:** `ap-southeast-1`
   - Nhấn nút **Add secret**.

### Cách Thử Nghiệm CI/CD Hoạt Động Tự Động:
Bây giờ, bất cứ khi nào bạn sửa code trên máy tính, commit và đẩy lên nhánh `main`:
```bash
git add .
git commit -m "feat: updated frontend banner"
git push origin main
```
Pipeline trong file [.github/workflows/cd-aws.yml](file:///c:/sagelms/.github/workflows/cd-aws.yml) sẽ tự động:
1. Kích hoạt GitHub Runner.
2. Đăng nhập an toàn vào AWS qua OIDC Role.
3. Build lại container image cho các service có thay đổi.
4. Đẩy image mới lên ECR.
5. Cập nhật task definition và ra lệnh cho ECS Fargate triển khai cuộn (Rolling update không gây gián đoạn dịch vụ).

---

# 6. Giai Đoạn 5: Kiểm Thử Toàn Diện Sau Khi Hoàn Tất Hướng 2

Sau khi bạn hoàn thành các giai đoạn trên, hãy chạy kịch bản kiểm tra khói trực tiếp với tên miền riêng của bạn:

```powershell
.\scripts\aws\smoke-test.ps1 -BaseUrl "https://sagelms.id.vn"
```

### Các tiêu chí nghiệm thu hoàn thành Hướng 2 (Checklist nghiệm thu):
- [ ] Truy cập `http://sagelms.id.vn` tự động chuyển hướng sang `https://sagelms.id.vn` (HTTP 301).
- [ ] Trình duyệt hiển thị biểu tượng **Ổ khóa bảo mật** hợp lệ từ Amazon Trust Services mà không bị cảnh báo "Not Secure".
- [ ] Đăng nhập và trải nghiệm chức năng mượt mà trên tên miền chính thức.
- [ ] Tab **Actions** trên kho GitHub hiển thị workflow chạy màu xanh lá cây (**Success**).

---

# TỔNG KẾT
Khi hoàn thành toàn bộ các bước trong tài liệu này, bạn đã chính thức làm chủ một nền tảng học tập trực tuyến Microservices hoàn chỉnh, bảo mật cấp doanh nghiệp, tự động hóa 100% trên nền tảng điện toán đám mây hàng đầu thế giới (AWS).
