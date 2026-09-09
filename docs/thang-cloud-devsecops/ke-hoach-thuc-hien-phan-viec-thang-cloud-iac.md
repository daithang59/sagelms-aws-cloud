# Kế hoạch + Quy trình + Hướng dẫn thực hiện phần việc của Thắng

**Dự án:** SageLMS - CI/CD DevSecOps Pipeline  
**Người thực hiện:** Huỳnh Lê Đại Thắng - Leader / Cloud & IaC Owner  
**Nhóm:** Nhóm A - Platform & Runtime  
**Phạm vi chính:** GCP, GKE Standard, OpenTofu bootstrap module, VPC/Subnet, IAM, Workload Identity, Secret Manager, Cloud Storage, CloudNativePG backup foundation, Memorystore Redis, namespace nền, outputs bàn giao cho các thành viên khác.  
**Môi trường mục tiêu:** Shared Cloud DevSecOps Environment trên GCP/GKE.  
**Mục tiêu tích hợp đầu tiên:** `auth-service` chạy end-to-end từ CI/CD artifact đến GKE runtime.

---


## 0. BẢN CHỐT CHÍNH THỨC TRƯỚC KHI TRIỂN KHAI

> Đây là phần chốt cấu hình cuối cùng cho phần việc Cloud/IaC của Thắng. Khi triển khai OpenTofu, GKE, CloudNativePG foundation, Redis, IAM, Secret Manager và tài liệu handoff, ưu tiên bám theo bảng này.

Phần kế hoạch này đã được cập nhật theo các quyết định cuối cùng của Thắng trước khi triển khai. Các cấu hình dưới đây là baseline chính thức để viết OpenTofu module, tài liệu handoff và outputs cho các thành viên khác.

| Hạng mục | Quyết định đã chốt |
|---|---|
| GCP project name | `SageLMS` |
| GCP project ID | `sagelms` |
| GCP project number | `384858175117` |
| Environment | `devsecops` |
| Naming prefix | `sagelms-devsecops` |
| Region | `asia-southeast1` |
| Zones | `asia-southeast1-a`, `asia-southeast1-b`, `asia-southeast1-c` |
| IaC bootstrap | Dùng **bootstrap module** cho remote state và nền IaC ban đầu |
| Kubernetes | **GKE Standard regional cluster** |
| Database | **CloudNativePG trên GKE + PostgreSQL 16 + pgvector** |
| Database backup | **Google Cloud Storage + base backup + WAL archive** |
| Redis | **Memorystore Redis Standard HA** |
| Network | Custom VPC, private nodes, Cloud NAT, Private Service Access |
| Secrets | Google Secret Manager + External Secrets Operator |
| GitOps | FluxCD |
| Registry | Harbor là registry chính, không duy trì registry fallback riêng |

Cấu hình ưu tiên của kế hoạch này là **cloud-native và kiểm soát chi phí tốt hơn**. Database baseline chuyển từ Cloud SQL sang CloudNativePG chạy trong GKE, cấu hình ban đầu 1 instance tiết kiệm nhưng bắt buộc có backup/WAL archive ra GCS. Cloud SQL không còn nằm trong baseline chính thức; Memorystore Redis vẫn giữ làm managed cache/queue cho môi trường `devsecops`.

**Cập nhật sau quyết định CloudNativePG:** bản kế hoạch này đã được chỉnh để loại Cloud SQL khỏi baseline, bổ sung GCS bucket backup/WAL, Google Service Account cho CloudNativePG backup, Workload Identity cho `sagelms-data`, namespace `cnpg-system`/`sagelms-data`, secret contract cho endpoint nội bộ `sagelms-postgres-rw`, Redis AUTH, GitHub Workload Identity Federation, control plane access của GKE, state bucket tách khỏi storage module, và `.gitignore` có rule chặn `*.tfvars`.

**Cập nhật trạng thái triển khai 2026-05-18:** Cloud SQL cũ đã xóa vì cloud chưa có dữ liệu cần migrate. GKE node pool đã khôi phục bằng OpenTofu, CloudNativePG runtime tối thiểu đã chạy trên GKE, cluster `sagelms-data/sagelms-postgres` đang `Ready=True`, service RW là `sagelms-postgres-rw.sagelms-data.svc.cluster.local:5432`, WAL archive ra GCS đã thành công và manual backup đầu tiên `20260518T144145` đã hoàn tất. Việc còn lại trước khi có dữ liệu thật là restore drill, app migration và chuyển runtime Helm install sang GitOps nếu nhóm yêu cầu bám FluxCD tuyệt đối.

---

## 1. Mục tiêu của phần việc

Phần việc của Thắng không phải là viết toàn bộ pipeline CI/CD, không phải build image, không phải viết Helm chart chính, cũng không phải cấu hình toàn bộ observability. Trọng tâm của Thắng là xây dựng **nền hạ tầng cloud có thể dùng được, có thể kiểm soát được, có thể tích hợp được** cho các thành viên còn lại.

Nói ngắn gọn, sau khi hoàn thành phần việc của Thắng, nhóm phải có:

1. Một GCP project đã được chuẩn hóa về region, naming convention và API cần thiết.
2. Một cấu trúc OpenTofu rõ ràng, có module, có environment `devsecops`.
3. Remote state bằng GCS bucket, không dùng local state lâu dài.
4. Một VPC/Subnet riêng cho môi trường DevSecOps.
5. Một GKE cluster được tạo bằng OpenTofu.
6. Workload Identity được bật để workload trong Kubernetes có thể dùng Google Service Account an toàn.
7. Service accounts tối thiểu cho GitHub Actions, External Secrets Operator, FluxCD và app runtime.
8. Secret Manager skeleton cho các secret chính, không lưu secret plaintext trong Git.
9. Cloud Storage bucket cần thiết cho state, artifact phụ, object storage hoặc demo.
10. CloudNativePG backup foundation và Memorystore Redis được thiết kế, bật bằng OpenTofu/GitOps đúng ranh giới trách nhiệm.
11. Namespace nền để Member 3 triển khai FluxCD, ESO, Kyverno, observability và workload app.
12. File `outputs.md` để Member 1, Member 2, Member 3 lấy thông tin tích hợp.
13. Tài liệu hướng dẫn `init`, `plan`, `apply`, `destroy`, troubleshooting và handoff.

---

## 2. Bối cảnh và giới hạn phạm vi

### 2.1. Bối cảnh hiện tại

Dự án SageLMS là hệ thống LMS microservices tích hợp AI Tutor theo mô hình RAG. Stack ứng dụng hiện tại gồm React frontend, Spring Boot core services, FastAPI AI Tutor, PostgreSQL + pgvector, Redis, Docker Compose local và Kubernetes staging/demo.

Các tài liệu cũ có nhắc AWS/EKS/Terraform. Tuy nhiên, theo bản phân công DevSecOps mới nhất, phần triển khai cloud cho pipeline này đã được chốt theo hướng:

- Cloud: **GCP**
- Kubernetes: **GKE**
- IaC: **OpenTofu**
- Secret store: **Google Secret Manager**
- GitOps runtime: **FluxCD**
- Registry target: **Harbor**
- Runtime service đầu tiên: **auth-service**

Vì vậy, khi có mâu thuẫn giữa tài liệu cũ và bản phân công mới, ưu tiên thực hiện theo bản phân công mới: **GCP/GKE/OpenTofu**.

### 2.2. Phạm vi Thắng làm chính

| Mảng | Trách nhiệm của Thắng |
|---|---|
| GCP baseline | Chốt project, region, naming, enable APIs |
| OpenTofu | Thiết kế cấu trúc `infra/opentofu`, module, environment |
| Remote state | Tạo GCS bucket cho state, bật versioning, phân quyền |
| Network | Tạo VPC, subnet, secondary ranges cho GKE pods/services |
| GKE | Tạo GKE Standard regional cluster và node pool chính |
| IAM | Tạo Google service accounts, IAM bindings tối thiểu |
| Workload Identity | Mapping Kubernetes service account với Google service account |
| Secret Manager | Tạo secret skeleton, IAM cho ESO đọc secret |
| Cloud Storage | Tạo bucket cần thiết cho demo/object storage/artifact phụ |
| CloudNativePG/Redis foundation | Tạo GCS backup bucket, IAM, Workload Identity cho CloudNativePG; triển khai Memorystore Redis bằng OpenTofu |
| Namespace nền | Tạo/định nghĩa `sagelms-devsecops`, `platform-system`, `cnpg-system`, `sagelms-data`, `harbor`, `monitoring` |
| Infra outputs | Bàn giao cluster name, region, service account emails, secret names, kubeconfig guide |
| Docs | Viết `README.md`, `outputs.md`, `cloud-foundation.md`, `iam-workload-identity.md` |

### 2.3. Phạm vi Thắng không làm chính

| Mảng | Owner chính | Thắng cần phối hợp ở mức nào |
|---|---|---|
| GitHub Actions PR/build/deploy workflow | Member 1 | Cấp thông tin GCP project, service account, Workload Identity, cluster |
| Dockerfile, Harbor, Trivy image scan, SBOM, Cosign | Member 2 | Cấp namespace, pull secret convention, runtime constraints |
| Helm chart, Kustomize, FluxCD, ESO, Kyverno runtime policy | Member 3 | Cấp GKE, namespace, IAM cho ESO/FluxCD, review PR runtime |
| Observability stack | Member 3 | Cấp namespace `monitoring`, resource constraints, review basic setup |

---

## 3. Definition of Done cho phần của Thắng

Phần việc của Thắng được xem là hoàn thành khi đạt toàn bộ checklist sau:

```text
[ ] Có branch riêng cho phần infra, ví dụ: feat/cloud-foundation-gcp
[ ] infra/opentofu có cấu trúc rõ ràng, tách env và modules
[ ] tofu fmt chạy pass
[ ] tofu validate chạy pass
[ ] tofu plan chạy được cho env devsecops
[ ] Checkov scan không còn lỗi Critical/High chưa giải thích
[ ] Remote state dùng GCS bucket, có versioning, không commit state vào Git
[ ] Có VPC/Subnet riêng cho môi trường DevSecOps
[ ] Có secondary IP ranges cho GKE pods/services
[ ] Có GKE cluster tạo bằng OpenTofu
[ ] Workload Identity được bật trên GKE
[ ] Có service accounts cho GitHub Actions, ESO, FluxCD và app runtime
[ ] Có IAM binding tối thiểu cho từng service account
[ ] Có Secret Manager skeleton cho các secret chính
[ ] ESO service account có quyền đọc secret cần thiết
[ ] Có Cloud Storage bucket cần thiết
[ ] Có GCS bucket backup/WAL cho CloudNativePG, bật versioning/lifecycle và không public
[ ] Có Google Service Account và Workload Identity binding cho CloudNativePG ghi/đọc backup trên GCS
[ ] Có Memorystore Redis Standard HA được tạo bằng OpenTofu, private IP
[ ] Có namespace convention: sagelms-devsecops, platform-system, cnpg-system, sagelms-data, harbor, monitoring
[ ] Có outputs để Member 1, Member 2, Member 3 tích hợp
[ ] Có README hướng dẫn init, plan, apply, destroy
[ ] Có docs/cloud-foundation.md
[ ] Có docs/iam-workload-identity.md
[ ] Có evidence để demo: plan output, apply output, kubectl get nodes/ns, Checkov report
```

---

## 4. Convention và cấu hình đã chốt trước khi code

Phần này là baseline chính thức. Khi viết OpenTofu, tài liệu `outputs.md`, hoặc bàn giao cho Member 1/2/3, Thắng ưu tiên theo cấu hình này thay vì các đề xuất tiết kiệm hoặc optional trước đó.

### 4.1. Cloud convention

| Hạng mục | Giá trị chốt |
|---|---|
| Project name | `SageLMS` |
| Project ID | `sagelms` |
| Project number | `384858175117` |
| Environment | `devsecops` |
| Region | `asia-southeast1` |
| Zones | `asia-southeast1-a`, `asia-southeast1-b`, `asia-southeast1-c` |
| Resource prefix | `sagelms-devsecops` |
| Owner label | `owner=thang` |
| Project label | `project=sagelms` |
| Environment label | `env=devsecops` |
| Managed by label | `managed_by=opentofu` |

Quy tắc đặt tên:

```text
sagelms-devsecops-<resource>
```

Ví dụ:

```text
sagelms-devsecops-vpc
sagelms-devsecops-subnet
sagelms-devsecops-gke
sagelms-devsecops-main-pool
sagelms-devsecops-postgres
sagelms-devsecops-redis
sagelms-devsecops-tofu-state
```

### 4.2. Network convention

| Hạng mục | Giá trị chốt |
|---|---|
| VPC | `sagelms-devsecops-vpc` |
| Subnet | `sagelms-devsecops-subnet` |
| Primary subnet CIDR | `10.10.0.0/20` |
| GKE Pods secondary range | `10.20.0.0/16` |
| GKE Services secondary range | `10.30.0.0/20` |
| Private Google Access | Enabled |
| Cloud NAT | Enabled |
| Private Service Access | Enabled cho Memorystore/Google managed services cần PSA |
| PostgreSQL connection | Internal Kubernetes service `sagelms-postgres-rw.sagelms-data.svc.cluster.local` |
| Redis connection | Private IP |
| GKE nodes | Private nodes |

Quy tắc:

```text
[ ] Không dùng default VPC cho môi trường DevSecOps
[ ] PostgreSQL không expose ra ngoài cluster; app dùng service nội bộ của CloudNativePG
[ ] Redis không expose public IP
[ ] GKE node dùng private nodes để giảm bề mặt tấn công
[ ] Cloud NAT dùng cho private nodes cần egress internet
[ ] Private Service Access dùng cho Memorystore và Google managed services nếu cần
```

### 4.3. GKE Standard convention

| Hạng mục | Giá trị chốt |
|---|---|
| Cluster name | `sagelms-devsecops-gke` |
| Cluster mode | GKE Standard |
| Cluster type | Regional |
| Region | `asia-southeast1` |
| Node locations | `asia-southeast1-a`, `asia-southeast1-b`, `asia-southeast1-c` |
| Release channel | `regular` |
| Network mode | VPC-native |
| Private nodes | Enabled |
| Workload Identity | Enabled |
| Logging | Enabled |
| Monitoring | Enabled |
| Node image | `COS_CONTAINERD` |

Node pool chính:

| Hạng mục | Giá trị chốt |
|---|---|
| Node pool name | `sagelms-devsecops-main-pool` |
| Machine type | `e2-standard-4` |
| Capacity per node | 4 vCPU, 16 GB RAM |
| Initial nodes | 1 node/zone, tổng 3 nodes |
| Autoscaling min | 1 node/zone |
| Autoscaling max | 2 nodes/zone |
| Disk type | `pd-balanced` |
| Disk size | 50 GB |

Cấu hình này đủ ổn định để chạy Gateway, các microservices chính, AI Tutor, worker, FluxCD, ESO, Kyverno, Ingress Controller và Prometheus/Grafana basic.

### 4.4. CloudNativePG PostgreSQL convention

| Hạng mục | Giá trị chốt |
|---|---|
| Operator namespace | `cnpg-system` |
| Database namespace | `sagelms-data` |
| Cluster name | `sagelms-postgres` |
| PostgreSQL image | PostgreSQL 16 có pgvector |
| Initial instances | `1` instance để tiết kiệm chi phí đồ án |
| HA target sau này | Nâng lên `3` instances nếu đủ node/resource trước demo |
| Storage size | 10Gi-20Gi ban đầu |
| StorageClass | Dùng StorageClass thực tế của GKE; ưu tiên SSD nếu ngân sách cho phép |
| Connection | Internal service `sagelms-postgres-rw.sagelms-data.svc.cluster.local:5432` |
| Database name | `sagelms` |
| User strategy | MVP dùng `sagelms_app`; post-MVP có thể tách user từng service |
| Backup bucket | `sagelms-cnpg-backup-sagelms` |
| Backup auth | Workload Identity, không dùng JSON key dài hạn |
| Backup policy | Base backup hằng ngày, WAL archive liên tục, retention 7-30 ngày |

Database và schema:

```text
Database: sagelms
Schemas:
- auth
- course
- content
- progress
- assessment
- ai_tutor
```

DB user baseline:

```text
sagelms_app
```

Quy tắc:

```text
[ ] OpenTofu không tạo trực tiếp PostgreSQL Cluster CR
[ ] OpenTofu chỉ tạo GCS bucket, IAM, Workload Identity và outputs cho CNPG
[ ] FluxCD/Member 3 quản lý CloudNativePG operator, Barman plugin, Cluster CR, ScheduledBackup
[ ] Không expose PostgreSQL ra public internet
[ ] Không hardcode DB password trong Git hoặc tfvars
[ ] Password lưu trong Google Secret Manager
[ ] App kết nối CloudNativePG qua service nội bộ trong cluster
[ ] `vector` và `pgcrypto` được tạo bằng bootstrap SQL hoặc migration có kiểm soát
[ ] Không destroy Cloud SQL cũ nếu chưa xác nhận không còn dữ liệu cần migrate
```

### 4.5. Memorystore Redis convention

| Hạng mục | Giá trị chốt |
|---|---|
| Instance name | `sagelms-devsecops-redis` |
| Version | Redis 7 |
| Tier | `STANDARD_HA` |
| Memory size | 5 GB |
| Region | `asia-southeast1` |
| Network | `sagelms-devsecops-vpc` |
| Connection | Private IP |

Redis dùng cho:

```text
[ ] Async job queue
[ ] Job status cache
[ ] Course/progress cache optional
[ ] AI ingestion job coordination
```

### 4.6. Namespace convention

| Namespace | Mục đích | Owner chính |
|---|---|---|
| `sagelms-devsecops` | Workload chính của SageLMS | Nhóm A |
| `platform-system` | FluxCD, ESO, Kyverno hoặc platform controllers | Nhóm A / Member 3 |
| `cnpg-system` | CloudNativePG operator và Barman Cloud Plugin | Member 3 phối hợp Thắng |
| `sagelms-data` | PostgreSQL cluster `sagelms-postgres` và ScheduledBackup | Member 3 phối hợp Thắng |
| `harbor` | Harbor nếu deploy trong GKE | Member 2 phối hợp Nhóm A |
| `monitoring` | Prometheus, Grafana, Loki, Tempo, OpenTelemetry | Member 3 |

Quy tắc:

```text
[ ] Không deploy app vào namespace default
[ ] App workload chạy trong sagelms-devsecops
[ ] Platform controller chạy trong platform-system hoặc namespace riêng hợp lý
[ ] CloudNativePG operator chạy trong cnpg-system
[ ] PostgreSQL runtime chạy trong sagelms-data, không đặt chung namespace app
[ ] Observability stack chạy trong monitoring
[ ] Harbor nếu chạy trong cluster thì dùng namespace harbor
```

### 4.7. Secret naming convention

Secret trong Google Secret Manager dùng format:

```text
sagelms-devsecops-<component>-<purpose>
```

Danh sách secret baseline:

```text
sagelms-devsecops-db-host
sagelms-devsecops-db-port
sagelms-devsecops-db-name
sagelms-devsecops-cnpg-app-username
sagelms-devsecops-cnpg-app-password
sagelms-devsecops-cnpg-superuser-password
sagelms-devsecops-redis-host
sagelms-devsecops-redis-port
sagelms-devsecops-redis-password
sagelms-devsecops-jwt-secret
sagelms-devsecops-gateway-shared-secret
sagelms-devsecops-llm-api-key
sagelms-devsecops-harbor-pull-secret
sagelms-devsecops-grafana-admin-password
```

Giai đoạn MVP dùng chung DB user `sagelms_app` cho các service để giảm độ phức tạp vận hành. Nếu post-MVP cần least privilege chi tiết hơn, bổ sung secret `sagelms-devsecops-db-<service>-username/password` và tách role theo schema.

Kubernetes Secret do ESO tạo:

```text
db-auth-secret
db-course-secret
db-content-secret
db-progress-secret
db-assessment-secret
db-ai-tutor-secret
redis-secret
jwt-secret
llm-secret
harbor-pull-secret
grafana-admin-secret
```

Quy tắc bảo mật:

```text
[ ] Không commit secret value vào Git
[ ] Không ghi secret value vào Helm values plaintext
[ ] Không đưa secret value thật vào terraform.tfvars hoặc tofu.tfvars
[ ] OpenTofu chỉ tạo secret metadata hoặc IAM binding, không lưu plaintext secret vào state
[ ] ESO đọc secret từ Google Secret Manager và tạo Kubernetes Secret
[ ] GitHub Actions chỉ truy cập secret cần thiết theo branch/environment
```

### 4.8. Service account convention

| Service Account | Mục đích |
|---|---|
| `sagelms-devsecops-iac-sa` | OpenTofu apply hạ tầng, bootstrap và quản trị IaC |
| `sagelms-devsecops-github-actions-sa` | GitHub Actions chạy infra plan/apply hoặc thao tác GKE nếu cần |
| `sagelms-devsecops-eso-sa` | External Secrets Operator đọc Google Secret Manager |
| `sagelms-devsecops-flux-sa` | FluxCD hoặc GitOps controller nếu cần tích hợp GCP |
| `sagelms-devsecops-app-runtime-sa` | Workload app nếu cần gọi GCP API |

Quy tắc:

```text
[ ] Mỗi service account có mục đích riêng
[ ] Không dùng một service account chung cho mọi thứ
[ ] Không cấp Owner/Editor cho runtime service accounts
[ ] Ưu tiên quyền tối thiểu theo từng use case
[ ] Không tạo key JSON dài hạn nếu có thể dùng Workload Identity/Federation
[ ] GitHub Actions ưu tiên dùng Workload Identity Federation thay vì JSON key
```

### 4.9. Registry, GitOps, Ingress và TLS convention

| Mảng | Quyết định |
|---|---|
| Registry chính | Harbor |
| Registry dự phòng | Không dùng |
| Harbor project | `sagelms-app` |
| Image tag | Git SHA |
| Runtime image | Pin bằng digest |
| GitOps tool | FluxCD |
| GitOps path | `deploy/overlays/devsecops` |
| Deploy branch | `main` |
| Rollback | Revert GitOps commit |
| Ingress | NGINX Ingress Controller hoặc GKE Gateway, chốt khi Member 3 triển khai runtime |
| TLS | cert-manager + Let's Encrypt nếu có domain thật; nếu chưa có domain thì dùng LoadBalancer IP ở phase đầu |

Image format:

```text
<harbor-domain>/sagelms-app/<service-name>:<git-sha>
<harbor-domain>/sagelms-app/<service-name>@sha256:<digest>
```

---

## 5. Cấu trúc thư mục cần tạo

Thắng nên tạo cấu trúc sau trong repo:

```text
infra/
└── opentofu/
    ├── README.md
    ├── outputs.md
    ├── envs/
    │   └── devsecops/
    │       ├── backend.tf
    │       ├── providers.tf
    │       ├── versions.tf
    │       ├── variables.tf
    │       ├── terraform.tfvars.example
    │       ├── locals.tf
    │       ├── main.tf
    │       ├── outputs.tf
    │       └── README.md
    └── modules/
        ├── project-services/
        │   ├── main.tf
        │   ├── variables.tf
        │   └── outputs.tf
        ├── network/
        │   ├── main.tf
        │   ├── variables.tf
        │   └── outputs.tf
        ├── gke/
        │   ├── main.tf
        │   ├── variables.tf
        │   └── outputs.tf
        ├── iam/
        │   ├── main.tf
        │   ├── variables.tf
        │   └── outputs.tf
        ├── secret-manager/
        │   ├── main.tf
        │   ├── variables.tf
        │   └── outputs.tf
        ├── storage/
        │   ├── main.tf
        │   ├── variables.tf
        │   └── outputs.tf
        ├── cnpg-backup/
        │   ├── main.tf
        │   ├── variables.tf
        │   └── outputs.tf
        └── redis/
            ├── main.tf
            ├── variables.tf
            └── outputs.tf

docs/
├── cloud-foundation.md
└── iam-workload-identity.md
```

Ghi chú:

- `cnpg-backup` và `redis` là module baseline của môi trường `devsecops`; biến `enable_cnpg_backup` và `enable_managed_redis` mặc định `true`. Chỉ override `false` khi chạy local/cost-save hoặc khi gặp lỗi quota bất khả kháng, và phải ghi rõ trade-off trong PR.
- Không commit file state, không commit file chứa secret thật.
- Chỉ commit `terraform.tfvars.example`, không commit `terraform.tfvars` thật.

---

## 6. Công cụ cần chuẩn bị trên máy

### 6.1. Công cụ bắt buộc

```bash
gcloud --version
kubectl version --client
tofu version
git --version
checkov --version
```

### 6.2. Công cụ nên có thêm

```bash
helm version
kustomize version
jq --version
docker --version
```

### 6.3. Kiểm tra đăng nhập GCP

```bash
gcloud auth login
gcloud auth application-default login
gcloud config set project <GCP_PROJECT_ID>
gcloud config list
```

### 6.4. Kiểm tra quyền hiện có

```bash
gcloud projects describe <GCP_PROJECT_ID>
gcloud projects get-iam-policy <GCP_PROJECT_ID> --format=json | jq '.bindings[] | select(.role | contains("owner") or contains("editor"))'
```

Nếu không có đủ quyền tạo network, service account, GKE hoặc Secret Manager, cần xin quyền trước khi triển khai.

---

## 7. Quy trình thực hiện tổng thể

Nên triển khai theo 8 phase. Không nên vừa tạo GKE vừa tạo IAM vừa tạo secrets cùng lúc vì sẽ khó debug.

```text
Phase 0 - Chuẩn bị convention, branch, tools
Phase 1 - Bootstrap remote state
Phase 2 - Tạo OpenTofu skeleton
Phase 3 - Enable GCP APIs
Phase 4 - Tạo network foundation
Phase 5 - Tạo GKE cluster
Phase 6 - Tạo IAM, service accounts, Workload Identity
Phase 7 - Tạo Secret Manager skeleton và Cloud Storage
Phase 8 - Tạo namespace nền, outputs, docs, handoff
```

---

## 8. Phase 0 - Chuẩn bị trước khi code

### 8.1. Tạo branch

```bash
git checkout develop
git pull origin develop
git checkout -b feat/cloud-foundation-gcp
```

### 8.2. Tạo file checklist cá nhân

Tạo file tạm hoặc GitHub issue với checklist:

```text
[ ] Chốt GCP project ID
[ ] Chốt region
[ ] Xác nhận GKE Standard regional cluster theo baseline đã chốt
[ ] Xác nhận CloudNativePG + GCS backup/WAL và Memorystore Redis managed theo baseline đã chốt
[ ] Chốt namespace convention
[ ] Chốt secret naming convention
[ ] Chốt service account names
[ ] Chốt ai cần quyền gì để tích hợp
```

### 8.3. Quyết định GKE đã chốt

Dự án sử dụng **GKE Standard regional cluster**, không dùng Autopilot. Lý do:

```text
[ ] Có quyền kiểm soát node pool, machine type, autoscaling và disk rõ ràng
[ ] Phù hợp để trình bày Cloud/IaC trong đồ án DevSecOps
[ ] Dễ giải thích capacity planning cho microservices + platform controllers
[ ] Cho phép production-like baseline ổn định hơn so với cluster demo tối thiểu
```

Cấu hình chốt:

```text
Cluster: sagelms-devsecops-gke
Type: regional
Region: asia-southeast1
Zones: asia-southeast1-a, asia-southeast1-b, asia-southeast1-c
Node pool: sagelms-devsecops-main-pool
Machine type: e2-standard-4
Initial: 1 node/zone = 3 nodes
Autoscaling: min 1, max 2 nodes/zone
Workload Identity: enabled
Private nodes: enabled
Cloud NAT: enabled
```

---

## 9. Phase 1 - Bootstrap remote state bằng GCS

### 9.1. Vì sao remote state quan trọng

OpenTofu state chứa thông tin hạ tầng đã tạo. Nếu để state local:

- Dễ mất state.
- Dễ conflict khi nhiều người cùng chạy.
- Không chuyên nghiệp khi demo DevSecOps.
- Có nguy cơ commit nhầm state vào Git.

Vì vậy, cần dùng GCS bucket làm remote state.

### 9.2. Cách bootstrap đã chốt

Dự án dùng **bootstrap module** thay vì chỉ bootstrap thủ công bằng `gcloud`. Bootstrap module chịu trách nhiệm tạo nền tối thiểu cho OpenTofu remote state và tài khoản IaC.

Bootstrap module nên tạo hoặc chuẩn hóa:

```text
[ ] Enable API tối thiểu để bootstrap state
[ ] GCS bucket cho OpenTofu remote state
[ ] Bật versioning cho state bucket
[ ] Bật uniform bucket-level access
[ ] Service account IaC: sagelms-devsecops-iac-sa
[ ] IAM tối thiểu để IaC service account đọc/ghi state
[ ] Tài liệu migrate từ local state bootstrap sang remote state nếu cần
```

Lưu ý:

```text
[ ] GCP project `sagelms` đã tồn tại, bootstrap module KHÔNG tạo project mới
[ ] Bootstrap module chỉ cấu hình project hiện có
[ ] Không để secret value trong bootstrap state
[ ] Sau bootstrap, toàn bộ module chính phải dùng backend GCS
```

### 9.3. Thông số remote state đã chốt

```text
State bucket: sagelms-devsecops-tofu-state
Location: asia-southeast1
State prefix: opentofu/devsecops
Versioning: enabled
Uniform bucket-level access: enabled
Public access: disabled
```

Nếu cần tạo nhanh bucket trước khi chạy bootstrap module, có thể dùng lệnh fallback sau rồi import/quản lý lại bằng module:

```bash
export GCP_PROJECT_ID="sagelms"
export GCP_REGION="asia-southeast1"
export STATE_BUCKET="sagelms-devsecops-tofu-state"

gcloud config set project "$GCP_PROJECT_ID"

gcloud storage buckets create "gs://$STATE_BUCKET"   --project="$GCP_PROJECT_ID"   --location="$GCP_REGION"   --uniform-bucket-level-access

gcloud storage buckets update "gs://$STATE_BUCKET"   --versioning
```

### 9.4. Backend config mẫu

File: `infra/opentofu/envs/devsecops/backend.tf`

```hcl
terraform {
  backend "gcs" {
    bucket = "sagelms-devsecops-tofu-state"
    prefix = "opentofu/devsecops"
  }
}
```

Ghi chú:

- OpenTofu vẫn dùng block `terraform` trong syntax HCL.
- Không đưa secret vào backend config.
- Bucket name phải global unique, nếu bị trùng thì thêm suffix ngắn theo project.

---

## 10. Phase 2 - Tạo OpenTofu skeleton

### 10.1. File `versions.tf`

```hcl
terraform {
  required_version = ">= 1.6.0"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 5.0"
    }
  }
}
```

### 10.2. File `providers.tf`

```hcl
provider "google" {
  project = var.project_id
  region  = var.region
}
```

### 10.3. File `variables.tf`

```hcl
variable "project_id" {
  description = "GCP project ID for SageLMS DevSecOps environment"
  type        = string
  default     = "sagelms"
}

variable "region" {
  description = "Default GCP region"
  type        = string
  default     = "asia-southeast1"
}

variable "environment" {
  description = "Environment name"
  type        = string
  default     = "devsecops"
}

variable "name_prefix" {
  description = "Naming prefix for resources"
  type        = string
  default     = "sagelms-devsecops"
}

variable "zones" {
  description = "GKE node zones"
  type        = list(string)
  default     = ["asia-southeast1-a", "asia-southeast1-b", "asia-southeast1-c"]
}

variable "enable_cnpg_backup" {
  description = "Whether to provision CloudNativePG backup bucket, IAM and Workload Identity"
  type        = bool
  default     = true
}

variable "enable_managed_redis" {
  description = "Whether to provision managed Redis"
  type        = bool
  default     = true
}
```

### 10.4. File `locals.tf`

```hcl
locals {
  labels = {
    project     = "sagelms"
    environment = var.environment
    owner       = "thang"
    managed_by  = "opentofu"
  }

  namespaces = [
    "sagelms-devsecops",
    "platform-system",
    "cnpg-system",
    "sagelms-data",
    "harbor",
    "monitoring"
  ]
}
```

### 10.5. File `main.tf` cấp environment

```hcl
module "project_services" {
  source     = "../../modules/project-services"
  project_id = var.project_id
}

module "network" {
  source      = "../../modules/network"
  project_id  = var.project_id
  region      = var.region
  name_prefix = var.name_prefix
  labels      = local.labels
}

module "iam" {
  source      = "../../modules/iam"
  project_id  = var.project_id
  name_prefix = var.name_prefix
}

module "gke" {
  source        = "../../modules/gke"
  project_id    = var.project_id
  region        = var.region
  name_prefix   = var.name_prefix
  network_name  = module.network.vpc_name
  subnet_name   = module.network.subnet_name
  pods_range    = module.network.pods_range_name
  services_range = module.network.services_range_name
  labels        = local.labels

  depends_on = [module.project_services]
}

module "secret_manager" {
  source      = "../../modules/secret-manager"
  project_id  = var.project_id
  name_prefix = var.name_prefix
  eso_service_account_email = module.iam.eso_service_account_email
}

module "storage" {
  source      = "../../modules/storage"
  project_id  = var.project_id
  region      = var.region
  name_prefix = var.name_prefix
  labels      = local.labels
}

module "cnpg_backup" {
  count = var.enable_cnpg_backup ? 1 : 0

  source             = "../../modules/cnpg-backup"
  project_id         = var.project_id
  region             = var.region
  bucket_name        = var.cnpg_backup_bucket_name
  service_account_id = var.cnpg_backup_service_account_id
  ksa_namespace      = var.cnpg_backup_ksa_namespace
  ksa_name           = var.cnpg_backup_ksa_name
  object_prefix      = var.cnpg_backup_object_prefix
  retention_days     = var.cnpg_backup_retention_days
  labels             = local.labels

  depends_on = [module.project_services]
}

module "redis" {
  source      = "../../modules/redis"
  enabled     = var.enable_managed_redis
  project_id  = var.project_id
  region      = var.region
  name_prefix = var.name_prefix
  labels      = local.labels

  network_self_link = module.network.vpc_self_link

  depends_on = [module.network]
}
```

### 10.6. Kiểm tra skeleton

```bash
cd infra/opentofu/envs/devsecops
cp terraform.tfvars.example terraform.tfvars
# Điền project_id thật vào terraform.tfvars

tofu init
tofu fmt -recursive
tofu validate
```

---

## 11. Phase 3 - Enable GCP APIs

### 11.1. Các API cần bật

Trong module `project-services`, bật các API sau cho project `sagelms`:

```text
compute.googleapis.com
container.googleapis.com
iam.googleapis.com
cloudresourcemanager.googleapis.com
serviceusage.googleapis.com
secretmanager.googleapis.com
storage.googleapis.com
redis.googleapis.com
servicenetworking.googleapis.com
iamcredentials.googleapis.com
sts.googleapis.com
logging.googleapis.com
monitoring.googleapis.com
```

### 11.2. Ý nghĩa

| API | Dùng cho |
|---|---|
| Compute Engine API | VPC, subnet, router, NAT, node infrastructure |
| Kubernetes Engine API | GKE Standard cluster |
| IAM API | Service account, IAM binding, Workload Identity |
| Cloud Resource Manager API | Project metadata/IAM policy |
| Service Usage API | Enable/disable services |
| Secret Manager API | Secret skeleton và ESO integration |
| Cloud Storage API | Remote state, materials/evidence buckets và CloudNativePG backup/WAL |
| Memorystore/Redis API | Memorystore Redis Standard HA |
| Service Networking API | Private Service Access cho Memorystore và Google managed services nếu cần |
| IAM Credentials API | GitHub Workload Identity Federation impersonate service account |
| Security Token Service API | Đổi GitHub OIDC token sang Google access token trong Workload Identity Federation |
| Cloud Logging API | GKE/app logging baseline |
| Cloud Monitoring API | GKE, CloudNativePG, Redis monitoring baseline |

### 11.3. Validation

Sau khi apply module project services:

```bash
gcloud services list --enabled --project sagelms
```

Tối thiểu phải thấy `container.googleapis.com`, `redis.googleapis.com`, `secretmanager.googleapis.com`, `storage.googleapis.com`, `iamcredentials.googleapis.com`, `sts.googleapis.com`.

---

## 12. Phase 4 - Network foundation

### 12.1. Tài nguyên cần tạo

Module `network` phải tạo nền network cho GKE private nodes, CloudNativePG pods và Memorystore Redis private IP:

```text
[ ] google_compute_network
[ ] google_compute_subnetwork
[ ] secondary range cho GKE pods
[ ] secondary range cho GKE services
[ ] private_google_access = true
[ ] Cloud Router
[ ] Cloud NAT
[ ] Private Service Access / VPC peering cho Google managed services nếu cần, đặc biệt Memorystore
[ ] IP range reserved cho private services access
[ ] Firewall rules tối thiểu nếu cần
```

### 12.2. CIDR đã chốt

```text
VPC name:        sagelms-devsecops-vpc
Subnet name:     sagelms-devsecops-subnet
Subnet region:   asia-southeast1
Subnet CIDR:     10.10.0.0/20
Pods range:      10.20.0.0/16
Services range:  10.30.0.0/20
```

### 12.3. Network rules

```text
[ ] Không dùng default VPC
[ ] Không expose PostgreSQL public IP; CloudNativePG chỉ dùng service nội bộ Kubernetes
[ ] Không expose Redis public IP
[ ] GKE node dùng private IP
[ ] Private nodes ra internet thông qua Cloud NAT
[ ] Private Google Access bật trên subnet
[ ] Private Service Access phục vụ Memorystore và Google managed services nếu cần
```

### 12.4. Outputs network cần có

```hcl
output "vpc_name" {
  value = google_compute_network.main.name
}

output "vpc_self_link" {
  value = google_compute_network.main.self_link
}

output "subnet_name" {
  value = google_compute_subnetwork.main.name
}

output "subnet_self_link" {
  value = google_compute_subnetwork.main.self_link
}

output "pods_range_name" {
  value = "pods"
}

output "services_range_name" {
  value = "services"
}

output "private_service_access_range_name" {
  value = google_compute_global_address.private_service_access.name
}

output "private_service_access_connection_id" {
  value = google_service_networking_connection.private_service_access.id
}
```

---

## 13. Phase 5 - GKE Standard regional cluster

### 13.1. Tài nguyên cần tạo

Module `gke` tạo GKE Standard regional cluster và node pool chính:

```text
[ ] GKE Standard regional cluster
[ ] VPC-native networking
[ ] Private nodes
[ ] Workload Identity enabled
[ ] Release channel regular
[ ] Logging/Monitoring enabled
[ ] Remove default node pool nếu module tự tạo custom node pool
[ ] Main node pool e2-standard-4
[ ] Autoscaling min 1, max 2 nodes/zone
[ ] Node disk pd-balanced 50 GB
```

### 13.2. Cấu hình GKE đã chốt

```text
Cluster name:        sagelms-devsecops-gke
Cluster type:        regional
Region:              asia-southeast1
Node locations:      asia-southeast1-a, asia-southeast1-b, asia-southeast1-c
Release channel:     regular
Network mode:        VPC-native
Private nodes:       enabled
Workload Identity:   enabled
Logging:             enabled
Monitoring:          enabled
```

Node pool:

```text
Node pool name:      sagelms-devsecops-main-pool
Machine type:        e2-standard-4
Initial nodes:       1 node/zone, tổng 3 nodes
Autoscaling min:     1 node/zone
Autoscaling max:     2 nodes/zone
Disk type:           pd-balanced
Disk size:           50 GB
Image type:          COS_CONTAINERD
```

### 13.3. Control plane access đã chốt

GKE dùng private nodes nhưng control plane cần chính sách truy cập rõ ràng để không làm vỡ CI/CD và GitOps. Baseline chốt như sau:

```text
[ ] GKE nodes: private nodes, không có external IP
[ ] Control plane endpoint: public endpoint có master authorized networks
[ ] Authorized networks: IP của Thắng/leader, IP cố định của self-hosted runner hoặc bastion nếu có
[ ] GitHub hosted runner không được giả định có IP cố định để kubectl vào cluster
[ ] Deploy runtime ưu tiên GitOps: FluxCD trong cluster pull manifest từ Git, CI không cần kubectl trực tiếp vào control plane
[ ] Nếu cần post-deploy smoke test tự động, ưu tiên in-cluster Job hoặc self-hosted runner có IP cố định nằm trong authorized networks
```

Trade-off: phương án này ổn định cho đồ án vì vẫn dễ debug bằng `kubectl` từ IP được duyệt, nhưng không mở control plane cho toàn internet. Sau này nếu muốn hardening mạnh hơn có thể chuyển sang DNS-based/private control plane access + bastion/private runner.

### 13.4. Kiểm tra sau khi apply

```bash
gcloud container clusters get-credentials sagelms-devsecops-gke   --region asia-southeast1   --project sagelms

kubectl get nodes
kubectl get ns
kubectl cluster-info
```

Kỳ vọng:

```text
[ ] Cluster có 3 nodes ban đầu
[ ] Nodes Ready
[ ] Không có node NotReady lâu bất thường
[ ] Namespace kube-system hoạt động bình thường
[ ] Metrics/logging không báo lỗi nghiêm trọng
```

### 13.5. Tạo namespace nền

Khuyến nghị chính thức:

```text
[ ] Namespace nên được quản lý lâu dài bằng GitOps/Kustomize do Member 3 phụ trách
[ ] Thắng có thể bootstrap tạm bằng kubectl để unblock tích hợp ban đầu
[ ] Sau khi FluxCD chạy, namespace manifest nên nằm trong GitOps repo/path
```

Lệnh bootstrap nếu cần:

```bash
kubectl create namespace sagelms-devsecops --dry-run=client -o yaml | kubectl apply -f -
kubectl create namespace platform-system --dry-run=client -o yaml | kubectl apply -f -
kubectl create namespace cnpg-system --dry-run=client -o yaml | kubectl apply -f -
kubectl create namespace sagelms-data --dry-run=client -o yaml | kubectl apply -f -
kubectl create namespace harbor --dry-run=client -o yaml | kubectl apply -f -
kubectl create namespace monitoring --dry-run=client -o yaml | kubectl apply -f -

kubectl get ns
```

---

## 14. Phase 6 - IAM và Workload Identity

### 14.1. Service accounts cần tạo

| Service account | Mục đích | Quyền tối thiểu đã chốt |
|---|---|---|
| `sagelms-devsecops-iac-sa` | OpenTofu apply hạ tầng từ máy leader hoặc runner được duyệt | `roles/compute.networkAdmin`, `roles/container.admin`, `roles/iam.serviceAccountAdmin`, `roles/serviceusage.serviceUsageAdmin`, `roles/servicenetworking.networksAdmin`, `roles/redis.admin`, `roles/secretmanager.admin`, `roles/storage.admin`; sau khi ổn định có thể siết nhỏ hơn |
| `sagelms-devsecops-github-actions-sa` | GitHub Actions chạy `tofu fmt/validate/plan`, có thể apply khi được approval | Với PR plan: quyền đọc state + đọc project/network/GKE; với apply: impersonate `iac-sa` hoặc role tương đương có kiểm soát bằng GitHub Environment approval |
| `sagelms-devsecops-eso-sa` | ESO đọc secret từ Google Secret Manager | `roles/secretmanager.secretAccessor` trên các secret `sagelms-devsecops-*`, không cấp quyền ghi secret |
| `sagelms-devsecops-cnpg-sa` | CloudNativePG ghi base backup/WAL và đọc backup khi restore | `roles/storage.objectAdmin` + `roles/storage.legacyBucketReader` chỉ trên bucket `sagelms-cnpg-backup-sagelms`; liên kết bằng Workload Identity với KSA `sagelms-data/sagelms-postgres` |
| `sagelms-devsecops-flux-sa` | FluxCD nếu cần đọc GCP resource | Chưa cấp mặc định; chỉ cấp khi có use case rõ |
| `sagelms-devsecops-app-runtime-sa` | App runtime nếu service cần gọi GCP API | Chưa cấp mặc định ngoài workload identity mapping; cấp riêng theo từng service nếu cần Cloud Storage/Secret Manager/API khác |

### 14.2. Phân biệt 2 loại identity quan trọng

#### Loại 1: GitHub Actions -> GCP

Dùng cho pipeline của Member 1. Với bản baseline chính thức, **GitHub Workload Identity Federation là must-have**, không dùng service account key JSON dài hạn.

Thông tin cần chốt trong `terraform.tfvars.example`:

```text
github_owner      = "<github-org-or-username>"
github_repository = "sagelms"
deploy_branch     = "main"
wif_pool_id       = "sagelms-devsecops-github-pool"
wif_provider_id   = "github"
```

Quy tắc:

```text
[ ] PR chỉ chạy fmt/validate/plan
[ ] Apply chỉ chạy sau GitHub Environment approval
[ ] Chỉ branch main hoặc protected branch được apply
[ ] Không lưu Google service account key JSON trong GitHub Secrets
[ ] Bật thêm iamcredentials.googleapis.com và sts.googleapis.com cho WIF
```

#### Loại 2: Kubernetes Service Account -> Google Service Account

Dùng cho ESO, CloudNativePG backup, FluxCD hoặc app runtime. Ví dụ:

```text
KSA: platform-system/external-secrets
GSA: sagelms-devsecops-eso-sa@sagelms.iam.gserviceaccount.com
```

ESO dùng Kubernetes Service Account, sau đó thông qua Workload Identity để đọc Google Secret Manager bằng Google Service Account.

### 14.3. Mapping Workload Identity cho ESO và CloudNativePG backup

Member 3 sẽ deploy ESO và CloudNativePG manifests, nhưng Thắng cần chuẩn bị IAM binding.

Thông tin cần chốt với Member 3 cho ESO:

```text
ESO namespace: platform-system
ESO Kubernetes service account: external-secrets
Google service account: sagelms-devsecops-eso
```

Thông tin cần chốt với Member 3 cho CloudNativePG backup:

```text
CNPG namespace: sagelms-data
CNPG Kubernetes service account: sagelms-postgres
Google service account: sagelms-devsecops-cnpg-sa
Backup bucket: sagelms-cnpg-backup-sagelms
```

IAM member format thường có dạng:

```text
serviceAccount:<PROJECT_ID>.svc.id.goog[platform-system/external-secrets]
```

### 14.4. IAM outputs cần bàn giao

```text
GitHub Actions GSA email
ESO GSA email
CloudNativePG backup GSA email
FluxCD GSA email
App runtime GSA email
Workload Identity namespace format
KSA names cần dùng
IAM roles đã cấp
Các quyền chưa cấp và lý do
```

---

## 15. Phase 7 - Secret Manager skeleton

### 15.1. Secret skeleton cần tạo

Vì đã chốt dùng CloudNativePG với user ứng dụng chung ở giai đoạn MVP và Memorystore Redis managed, secret skeleton phải đủ cho cả database, backup/restore và app runtime.

```text
sagelms-devsecops-db-host
sagelms-devsecops-db-port
sagelms-devsecops-db-name
sagelms-devsecops-cnpg-app-username
sagelms-devsecops-cnpg-app-password
sagelms-devsecops-cnpg-superuser-password
sagelms-devsecops-redis-host
sagelms-devsecops-redis-port
sagelms-devsecops-redis-password
sagelms-devsecops-jwt-secret
sagelms-devsecops-gateway-shared-secret
sagelms-devsecops-llm-api-key
sagelms-devsecops-harbor-pull-secret
sagelms-devsecops-grafana-admin-password
```

### 15.2. Cách đưa secret value thật

Không đưa value thật vào `terraform.tfvars`. OpenTofu chỉ nên tạo secret metadata và IAM binding. Secret value thật nhập thủ công hoặc bằng quy trình riêng ngoài state.

Ví dụ:

```bash
printf '%s' '<SECRET_VALUE>' | gcloud secrets versions add sagelms-devsecops-jwt-secret --data-file=-
```

Hoặc dùng file tạm local không commit:

```bash
gcloud secrets versions add sagelms-devsecops-cnpg-app-password --data-file=./local-secret-cnpg-app-password.txt
```

Sau khi nhập xong, xóa file local nếu có.

### 15.3. IAM cho ESO đọc secret

ESO chỉ cần quyền đọc secret, không cần quyền ghi.

Khuyến nghị:

```text
[ ] GSA: sagelms-devsecops-eso-sa@sagelms.iam.gserviceaccount.com
[ ] KSA: platform-system/external-secrets
[ ] Role: roles/secretmanager.secretAccessor
[ ] Scope: các secret prefix sagelms-devsecops-* hoặc từng secret cụ thể nếu có thời gian
[ ] Không cấp Owner/Editor cho ESO
[ ] Không cấp quyền ghi secret nếu ESO chỉ cần đọc
```

### 15.4. Handoff cho Member 3

| Google Secret Manager | Kubernetes Secret | Namespace | Dùng cho |
|---|---|---|---|
| `sagelms-devsecops-db-host` | `db-common-secret` | `sagelms-devsecops` | CloudNativePG RW service host `sagelms-postgres-rw.sagelms-data.svc.cluster.local` |
| `sagelms-devsecops-db-port` | `db-common-secret` | `sagelms-devsecops` | PostgreSQL port |
| `sagelms-devsecops-db-name` | `db-common-secret` | `sagelms-devsecops` | Database name `sagelms` |
| `sagelms-devsecops-cnpg-app-username/password` | `db-app-secret` hoặc secret riêng từng service | `sagelms-devsecops` | DB credentials cho app giai đoạn MVP |
| `sagelms-devsecops-cnpg-app-username/password` | `sagelms-postgres-app-secret` | `sagelms-data` | CloudNativePG bootstrap owner/user |
| `sagelms-devsecops-cnpg-superuser-password` | `sagelms-postgres-superuser-secret` | `sagelms-data` | CloudNativePG superuser secret |
| `sagelms-devsecops-redis-host/port/password` | `redis-secret` | `sagelms-devsecops` | Redis connection |
| `sagelms-devsecops-jwt-secret` | `jwt-secret` | `sagelms-devsecops` | Auth JWT |
| `sagelms-devsecops-gateway-shared-secret` | `gateway-shared-secret` | `sagelms-devsecops` | Shared secret giữa Gateway và auth-service |
| `sagelms-devsecops-llm-api-key` | `llm-secret` | `sagelms-devsecops` | AI Tutor |
| `sagelms-devsecops-harbor-pull-secret` | `harbor-pull-secret` | `sagelms-devsecops` | Pull image |
| `sagelms-devsecops-grafana-admin-password` | `grafana-admin-secret` | `monitoring` | Grafana |

### 15.5. Secret contract theo biến môi trường runtime

Để tránh ESO tạo secret nhưng application không đọc được, mỗi secret phải map rõ từ Google Secret Manager sang Kubernetes Secret key rồi sang environment variable. Với `auth-service`, baseline phải có các biến sau:

| Service | Secret Manager | Kubernetes Secret / key | Env var trong Pod |
|---|---|---|---|
| `auth-service` | `sagelms-devsecops-db-host` | `db-common-secret.DB_HOST` | `DB_HOST` |
| `auth-service` | `sagelms-devsecops-db-port` | `db-common-secret.DB_PORT` | `DB_PORT` |
| `auth-service` | `sagelms-devsecops-db-name` | `db-common-secret.DB_NAME` | `DB_NAME` |
| `auth-service` | `sagelms-devsecops-cnpg-app-username` | `db-app-secret.DB_USER` | `DB_USER` |
| `auth-service` | `sagelms-devsecops-cnpg-app-password` | `db-app-secret.DB_PASSWORD` | `DB_PASSWORD` |
| `auth-service` | `sagelms-devsecops-jwt-secret` | `jwt-secret.JWT_SECRET` | `JWT_SECRET` |
| `auth-service` | `sagelms-devsecops-gateway-shared-secret` | `gateway-shared-secret.GATEWAY_SHARED_SECRET` | `GATEWAY_SHARED_SECRET` |

Các service khác áp dụng cùng pattern: `db-common-secret` cho host/port/name, `db-app-secret` cho username/password ở MVP, và không hardcode trong Helm values. Khi tách user per service, đổi sang secret riêng từng service nhưng giữ nguyên endpoint CloudNativePG.

---

## 16. Phase 8 - Cloud Storage, CloudNativePG backup foundation và Memorystore Redis

### 16.1. Cloud Storage

Quyền sở hữu bucket được tách rõ để tránh state bucket bị tạo/quản lý hai lần.

```text
[ ] Bootstrap module quản lý state bucket: sagelms-devsecops-tofu-state
[ ] Storage module KHÔNG tạo lại state bucket
[ ] Storage module chỉ quản lý bucket phục vụ application/demo/evidence
[ ] CNPG backup module quản lý bucket backup/WAL riêng cho database
```

Bucket do storage module tạo:

```text
sagelms-devsecops-materials
sagelms-devsecops-evidence
```

Bucket do `cnpg-backup` module tạo:

```text
sagelms-cnpg-backup-sagelms
```

State bucket do bootstrap module tạo và quản lý:

```text
sagelms-devsecops-tofu-state
```

Quy tắc:

```text
[ ] State bucket bật versioning, uniform bucket-level access, không public
[ ] Materials/evidence bucket không public mặc định
[ ] Materials/evidence bucket có lifecycle rule nếu cần giảm chi phí
[ ] CNPG backup bucket bật versioning, lifecycle retention 7-30 ngày, không public
[ ] Không trộn quyền quản trị state bucket với quyền đọc/ghi materials bucket của app
[ ] Không để storage module phụ thuộc ngược vào backend state bucket
```

### 16.2. CloudNativePG backup foundation

Dự án dùng PostgreSQL 16 + pgvector, schema-per-service. Theo quyết định đã chốt, môi trường `devsecops` dùng **CloudNativePG trên GKE** thay cho Cloud SQL. OpenTofu không tạo PostgreSQL Cluster CR; OpenTofu chỉ tạo cloud foundation để CloudNativePG có thể backup/WAL archive ra GCS an toàn.

Cấu hình chốt:

```text
CNPG operator namespace: cnpg-system
Database namespace:      sagelms-data
Cluster name:            sagelms-postgres
Initial instances:       1
Database version:        PostgreSQL 16 + pgvector
Database name:           sagelms
App user:                sagelms_app
RW service:              sagelms-postgres-rw.sagelms-data.svc.cluster.local
Backup bucket:           sagelms-cnpg-backup-sagelms
Backup GSA:              sagelms-devsecops-cnpg-sa@sagelms.iam.gserviceaccount.com
Backup KSA:              sagelms-data/sagelms-postgres
Backup auth:             Workload Identity
Base backup:             hằng ngày
WAL archive:             liên tục
Retention:               7-30 ngày tùy ngân sách
```

Schema:

```text
auth
course
content
progress
assessment
ai_tutor
```

User strategy:

```text
sagelms_app cho MVP
Post-MVP: có thể tách sagelms_auth, sagelms_course, sagelms_content, sagelms_progress, sagelms_assessment, sagelms_ai_tutor
```

OpenTofu module `cnpg-backup` phải output tối thiểu:

```text
[x] bucket_name
[x] bucket_url
[x] service_account_email
[x] ksa_namespace
[x] ksa_name
[x] workload_identity_member
[x] object_store_destination_path
```

### 16.3. Memorystore Redis Standard HA

Dự án dùng Redis cho queue/cache. Theo quyết định đã chốt, môi trường `devsecops` dùng **Memorystore Redis Standard HA**, không dùng Redis in-cluster làm baseline chính.

Cấu hình chốt:

```text
Instance name:     sagelms-devsecops-redis
Version:           Redis 7
Tier:              STANDARD_HA
Memory size:       5 GB
Region:            asia-southeast1
Network:           sagelms-devsecops-vpc
Connection:        private IP
```

OpenTofu module `redis` phải output tối thiểu:

```text
[ ] instance_name
[ ] host
[ ] port
[ ] current_location_id
[ ] alternative_location_id nếu có
[ ] secret_names_for_connection_info
```

### 16.4. Validation sau khi apply

CloudNativePG backup foundation:

```bash
gcloud storage buckets describe gs://sagelms-cnpg-backup-sagelms
gcloud storage buckets get-iam-policy gs://sagelms-cnpg-backup-sagelms
gcloud iam service-accounts describe sagelms-devsecops-cnpg-sa@sagelms.iam.gserviceaccount.com --project sagelms
```

Redis:

```bash
gcloud redis instances describe sagelms-devsecops-redis   --region asia-southeast1   --project sagelms
```

Network private access:

```bash
gcloud services vpc-peerings list   --network=sagelms-devsecops-vpc   --project=sagelms
```

---

## 17. Outputs bắt buộc phải bàn giao

File: `infra/opentofu/outputs.md`

Nội dung nên có:

````markdown
# SageLMS DevSecOps Infra Outputs

## GCP

- Project name: `SageLMS`
- Project ID: `sagelms`
- Project number: `384858175117`
- Environment: `devsecops`
- Region: `asia-southeast1`
- Zones:
  - `asia-southeast1-a`
  - `asia-southeast1-b`
  - `asia-southeast1-c`

## GKE

- Cluster name: `sagelms-devsecops-gke`
- Cluster type: `regional`
- Cluster location: `asia-southeast1`
- Node pool: `sagelms-devsecops-main-pool`
- Machine type: `e2-standard-4`
- Get credentials:

```bash
gcloud container clusters get-credentials sagelms-devsecops-gke   --region asia-southeast1   --project sagelms
```

## Network

- VPC: `sagelms-devsecops-vpc`
- Subnet: `sagelms-devsecops-subnet`
- Subnet CIDR: `10.10.0.0/20`
- Pods secondary range: `10.20.0.0/16`
- Services secondary range: `10.30.0.0/20`
- Private Google Access: enabled
- Cloud NAT: enabled
- Private Service Access: enabled

## CloudNativePG PostgreSQL

- Runtime: CloudNativePG trên GKE
- Operator namespace: `cnpg-system`
- Database namespace: `sagelms-data`
- Cluster CR name: `sagelms-postgres`
- Version: PostgreSQL 16 + pgvector
- Database: `sagelms`
- RW service: `sagelms-postgres-rw.sagelms-data.svc.cluster.local`
- DB user MVP: `sagelms_app`
- Backup bucket: `gs://sagelms-cnpg-backup-sagelms`
- Backup GSA: `sagelms-devsecops-cnpg-sa@sagelms.iam.gserviceaccount.com`
- Backup KSA: `sagelms-data/sagelms-postgres`

## Memorystore Redis

- Instance: `sagelms-devsecops-redis`
- Version: Redis 7
- Tier: `STANDARD_HA`
- Memory: 5 GB
- Connection: private IP

## Namespaces

- `sagelms-devsecops`
- `platform-system`
- `cnpg-system`
- `sagelms-data`
- `harbor`
- `monitoring`

## Service Accounts

- IaC: `sagelms-devsecops-iac-sa@sagelms.iam.gserviceaccount.com`
- GitHub Actions: `sagelms-devsecops-github-actions-sa@sagelms.iam.gserviceaccount.com`
- ESO: `sagelms-devsecops-eso-sa@sagelms.iam.gserviceaccount.com`
- CloudNativePG backup: `sagelms-devsecops-cnpg-sa@sagelms.iam.gserviceaccount.com`
- FluxCD: `sagelms-devsecops-flux-sa@sagelms.iam.gserviceaccount.com`
- App runtime: `sagelms-devsecops-app-runtime-sa@sagelms.iam.gserviceaccount.com`

## Secret Manager

- `sagelms-devsecops-db-host`
- `sagelms-devsecops-db-port`
- `sagelms-devsecops-db-name`
- `sagelms-devsecops-cnpg-app-username`
- `sagelms-devsecops-cnpg-app-password`
- `sagelms-devsecops-cnpg-superuser-password`
- `sagelms-devsecops-redis-host`
- `sagelms-devsecops-redis-port`
- `sagelms-devsecops-redis-password`
- `sagelms-devsecops-jwt-secret`
- `sagelms-devsecops-llm-api-key`
- `sagelms-devsecops-harbor-pull-secret`
- `sagelms-devsecops-grafana-admin-password`

## Notes

- Secret values are not stored in Git.
- Secret values are not stored in OpenTofu state unless there is a documented exception.
- ESO should use namespace `platform-system` and KSA `external-secrets`.
- App workloads should run in namespace `sagelms-devsecops`.
- Runtime deployment should pin image by digest, not mutable tag.
````

---

## 18. Quy trình làm việc hằng ngày của Thắng

### 18.1. Trước khi code

```bash
git checkout feat/cloud-foundation-gcp
git pull origin feat/cloud-foundation-gcp
cd infra/opentofu/envs/devsecops
```

### 18.2. Sau khi sửa HCL

```bash
tofu fmt -recursive
tofu validate
tofu plan -out=tfplan
```

### 18.3. Scan IaC

```bash
checkov -d infra/opentofu --quiet
```

Nếu có lỗi Critical/High:

```text
[ ] Sửa nếu hợp lý
[ ] Nếu chưa sửa được, ghi vào docs/cloud-foundation.md:
    - Check ID
    - Resource bị ảnh hưởng
    - Lý do tạm chấp nhận
    - Kế hoạch xử lý
```

### 18.4. Apply có kiểm soát

Chỉ apply sau khi:

```text
[ ] fmt pass
[ ] validate pass
[ ] plan đã đọc kỹ
[ ] không có resource destroy bất ngờ
[ ] nếu thay đổi lớn, đã báo nhóm
```

Lệnh:

```bash
tofu apply tfplan
```

### 18.5. Sau khi apply

```bash
tofu output
kubectl get nodes
kubectl get ns
```

Cập nhật:

```text
[ ] infra/opentofu/outputs.md
[ ] docs/cloud-foundation.md
[ ] docs/iam-workload-identity.md nếu có thay đổi IAM/WI
[ ] Evidence folder hoặc PR comment với output quan trọng
```

---

## 19. Quy tắc `.gitignore` bắt buộc trước khi tạo tfvars thật

Trước khi tạo `terraform.tfvars`, cần đảm bảo `.gitignore` đã chặn đầy đủ file nhạy cảm/local state. Thêm hoặc kiểm tra các rule sau:

```gitignore
# OpenTofu/Terraform local working files
.terraform/
*.tfstate
*.tfstate.*
terraform.tfvars
*.tfvars
!*.tfvars.example
*.tfplan
crash.log
crash.*.log

# Local secret scratch files
local-secret-*
*.secret
```

Quy tắc: chỉ commit `terraform.tfvars.example`, không commit `terraform.tfvars` thật hoặc bất kỳ file `*.tfvars` chứa cấu hình môi trường thật.

---

## 20. Quy trình tạo Pull Request

### 20.1. Checklist trước PR

```text
[ ] Branch đúng tên: feat/cloud-foundation-gcp
[ ] Không commit terraform.tfstate hoặc .terraform/
[ ] Không commit terraform.tfvars thật
[ ] Không commit secret value
[ ] tofu fmt -recursive pass
[ ] tofu validate pass
[ ] tofu plan chạy được
[ ] checkov scan đã chạy
[ ] README cập nhật
[ ] outputs.md cập nhật nếu có output mới
[ ] docs/cloud-foundation.md cập nhật
[ ] docs/iam-workload-identity.md cập nhật nếu có IAM/WI
```

### 20.2. PR title đề xuất

```text
feat(infra): add GCP cloud foundation with OpenTofu
```

### 20.3. PR description mẫu

```markdown
## Summary

- Add OpenTofu structure for SageLMS DevSecOps environment
- Add GCP project services, network, GKE, IAM, Secret Manager, storage, CNPG backup and Redis modules
- Add remote state configuration using GCS
- Add infra outputs and cloud foundation docs

## Validation

- [ ] tofu fmt -recursive
- [ ] tofu validate
- [ ] tofu plan
- [ ] checkov -d infra/opentofu
- [ ] kubectl get nodes
- [ ] kubectl get ns

## Handoff

- GKE cluster name:
- Region:
- Namespaces:
- Service account emails:
- Secret Manager names:

## Notes

- CloudNativePG: database runtime managed by FluxCD; OpenTofu owns GCS backup bucket, backup GSA and Workload Identity only
- Managed Redis: enabled by default for devsecops; AUTH enabled and AUTH string stored through Secret Manager
- Secret values are not committed to Git
```

### 20.4. Reviewer

Theo ma trận review, PR `OpenTofu/GCP/GKE/IAM` do Thắng owner chính và Member 3 review bắt buộc. Nếu PR ảnh hưởng GitHub Actions, nên tag thêm Member 1. Nếu PR ảnh hưởng Harbor/pull secret, nên tag thêm Member 2.

---

## 21. Quy trình phối hợp với từng thành viên

### 20.1. Với Member 3 - Runtime Platform Owner

Thắng cần bàn giao:

```text
[ ] GKE cluster name
[ ] Region
[ ] Kubeconfig guide
[ ] Namespace convention
[ ] ESO Google service account email
[ ] Workload Identity mapping format
[ ] Secret Manager secret names
[ ] App runtime service account email nếu cần
```

Member 3 cần bàn giao lại:

```text
[ ] KSA name của ESO
[ ] KSA name của FluxCD nếu cần GCP access
[ ] Helm/Kustomize overlay path
[ ] Các policy Kyverno yêu cầu infra hỗ trợ
[ ] Resource request/limit expectation cho GKE
```

Điểm tích hợp:

```text
GKE cluster + namespace + Workload Identity + Secret Manager -> ESO -> Kubernetes Secret -> app workload
```

### 20.2. Với Member 1 - CI/CD Automation Owner

Thắng cần bàn giao:

```text
[ ] GCP project ID
[ ] Region
[ ] GKE cluster name
[ ] GitHub Actions service account email
[ ] Cách authenticate từ GitHub Actions vào GCP
[ ] Các lệnh tofu fmt/validate/plan/apply chuẩn
[ ] Remote state bucket name
[ ] Infra path: infra/opentofu/envs/devsecops
```

Member 1 cần bàn giao lại:

```text
[ ] Workflow infra-plan.yml cần quyền gì
[ ] Có dùng OIDC/Federation hay GitHub Secrets
[ ] Branch/environment nào được plan/apply
[ ] Có manual approval trước apply hay không
```

Điểm tích hợp:

```text
Pull Request thay đổi infra -> GitHub Actions chạy tofu fmt/validate/plan -> reviewer kiểm tra -> apply có kiểm soát
```

### 20.3. Với Member 2 - Artifact & Supply Chain Owner

Thắng cần bàn giao:

```text
[ ] Namespace app: sagelms-devsecops
[ ] Namespace harbor nếu Harbor chạy trong cluster
[ ] Harbor pull secret convention
[ ] Secret Manager name cho harbor pull secret
[ ] GKE access để test image pull
```

Member 2 cần bàn giao lại:

```text
[ ] Harbor registry endpoint
[ ] Harbor project name
[ ] Robot account convention
[ ] Image naming convention
[ ] Image digest của auth-service
[ ] Cosign/SBOM evidence location
```

Điểm tích hợp:

```text
Harbor image digest -> deploy/overlays/devsecops -> FluxCD deploy -> GKE pulls image -> smoke test auth-service
```

---

## 22. Quy trình vertical slice auth-service

Mục tiêu vertical slice đầu tiên là chứng minh pipeline end-to-end hoạt động với `auth-service`.

### 21.1. Luồng end-to-end

```text
1. Developer tạo PR
2. PR validation pass
3. Merge vào main/develop
4. Member 1/2 build auth-service image
5. Trivy image scan pass
6. Push image vào Harbor
7. Resolve image digest
8. Generate SBOM
9. Cosign sign image digest
10. GitOps update deploy/overlays/devsecops bằng digest
11. Manual approval
12. FluxCD reconcile overlay
13. GKE deploy auth-service
14. Smoke test health endpoint
```

### 21.2. Phần Thắng chịu trách nhiệm trong vertical slice

```text
[ ] GKE cluster sẵn sàng
[ ] Namespace sagelms-devsecops tồn tại
[ ] platform-system sẵn sàng cho FluxCD/ESO
[ ] Secret Manager skeleton tồn tại
[ ] IAM cho ESO sẵn sàng
[ ] Harbor pull secret strategy rõ ràng
[ ] Kubeconfig guide bàn giao cho nhóm
[ ] Có thể kiểm tra rollout bằng kubectl
```

### 21.3. Smoke test Thắng có thể hỗ trợ

```bash
kubectl -n sagelms-devsecops get deploy
kubectl -n sagelms-devsecops get pods
kubectl -n sagelms-devsecops get svc
kubectl -n sagelms-devsecops describe pod <auth-service-pod>
kubectl -n sagelms-devsecops logs deploy/auth-service
```

Nếu có ingress/domain:

```bash
curl -i https://<domain>/api/v1/auth/health
```

Nếu chưa có ingress:

```bash
kubectl -n sagelms-devsecops port-forward svc/auth-service 8081:8081
curl -i http://localhost:8081/actuator/health
```

---

## 23. Hướng dẫn xử lý lỗi thường gặp

### 22.1. `tofu init` lỗi backend bucket không tồn tại

Nguyên nhân:

```text
GCS state bucket chưa được tạo hoặc bucket name sai.
```

Cách xử lý:

```bash
gcloud storage buckets list | grep sagelms-devsecops-tofu-state
```

Nếu chưa có thì tạo bucket trước theo Phase 1.

### 22.2. `tofu plan` lỗi thiếu quyền

Nguyên nhân:

```text
Tài khoản đang dùng không có quyền tạo resource hoặc đọc IAM policy.
```

Cách xử lý:

```bash
gcloud auth list
gcloud config get-value project
gcloud projects get-iam-policy <GCP_PROJECT_ID>
```

Sau đó xin quyền phù hợp hoặc dùng đúng account.

### 22.3. GKE tạo lâu hoặc fail

Kiểm tra:

```bash
gcloud container operations list --region asia-southeast1
gcloud container clusters list --region asia-southeast1
```

Cách xử lý:

```text
[ ] Kiểm tra quota CPU/IP
[ ] Kiểm tra API container.googleapis.com đã bật chưa
[ ] Kiểm tra subnet secondary ranges
[ ] Giảm node count/machine type nếu thiếu quota
```

### 22.4. `kubectl get nodes` không được

Cách xử lý:

```bash
gcloud container clusters get-credentials sagelms-devsecops-gke \
  --region asia-southeast1 \
  --project <GCP_PROJECT_ID>

kubectl config current-context
kubectl get nodes
```

### 22.5. ESO không đọc được Secret Manager

Kiểm tra:

```bash
kubectl -n platform-system get sa
kubectl -n platform-system describe sa external-secrets
kubectl -n platform-system logs deploy/external-secrets
```

Cần kiểm tra:

```text
[ ] KSA name đúng chưa
[ ] KSA annotation đúng GSA email chưa
[ ] IAM binding workloadIdentityUser đúng chưa
[ ] GSA có quyền Secret Manager Secret Accessor chưa
[ ] Secret name có tồn tại chưa
```

### 22.6. Workload pull image từ Harbor lỗi

Kiểm tra:

```bash
kubectl -n sagelms-devsecops describe pod <pod-name>
kubectl -n sagelms-devsecops get secret harbor-pull-secret
```

Cần phối hợp Member 2:

```text
[ ] Harbor endpoint đúng chưa
[ ] Robot account đúng quyền pull chưa
[ ] Kubernetes imagePullSecret đúng namespace chưa
[ ] Image digest tồn tại trong Harbor chưa
```

---

## 24. Tài liệu Thắng cần viết

### 23.1. `infra/opentofu/README.md`

Nội dung nên có:

````markdown
# SageLMS OpenTofu Infrastructure

## Structure

- envs/devsecops
- modules/project-services
- modules/network
- modules/gke
- modules/iam
- modules/secret-manager
- modules/storage
- modules/cnpg-backup
- modules/redis

## Prerequisites

- gcloud
- OpenTofu
- kubectl
- Checkov

## Usage

```bash
cd infra/opentofu/envs/devsecops
tofu init
tofu fmt -recursive
tofu validate
tofu plan
tofu apply
```

## Destroy

```bash
tofu destroy
```

## Security Notes

- Do not commit state files
- Do not commit terraform.tfvars
- Do not store secret values in OpenTofu state
````

### 23.2. `docs/cloud-foundation.md`

Nội dung nên có:

```text
[ ] GCP project/region
[ ] Network design
[ ] GKE design
[ ] GKE Standard regional node pool decision
[ ] Remote state design
[ ] CloudNativePG/Redis decision
[ ] Cost-saving notes
[ ] Known risks
[ ] Checkov exceptions nếu có
```

### 23.3. `docs/iam-workload-identity.md`

Nội dung nên có:

```text
[ ] Service account list
[ ] Purpose of each service account
[ ] IAM roles assigned
[ ] KSA -> GSA mapping
[ ] ESO access flow
[ ] GitHub Actions auth flow
[ ] Security notes: no long-lived keys, least privilege
```

---

## 25. Evidence cần thu thập để bảo vệ đồ án

Thắng nên lưu bằng screenshot hoặc text output trong PR/comment/docs.

```text
[ ] tofu fmt pass
[ ] tofu validate pass
[ ] tofu plan summary
[ ] Checkov scan result
[ ] GCS state bucket có versioning
[ ] GKE cluster created
[ ] CNPG backup bucket có versioning/lifecycle và không public
[ ] CNPG backup GSA + Workload Identity binding tồn tại
[ ] Memorystore Redis created with private IP
[ ] kubectl get nodes
[ ] kubectl get ns có sagelms-devsecops, platform-system, cnpg-system, sagelms-data, harbor, monitoring
[ ] Service accounts list
[ ] Secret Manager secrets list
[ ] ESO access test nếu đã tích hợp
[ ] auth-service pod running trên GKE nếu vertical slice hoàn thành
```

Lệnh lấy evidence:

```bash
tofu version
tofu validate
tofu plan
checkov -d infra/opentofu

gcloud storage buckets describe gs://sagelms-devsecops-tofu-state
gcloud storage buckets describe gs://sagelms-cnpg-backup-sagelms

gcloud container clusters list --region asia-southeast1
gcloud redis instances describe sagelms-devsecops-redis --region asia-southeast1 --project sagelms
kubectl get nodes
kubectl get ns

gcloud iam service-accounts list --filter="email:sagelms-devsecops"
gcloud secrets list --filter="name:sagelms-devsecops"
```

---

## 26. Rủi ro và phương án dự phòng

| Rủi ro | Ảnh hưởng | Phương án dự phòng |
|---|---|---|
| GKE tạo chậm hoặc tốn phí | Không có runtime để demo | Giữ GKE Standard nhưng có thể giảm tạm max nodes, kiểm tra quota, scale down ngoài giờ |
| Thiếu quota GCP | Không tạo được node/cluster | Giảm machine type, giảm node count, xin quota hoặc đổi region |
| CloudNativePG chạy cùng failure domain GKE | App và DB cùng bị ảnh hưởng khi cluster lỗi nặng | Không coi PVC là backup; bắt buộc base backup + WAL archive ra GCS và restore drill |
| Memorystore tốn chi phí | Vượt ngân sách | Giảm cấu hình nếu quota/ngân sách không đủ, nhưng vẫn ghi rõ trade-off |
| IAM quá rộng | Mất điểm bảo mật | Tách service account, dùng least privilege, ghi rõ role |
| Workload Identity khó debug | ESO/FluxCD không đọc được GCP resource | Làm từng bước: KSA, annotation, IAM binding, test secret read |
| Hai nhóm lệch convention | Tích hợp chậm | Chốt namespace, secret, image, digest format trước |
| Harbor setup chậm | Không pull được image thật | Dùng registry tạm cho demo, giữ Harbor là target architecture nếu bất khả kháng |
| Checkov báo nhiều lỗi | PR bị chặn | Sửa lỗi Critical/High hoặc ghi exception có lý do |
| Apply phá resource | Mất môi trường demo | Luôn đọc plan, không apply khi có destroy bất ngờ |

---

## 27. Lộ trình thực hiện đề xuất cho Thắng

### Ngày 1 - Chuẩn bị và skeleton

```text
[ ] Chốt convention cuối cùng với nhóm
[ ] Tạo branch feat/cloud-foundation-gcp
[ ] Tạo infra/opentofu structure
[ ] Tạo bootstrap module skeleton
[ ] Tạo backend.tf, providers.tf, versions.tf, variables.tf
[ ] Tạo README skeleton
[ ] tofu fmt/validate pass cho skeleton
```

### Ngày 2 - Bootstrap remote state + project services

```text
[ ] Tạo hoặc apply bootstrap module cho GCS state bucket
[ ] Bật versioning và uniform bucket-level access cho state bucket
[ ] Cấu hình backend GCS
[ ] Viết module project-services
[ ] Enable APIs: GKE, Redis, Secret Manager, Cloud Storage, IAM Credentials, STS, Service Networking, Logging/Monitoring
[ ] tofu plan project-services
```

### Ngày 3 - Network foundation

```text
[ ] Viết module network
[ ] Tạo VPC/Subnet
[ ] Tạo secondary ranges cho Pods/Services
[ ] Bật Private Google Access
[ ] Tạo Cloud Router + Cloud NAT
[ ] Tạo Private Service Access cho Memorystore nếu cần
[ ] apply network nếu plan ổn
```

### Ngày 4 - GKE Standard regional cluster

```text
[ ] Viết module gke
[ ] Tạo GKE Standard regional cluster
[ ] Tạo node pool e2-standard-4, 3 zones
[ ] Bật Workload Identity
[ ] get-credentials
[ ] kubectl get nodes pass
[ ] Cập nhật outputs.md
```

### Ngày 5 - CloudNativePG backup foundation + Memorystore Redis

```text
[ ] Viết module cnpg-backup
[ ] Tạo GCS bucket sagelms-cnpg-backup-sagelms
[ ] Bật versioning/lifecycle/uniform bucket-level access cho bucket backup
[ ] Tạo GSA sagelms-devsecops-cnpg-sa
[ ] Tạo Workload Identity binding cho KSA sagelms-data/sagelms-postgres
[ ] Output bucket name, destinationPath, GSA email, KSA mapping cho Member 3
[ ] Viết module redis
[ ] Tạo Memorystore Redis Standard HA 5GB private IP
[ ] Cập nhật Secret Manager skeleton cho DB/Redis connection info
```

### Ngày 6 - IAM + Workload Identity + Secret Manager

```text
[ ] Viết module iam
[ ] Tạo service accounts: iac, github-actions, eso, flux, app-runtime
[ ] Tạo IAM binding cơ bản
[ ] Chuẩn bị KSA -> GSA mapping cho ESO
[ ] Viết module secret-manager
[ ] Tạo secret skeleton
[ ] Cấp ESO read access
[ ] Viết docs/iam-workload-identity.md
```

### Ngày 7 - Validation + docs + handoff

```text
[ ] tofu fmt -recursive
[ ] tofu validate
[ ] tofu plan sạch
[ ] checkov scan
[ ] Cập nhật README.md
[ ] Cập nhật outputs.md
[ ] Cập nhật docs/cloud-foundation.md
[ ] Cập nhật docs/iam-workload-identity.md
[ ] Bàn giao thông tin cho Member 1/2/3
```

### Ngày 8 - Tích hợp vertical slice

```text
[ ] Hỗ trợ Member 3 bootstrap FluxCD/ESO
[ ] Hỗ trợ Member 2 image pull secret/Harbor pull
[ ] Hỗ trợ Member 1 infra plan workflow
[ ] Kiểm tra auth-service kết nối CloudNativePG/Redis nếu đã có manifest
[ ] Kiểm tra auth-service rollout trên GKE
[ ] Thu thập evidence demo
```

---

## 28. Thứ tự ưu tiên nếu thiếu thời gian

Vì nhóm đã chốt chuyển sang **CloudNativePG trên GKE**, phần must-have của Thắng là cloud foundation cho backup/WAL và Redis managed. Nếu thiếu thời gian, giữ CloudNativePG 1 instance, chưa demo HA thật, nhưng không bỏ backup/WAL ra GCS.

### Must-have

```text
[ ] OpenTofu skeleton
[ ] Bootstrap module
[ ] Remote state GCS
[ ] Project services APIs
[ ] VPC/Subnet
[ ] Cloud NAT
[ ] Private Service Access
[ ] GKE Standard regional cluster
[ ] Node pool e2-standard-4, 3 zones
[ ] Workload Identity enabled
[ ] GitHub Actions Workload Identity Federation
[ ] CNPG backup bucket GCS có versioning/lifecycle
[ ] CNPG backup GSA và Workload Identity binding
[ ] Database endpoint convention: sagelms-postgres-rw.sagelms-data.svc.cluster.local
[ ] DB user MVP: sagelms_app
[ ] Memorystore Redis Standard HA private IP
[ ] Service account cho ESO
[ ] Secret Manager skeleton cho DB/Redis/JWT/LLM/Harbor/Grafana
[ ] Namespace convention gồm cnpg-system và sagelms-data
[ ] outputs.md
[ ] README init/plan/apply/destroy
```

### Should-have

```text
[ ] IAM least privilege chi tiết hơn theo từng secret/resource
[ ] Cloud Storage material/evidence bucket
[ ] Budget alert
[ ] Checkov exceptions document đầy đủ
[ ] Restore drill CloudNativePG từ GCS backup/WAL
[ ] Domain/Ingress/TLS baseline
```

### Nice-to-have

```text
[ ] Nâng CloudNativePG lên 3 instances trước demo nếu đủ node/resource
[ ] Node pool riêng cho platform/monitoring
[ ] Node pool riêng cho database workload
[ ] Full workload identity cho từng app service
[ ] Cost dashboard
[ ] Script tự động bootstrap state bucket và import/migrate state
```

---

## 29. Ghi chú đối chiếu tài liệu Google Cloud

Các quyết định kỹ thuật trong bản này bám theo tài liệu chính thức của Google Cloud:

```text
[ ] CloudNativePG dùng service nội bộ Kubernetes; backup/WAL phải ra GCS ngoài cluster
[ ] Memorystore Redis AUTH là optional, nhưng khi bật thì AUTH string do Google tự sinh
[ ] GKE hardening khuyến nghị private nodes, hạn chế control plane access bằng DNS endpoint/private endpoint/authorized networks, và dùng Workload Identity Federation cho GKE
```

Link tham khảo:

```text
https://cloud.google.com/sql/docs/postgres/private-ip
https://cloud.google.com/memorystore/docs/redis/about-redis-auth
https://cloud.google.com/kubernetes-engine/docs/how-to/hardening-your-cluster
```

---

## 30. Kết luận

Phần việc của Thắng là nền móng cho toàn bộ pipeline DevSecOps. Nếu phần này làm tốt, các thành viên còn lại có thể làm việc song song và tích hợp nhanh:

- Member 1 có môi trường và credentials để chạy infra workflow.
- Member 2 có runtime convention để chuẩn hóa image, Harbor pull secret và digest deployment.
- Member 3 có GKE, namespace, Workload Identity và Secret Manager để triển khai FluxCD, ESO, Kyverno và observability.

Mục tiêu cuối cùng không phải tạo ra hạ tầng phức tạp nhất, mà là tạo ra một **cloud foundation rõ ràng, ổn định, production-like vừa phải, bảo mật tốt, dễ demo, dễ giải thích khi bảo vệ**. Trong phạm vi đồ án, ưu tiên lớn nhất là vertical slice `auth-service`: từ artifact đáng tin cậy đến GitOps deploy trên GKE, có secret strategy, có policy cơ bản và có evidence đầy đủ.
