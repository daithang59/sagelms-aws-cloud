# 🛠 docs/runbooks — Hướng Dẫn Vận Hành & Xử Lý Sự Cố (Runbooks)

Thư mục chứa các tài liệu hướng dẫn từng bước để phục vụ phát triển, vận hành, kiểm thử và xử lý sự cố trong hệ thống **SageLMS**:

## 1. Vận hành Cục bộ & Công cụ Phát triển
- [`local-dev.md`](./local-dev.md): Hướng dẫn khắc phục sự cố và chạy thử nghiệm môi trường local.
- [`sonarqube-local.md`](./sonarqube-local.md): Hướng dẫn phân tích chất lượng mã nguồn bằng SonarQube.
- [`self-hosted-github-runner.md`](./self-hosted-github-runner.md): Hướng dẫn thiết lập và cấu hình GitHub Actions Runner.
- [`rollback.md`](./rollback.md): Quy trình rollback khi triển khai gặp sự cố.
- [`secret-manager-values-guide.md`](./secret-manager-values-guide.md): Cẩm nang quản lý giá trị Secret trong AWS Secrets Manager.

## 2. Vận hành AWS Cloud Platform (Official Guides)
Toàn bộ cẩm nang vận hành trên hạ tầng AWS được quản lý chính thức tại thư mục [`docs/aws/`](../aws/):
- **[Chiến lược Tối ưu Chi phí & Resource Scheduling](../aws/COST_OPTIMIZATION_AND_RESOURCE_SCHEDULING.md)**: Hướng dẫn sử dụng Sleep Mode & Start Mode (`manage-cost.ps1`).
- **[Cẩm nang Triển khai & Hướng dẫn Console](../aws/DEPLOYMENT_CHRONICLE_AND_CONSOLE_GUIDE.md)**: Hướng dẫn chi tiết kiểm tra 9 microservices trên ECS Fargate, ALB, RDS và CloudWatch.
- **[Kế hoạch Triển khai Production Phase 2](../aws/PHASE_2_PRODUCTION_PLAN.md)**: Cấu hình tên miền `sagelms.id.vn`, Cloudflare DNS, AWS ACM và CI/CD OIDC.
- **[Nhật ký Kỹ thuật & Bài học Kinh nghiệm](../aws/ENGINEERING_CHRONICLE_LESSONS_LEARNED.md)**: Tổng hợp các thách thức kỹ thuật và giải pháp xử lý thực tế.
