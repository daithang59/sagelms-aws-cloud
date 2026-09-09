# Runbook: Deployment Rollback trên Amazon ECS

## 1. Triệu chứng sự cố
- Bản release mới triển khai gặp lỗi: Task liên tục exit với mã lỗi khác 0 (CrashLoop).
- ALB health check báo `Unhealthy` hoặc tỷ lệ 5XX tăng đột biến trên CloudWatch Dashboard.
- Cần khôi phục khẩn cấp về phiên bản hoạt động ổn định gần nhất.

---

## 2. Các bước xử lý Rollback khẩn cấp

### Cách 1: Sử dụng AWS CLI để quay về Task Definition Revision trước đó

```bash
# 1. Xác định revision trước đó của Task Definition (ví dụ: revision 4 khi revision 5 bị lỗi)
aws ecs list-task-definitions --family-prefix gateway --sort DESC --region ap-southeast-1

# 2. Cập nhật ECS Service trỏ về Task Definition revision cũ
aws ecs update-service \
  --cluster sagelms-dev-ecs \
  --service gateway \
  --task-definition gateway:4 \
  --force-new-deployment \
  --region ap-southeast-1

# 3. Theo dõi trạng thái triển khai rollback
aws ecs wait services-stable \
  --cluster sagelms-dev-ecs \
  --services gateway \
  --region ap-southeast-1
```

### Cách 2: Sử dụng GitHub Actions Workflow Dispatch
1. Mở GitHub Repository `daithang59/sagelms-aws-cloud`.
2. Chọn tab **Actions** → Workflow **CD - Build Scan Push Deploy to ECS**.
3. Chọn **Run workflow** trên commit SHA trước đó.

---

## 3. Xác minh sau Rollback
- Kiểm tra trạng thái target trên ALB:
  ```bash
  ./scripts/aws/smoke-test.sh <ALB_DNS_NAME>
  ```
- Kiểm tra logs của service trên CloudWatch Logs để xác nhận không còn lỗi lặp lại.
