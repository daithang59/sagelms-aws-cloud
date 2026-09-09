# SageLMS IAM & Security Model

## 1. Nguyên tắc cốt lõi
1. **Không sử dụng Long-Lived Credentials:** Loại bỏ hoàn toàn `AWS_ACCESS_KEY_ID` và `AWS_SECRET_ACCESS_KEY` tĩnh trong GitHub Secrets và application configs.
2. **Least Privilege (Đặc quyền tối thiểu):** Tách bạch rõ ràng quyền hạn giữa nền tảng ECS (Platform) và mã nguồn ứng dụng (Application Workload).
3. **Mã hóa dữ liệu tại chỗ (Encryption at Rest):** Sử dụng AWS KMS Customer Managed Key (CMK) có cơ chế auto key rotation.

---

## 2. GitHub Actions OIDC Integration

Thay vì tạo IAM User với access key lưu trong GitHub Secrets, pipeline CI/CD sử dụng **OpenID Connect (OIDC)**:

```text
GitHub Actions Runner
       │ (1) Request OIDC JWT Token
       ▼
GitHub Token Service (token.actions.githubusercontent.com)
       │ (2) OIDC Token
       ▼
AWS STS (AssumeRoleWithWebIdentity)
       │ (3) Temporary Credentials (valid for 1 hour)
       ▼
Assume IAM Role: sagelms-dev-github-deploy-role
```

**Trust Policy:**
Chỉ cho phép repo `daithang59/sagelms-aws-cloud` assume role. Bất kỳ repo nào khác đều bị từ chối truy cập.

---

## 3. Phân biệt ECS Task Execution Role vs ECS Task Role

| Tiêu chí | Task Execution Role | Task Role |
|---|---|---|
| **Chủ thể sử dụng** | **ECS Agent / Fargate Platform** | **Mã ứng dụng (Java / Python) bên trong container** |
| **Thời điểm dùng** | Lúc khởi động container (Task Startup) | Trong suốt vòng đời ứng dụng khi đang chạy (Runtime) |
| **Quyền hạn được cấp** | - Kéo image từ Amazon ECR<br>- Đẩy log ra CloudWatch Logs<br>- Đọc secret từ AWS Secrets Manager<br>- Giải mã KMS key | - Content Service: Đọc/ghi tài liệu vào bucket S3 và mã hóa KMS<br>- Các service khác: Không cấp quyền AWS API nào nếu không cần |

---

## 4. Kiểm chứng Least Privilege (Negative Test)

- **Content Service Task Role:** Được cấp quyền `s3:PutObject`, `s3:GetObject` tới bucket `sagelms-dev-materials-*`.
- **Auth / Course / Gateway Task Roles:** Dùng `ecs_default_task_role`, hoàn toàn không có quyền gọi S3 API. Nếu ứng dụng cố ý gọi S3, AWS sẽ trả về `AccessDenied` (403 Forbidden).
