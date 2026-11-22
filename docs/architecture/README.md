# 📁 docs/architecture — Kiến trúc hệ thống

## Mục đích

Chứa tài liệu **kiến trúc tổng quan** và các **diagram** mô tả hệ thống SageLMS.

## Nội dung hiện tại

```
architecture/
└── overview.md    ← Tổng quan kiến trúc microservices
```

### `overview.md`

Bao gồm:
- **Component Diagram**: Mối quan hệ giữa các services
- **Tech Stack Summary**: Công nghệ sử dụng ở từng layer
- **Request Flow**: Luồng xử lý request từ client → gateway → services
- **Nguyên tắc thiết kế**: Schema-per-service, API-first, Correlation ID, ...

## Bộ sơ đồ kiến trúc AWS (`.drawio` + Vector `.svg`)

Toàn bộ 7 sơ đồ sau được sinh bằng `drawio-ai-kit` (validate `ok: true`, 0 errors/warnings/advice) từ mã nguồn & OpenTofu IaC của SageLMS, lưu script nguồn tại `scripts/` và bản render Vector `.svg` tại `svg/`:

1. `01-aws-vpc-3tier-hybrid-egress.drawio` / `svg/01-aws-vpc-3tier-hybrid-egress.svg` — VPC 3-Tier (`10.20.0.0/16`, 2 AZ) & Hybrid Egress (4 Interface VPC Endpoints + S3 Gateway Endpoint + NAT).
2. `02-e2e-content-upload-gateway-chain.drawio` / `svg/02-e2e-content-upload-gateway-chain.svg` — Giải phẫu End-to-End `POST /api/v1/content/files` & chuỗi 6 filter Spring Cloud Gateway + Redis + S3/KMS.
3. `03-iam-oidc-secrets-boundary.drawio` / `svg/03-iam-oidc-secrets-boundary.svg` — Tách bạch 4 IAM Role (GitHub OIDC Deploy, ECS Execution, Content Task S3/KMS, Default Task).
4. `04-devsecops-cicd-opentofu-pipeline.drawio` / `svg/04-devsecops-cicd-opentofu-pipeline.svg` — Luồng DevSecOps CI/CD (`ci-pr.yml`, `infra-plan-aws.yml`, `cd-aws.yml`, `post-deploy-aws.yml`) & vòng đời OpenTofu.
5. `05-troubleshooting-triage-decision-map.drawio` / `svg/05-troubleshooting-triage-decision-map.svg` — Bản đồ Triage Đa tầng cho 8 ca Mock Troubleshooting.
6. `06-production-target-blueprint.drawio` / `svg/06-production-target-blueprint.svg` — Bản thiết kế Production Readiness (CloudFront + WAF, Multi-AZ NAT/RDS/Redis, Immutable `@sha256` + Circuit Breaker, OTel/FinOps).
7. `07-fargate-capacity-jvm-internals.drawio` / `svg/07-fargate-capacity-jvm-internals.svg` — Fargate `awsvpc` ENI Capacity Math (`/24` = 251 IP), chia sẻ `512 MiB` JVM + Envoy sidecar & Exit 137/143.

Render lại toàn bộ SVG và xuất PDF Cẩm nang Phỏng vấn:

```powershell
node scripts/render-diagrams-svg.mjs
node scripts/export-interview-guide-pdf.mjs
```

## Dự kiến bổ sung

```
architecture/
├── overview.md           ← ✅ Hiện có
├── data-model.md         ← ERD / Database schema chi tiết
├── sequences/            ← Sequence diagrams cho các flow quan trọng
│   ├── login-flow.md
│   ├── create-course.md
│   └── rag-pipeline.md
└── deployment.md         ← Kiến trúc deployment (Docker/K8s)
```
