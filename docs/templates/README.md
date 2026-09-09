# 📄 docs/templates — Tài liệu mẫu

## Mục đích

Chứa các **template** giúp team tạo tài liệu mới một cách thống nhất.

## Nội dung hiện tại

```
templates/
├── service-readme-template.md    ← Template README cho service mới
└── latex-report-plan-devsecops-sagelms.md ← Khung kế hoạch báo cáo LaTeX cho đồ án DevSecOps
```

### `service-readme-template.md`

Template chuẩn để viết README.md khi tạo microservice mới. Bao gồm các section:
- Mục đích
- Chức năng chính
- Tech Stack
- Port
- Database Schema
- API Endpoints
- Cách chạy local
- Cách chạy tests
- Owner

### `latex-report-plan-devsecops-sagelms.md`

Khung lập báo cáo LaTeX cho đồ án SageLMS DevSecOps Pipeline. Bao gồm cấu trúc thư mục LaTeX,
bố cục chương, danh sách hình/bảng, mapping evidence từ repo và thứ tự viết báo cáo.

## Cách sử dụng

Khi tạo service mới:
1. Copy `service-readme-template.md` vào `services/<new-service>/README.md`
2. Thay thế placeholder bằng thông tin thực tế
3. Commit cùng với code service
