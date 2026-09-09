# SageLMS AWS Architecture Overview

## 1. Tổng quan Kiến trúc

SageLMS là nền tảng quản lý học tập (LMS) microservices được thiết kế chạy hoàn toàn trên AWS Managed Services, đảm bảo tính mở rộng, bảo mật cao, cô lập mạng chặt chẽ và không sử dụng long-lived credentials.

```text
                                Internet
                                   |
                             HTTPS / HTTP :80
                                   |
                       Application Load Balancer
                       /                       \
                      /                         \
           /healthz, /*                    /api/v1/*
                    |                           |
                    v                           v
              Web Service                Gateway Service
              (React/Nginx)           (Spring Cloud Gateway)
                                                |
                                      ECS Service Connect
                                                |
            +----------------+------------------+------------------+
            |                |                  |                  |
       Auth Service    Course Service    Content Service    Progress Service
          :8081            :8082              :8083              :8084
            |                |                  |                  |
      Assessment Svc   Challenge Svc      AI Tutor Svc      Worker (Optional)
          :8085            :8086              :8087
```

---

## 2. Phân vùng mạng (VPC Subnet Layout)

Toàn bộ tài nguyên được triển khai trong VPC `10.20.0.0/16` trải dài trên 2 Availability Zones (`ap-southeast-1a`, `ap-southeast-1b`):

| Phân vùng (Tier) | Subnet AZ A | Subnet AZ B | Định tuyến (Route Table) | Mục đích |
|---|---|---|---|---|
| **Public Subnets** | `10.20.1.0/24` | `10.20.2.0/24` | `0.0.0.0/0` → Internet Gateway | Đặt Application Load Balancer và NAT Gateway |
| **Private App Subnets** | `10.20.11.0/24` | `10.20.12.0/24` | `0.0.0.0/0` → NAT Gateway | Đặt ECS Fargate tasks của 9 microservices |
| **Private Data Subnets** | `10.20.21.0/24` | `10.20.22.0/24` | Cô lập (Isolated - Không có Internet Route) | Đặt RDS PostgreSQL 16 và ElastiCache Redis |

---

## 3. Security Groups Defense-in-Depth

Mô hình Security Group phân cấp dựa trên tham chiếu (Security Group Reference):

```text
[Internet 0.0.0.0/0]
         │
         ▼ (Port 80 / 443)
┌──────────────────────┐
│    ALB Security SG   │
└──────────────────────┘
         │
         ▼ (Port 80 & 8080 ONLY from ALB SG)
┌──────────────────────┐
│   ECS Tasks SG       │ ◄─── (East-West traffic ports 8080-8087 between tasks)
└──────────────────────┘
    │              │
    │ (Port 5432)  │ (Port 6379)
    │ ONLY from    │ ONLY from
    │ ECS SG       │ ECS SG
    ▼              ▼
┌──────────────┐ ┌──────────────────┐
│  RDS SG      │ │ ElastiCache SG   │
└──────────────┘ └──────────────────┘
```

- **Negative Security:** Internet hoàn toàn không thể gửi packet trực tiếp tới ECS tasks, RDS hay ElastiCache.
