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

# 3. Giai Đoạn 2: Cấu Hình Chi Tiết Trên Cloudflare DNS & SSL/TLS

Cloudflare là một trong những nhà cung cấp DNS tốt nhất thế giới với tốc độ phân giải tính bằng mili-giây và hỗ trợ tính năng **CNAME Flattening** (cho phép trỏ bản ghi CNAME ngay tại tên miền gốc `@` mà không bị vi phạm chuẩn RFC).

Khi kết hợp Cloudflare với AWS Application Load Balancer (ALB), bạn cần thực hiện tuần tự các bước dưới đây trên giao diện quản trị **Cloudflare Dashboard**:

---

### Bước 2.1: Xác Nhận Name Server (NS) Đã Trỏ Về Cloudflare
1. Đăng nhập vào [Cloudflare Dashboard](https://dash.cloudflare.com/) và chọn tên miền của bạn (ví dụ: `sagelms.id.vn`).
2. Nếu là tên miền mới thêm vào Cloudflare, kiểm tra xem trạng thái tên miền đã hiện **"Active"** (kèm dòng chữ *"Great news! Cloudflare is now protecting your site"*) hay chưa.
3. Nếu chưa Active, hãy đăng nhập vào nhà cung cấp nơi bạn mua domain (Mắt Bão, PA Vietnam, INET, Namecheap...) và cập nhật cặp **Custom NameServer (NS)** theo đúng 2 địa chỉ mà Cloudflare cung cấp (ví dụ: `adam.ns.cloudflare.com` và `eva.ns.cloudflare.com`).

---

### Bước 2.2: Thêm Bản Ghi CNAME Xác Thực SSL Với AWS ACM
> ⚠️ **CỰC KỲ QUAN TRỌNG:** Bản ghi xác thực của AWS ACM bắt buộc phải để ở chế độ **DNS Only (Đám mây màu XÁM)**. Nếu bạn bật đám mây màu cam (Proxied), Cloudflare sẽ ẩn giá trị thực đằng sau mạng proxy, khiến AWS ACM không thể kiểm tra bản ghi và chứng chỉ sẽ bị kẹt vĩnh viễn ở trạng thái `Pending validation`!

1. Trên menu bên trái của Cloudflare, nhấp vào **DNS** -> chọn **Records**.
2. Nhấp vào nút xanh lam **Add record**:
   * **Type:** `CNAME`
   * **Name:** Dán chuỗi **CNAME name** lấy từ AWS ACM ở Giai đoạn 1.
     > *Mẹo cho Cloudflare:* Cloudflare tự động hiểu phần đuôi domain của bạn. Bạn có thể dán toàn bộ chuỗi (ví dụ `_a7b8c9...sagelms.id.vn`), Cloudflare sẽ tự động loại bỏ phần đuôi và chỉ giữ lại phần tiền tố hợp lệ.
   * **Target:** Dán toàn bộ chuỗi **CNAME value** từ AWS ACM (ví dụ: `_x1y2z3...acm-validations.aws.`).
   * **Proxy status:** **TẮT ĐÁM MÂY CAM** -> Chuyển sang **DNS only** (Biểu tượng đám mây màu xám).
   * **TTL:** Giữ `Auto`.
3. Nhấp **Save**.

> ⏳ **Kiểm tra:** Sau khi lưu từ 2 - 5 phút, mở lại tab [AWS Certificate Manager](https://ap-southeast-1.console.aws.amazon.com/acm/home?region=ap-southeast-1#/certificates/list) và nhấn nút Refresh (F5). Trạng thái chứng chỉ sẽ chuyển từ **Pending validation** sang **Issued** (Màu xanh lá cây). Hãy copy lại chuỗi **ARN của chứng chỉ** này để dùng cho Giai đoạn 3.

---

### Bước 2.3: Thêm Bản Ghi CNAME Định Tuyến Tên Miền Về AWS ALB
Tiếp tục trong mục **DNS** -> **Records** trên Cloudflare:

1. Nhấp vào nút **Add record**:
   * **Type:** `CNAME`
   * **Name:** 
     * Nhập `@` nếu bạn muốn dùng tên miền gốc (ví dụ: `sagelms.id.vn`). Nhờ cơ chế *CNAME Flattening* của Cloudflare, hệ thống sẽ tự động phân giải an toàn về IP của ALB.
     * Hoặc nhập tên subdomain bạn muốn (ví dụ: `app`, `dev`, hoặc `lms`).
   * **Target:** Dán DNS Name của ALB:
     ```text
     sagelms-dev-alb-1733302261.ap-southeast-1.elb.amazonaws.com
     ```
   * **Proxy status:**
     * **Giai đoạn đầu thiết lập (Khuyến nghị):** Chọn **DNS only (Đám mây xám)** để toàn bộ traffic đi thẳng từ trình duyệt tới AWS ALB. Giúp dễ dàng kiểm tra xem cấu hình OpenTofu ở Giai đoạn 3 đã hoạt động chuẩn xác hay chưa.
     * **Sau khi hệ thống chạy ổn định:** Bạn có thể bật sang **Proxied (Đám mây cam)** để tận dụng mạng lưới CDN toàn cầu, chống DDoS và bảo vệ IP gốc của AWS.
   * **TTL:** Chọn `Auto`.
2. Nhấp **Save**.

---

### Bước 2.4: Cấu Hình Chế Độ SSL/TLS Trên Cloudflare (BẮT BUỘC NẾU BẬT ĐÁM MÂY CAM)
> 🚨 **CẢNH BÁO LỖI VÒNG LẶP REDIRECT (ERR_TOO_MANY_REDIRECTS):**
> Nếu bạn bật **Proxied (Đám mây màu cam)**, bạn **BẮT BUỘC** phải cấu hình chế độ mã hóa SSL/TLS trên Cloudflare là **Full (strict)**!

1. Tại menu bên trái của Cloudflare, nhấp vào **SSL/TLS** -> chọn **Overview**.
2. Tại mục **SSL/TLS encryption mode**, chọn chế độ **Full (strict)**:
   * ❌ **KHÔNG CHỌN "Flexible":** Chế độ này mã hóa từ Trình duyệt -> Cloudflare (port 443), nhưng Cloudflare lại kết nối vào AWS ALB qua cổng HTTP không mã hóa (port 80). Trong khi đó, AWS ALB ở Giai đoạn 3 đã cấu hình tự động Redirect 301 từ HTTP 80 sang HTTPS 443. Kết quả là tạo ra một vòng lặp chuyển hướng vô tận khiến trình duyệt báo lỗi **`ERR_TOO_MANY_REDIRECTS`**!
   * ✅ **CHỌN "Full (strict)":** Cloudflare sẽ kết nối an toàn với AWS ALB qua HTTPS (port 443) và xác thực chứng chỉ ACM do Amazon cấp. Toàn bộ đường truyền từ Người dùng -> Cloudflare Edge -> AWS ALB đều được mã hóa chuẩn End-to-End.

---

### Bước 2.5: Bật Các Tính Năng Bảo Mật Bổ Sung (Recommended Best Practices)
Trong Cloudflare Dashboard:
1. Vào mục **SSL/TLS** -> **Edge Certificates**:
   * **Always Use HTTPS:** Bật **ON** (Tự động chuyển toàn bộ yêu cầu `http://` sang `https://` ngay tại rìa mạng Cloudflare mà không tốn tài nguyên ALB).
   * **Minimum TLS Version:** Chọn `TLS 1.2` hoặc `TLS 1.3`.
   * **Opportunistic Encryption:** Bật **ON**.
   * **TLS 1.3:** Bật **ON**.
   * **Automatic HTTPS Rewrites:** Bật **ON** (Tự động sửa các link tài nguyên ảnh/css từ http sang https để tránh lỗi Mixed Content).
2. Vào mục **Network**:
   * **WebSockets:** Bật **ON** (Hỗ trợ các tính năng Realtime, Chat AI Tutor).
   * **gRPC:** Bật **ON**.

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
- [x] Truy cập `http://sagelms.id.vn` tự động chuyển hướng sang `https://sagelms.id.vn` (HTTP 301).
- [x] Trình duyệt hiển thị biểu tượng **Ổ khóa bảo mật** hợp lệ từ Amazon Trust Services mà không bị cảnh báo "Not Secure".
- [x] Đăng nhập và trải nghiệm chức năng mượt mà trên tên miền chính thức.
- [x] Tab **Actions** trên kho GitHub hiển thị workflow chạy màu xanh lá cây (**Success**).


---

# TỔNG KẾT
Khi hoàn thành toàn bộ các bước trong tài liệu này, bạn đã chính thức làm chủ một nền tảng học tập trực tuyến Microservices hoàn chỉnh, bảo mật cấp doanh nghiệp, tự động hóa 100% trên nền tảng điện toán đám mây hàng đầu thế giới (AWS).
