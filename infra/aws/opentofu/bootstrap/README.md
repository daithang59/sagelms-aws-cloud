# OpenTofu Bootstrap for SageLMS AWS

Khởi tạo các tài nguyên lưu trữ trạng thái từ xa (remote state) cho OpenTofu:
- **S3 Bucket:** Lưu trữ file `terraform.tfstate`, kích hoạt versioning, mã hóa mặc định `AES256`, và kích hoạt Block Public Access.
- **DynamoDB Table:** Quản lý state lock (`LockID`), tránh race condition khi nhiều pipeline hoặc dev cùng chạy.

## Cách chạy (Chỉ chạy 1 lần khi bootstrap)

```bash
cd infra/aws/opentofu/bootstrap
tofu init
tofu plan
tofu apply
```

Sau khi apply thành công, sao chép giá trị `s3_bucket_name` vào `backend.tf` trong thư mục `infra/aws/opentofu/envs/dev/`.
