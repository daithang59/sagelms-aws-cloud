# AWS Automation & Verification Scripts

Thư mục chứa các script hỗ trợ quản lý, kiểm thử và verify hạ tầng AWS cho SageLMS.

## Danh sách scripts dự kiến

- `smoke-test.sh`: Kiểm tra health checks và các API endpoints thông qua ALB / Custom Domain.
- `verify-ecs.sh`: Kiểm tra trạng thái running của 9 ECS Fargate services và Service Connect aliases.
- `verify-rds.sh`: Kiểm tra kết nối cơ sở dữ liệu và extension pgvector.
- `verify-s3.sh`: Kiểm tra phân quyền truy cập S3 và mã hóa SSE-KMS.
- `cleanup-check.sh`: Rà soát các tài nguyên AWS còn sót lại sau khi destroy để kiểm soát chi phí.
