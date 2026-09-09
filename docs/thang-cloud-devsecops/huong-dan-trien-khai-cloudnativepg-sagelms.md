# Hướng dẫn triển khai CloudNativePG thay thế Cloud SQL PostgreSQL cho SageLMS

> **Ngữ cảnh:** Tài liệu này hướng dẫn thay phần **Cloud SQL PostgreSQL + pgvector** trong kế hoạch SageLMS bằng **CloudNativePG chạy trong GKE**.  
> **Mục tiêu:** Triển khai PostgreSQL 16 + pgvector theo hướng cloud-native/GitOps, nhưng vẫn giảm rủi ro mất dữ liệu bằng backup/WAL archive ra **Google Cloud Storage** và có restore runbook rõ ràng.  
> **Phạm vi:** Một **Shared Cloud DevSecOps Environment** trên GCP/GKE, dùng OpenTofu + FluxCD + Helm/Kustomize + ESO + Kyverno + observability.

---

## 1. Quyết định kiến trúc

### 1.1 Quyết định thay đổi

Trong kế hoạch cũ:

```text
PostgreSQL runtime: Cloud SQL PostgreSQL + pgvector
```

Sau điều chỉnh:

```text
PostgreSQL runtime: CloudNativePG trên GKE + PostgreSQL 16 + pgvector
Backup/WAL archive: Google Cloud Storage
Deployment model: FluxCD/GitOps
Cloud foundation: OpenTofu
```

### 1.2 Lý do chọn CloudNativePG

Nhóm chọn CloudNativePG để:

- Tăng tính **cloud-native** cho phần database.
- Quản lý PostgreSQL bằng Kubernetes custom resources.
- Đưa PostgreSQL cluster vào luồng GitOps cùng với runtime platform.
- Có thể demo stateful workload trên Kubernetes, HA, backup, restore và observability.
- Giữ database gần workload SageLMS trong cùng GKE environment.

### 1.3 Trade-off cần chấp nhận

CloudNativePG chạy trong GKE nên PostgreSQL sẽ nằm trong failure domain của GKE. Vì vậy:

```text
Pod lỗi        → CloudNativePG có thể tự phục hồi.
Node lỗi       → Có thể chịu được nếu có replica và storage đúng.
Zone lỗi       → Có thể chịu được nếu GKE/regional node pool phân tán zone.
Cluster lỗi    → PostgreSQL cũng bị ảnh hưởng.
PVC bị mất     → Có thể mất dữ liệu nếu không có backup ngoài cluster.
```

Do đó, điều kiện bắt buộc là:

```text
Dữ liệu PostgreSQL không được chỉ phụ thuộc vào PVC trong cluster.
Phải có base backup + WAL archive ra Google Cloud Storage.
Phải có restore runbook và restore drill tối thiểu.
```

---

## 2. Kiến trúc mục tiêu

```text
GCP Project
├── GKE Shared Cloud DevSecOps Cluster
│   ├── cnpg-system
│   │   ├── CloudNativePG operator
│   │   └── Barman Cloud Plugin nếu dùng plugin-based backup
│   │
│   ├── sagelms-data
│   │   ├── PostgreSQL Cluster: sagelms-postgres
│   │   ├── PostgreSQL pods: primary + replicas
│   │   ├── PVCs
│   │   ├── Services: -rw, -ro, -r
│   │   ├── ScheduledBackup
│   │   └── ExternalSecret / Secret cho DB credentials
│   │
│   ├── sagelms-devsecops
│   │   ├── gateway
│   │   ├── auth-service
│   │   ├── course-service
│   │   ├── content-service
│   │   ├── progress-service
│   │   ├── assessment-service
│   │   ├── ai-tutor-service
│   │   └── worker
│   │
│   ├── platform-system
│   │   ├── FluxCD
│   │   ├── External Secrets Operator
│   │   └── Kyverno
│   │
│   ├── harbor
│   │   └── Harbor registry nếu self-host trong cluster
│   │
│   └── monitoring
│       ├── Prometheus
│       ├── Grafana
│       ├── Loki
│       └── Tempo
│
└── Google Cloud Storage
    └── sagelms-cnpg-backup-sagelms
        ├── base backups
        └── WAL archive
```

---

## 3. Namespace strategy sau khi thêm CloudNativePG

Kế hoạch cũ đã có các namespace: `sagelms-devsecops`, `platform-system`, `harbor`, `monitoring`. Khi dùng CloudNativePG, bổ sung thêm 2 namespace:

| Namespace | Vai trò |
|---|---|
| `cnpg-system` | Chạy CloudNativePG operator và Barman Cloud Plugin nếu dùng plugin-based backup. |
| `sagelms-data` | Chạy PostgreSQL 16 + pgvector cluster do CloudNativePG quản lý. |
| `sagelms-devsecops` | Chạy các service chính của SageLMS. |
| `platform-system` | FluxCD, ESO, Kyverno và các controller platform khác. |
| `harbor` | Harbor registry nếu deploy Harbor trong GKE. |
| `monitoring` | Prometheus, Grafana, Loki, Tempo. |

Không nên đặt PostgreSQL chung namespace với app, vì database cần policy, quyền, backup, monitoring và lifecycle riêng.

---

## 4. Dữ liệu PostgreSQL đang lưu gì trong SageLMS?

PostgreSQL là datastore bền vững chính của SageLMS. Dự án đang dùng PostgreSQL 16 + pgvector theo mô hình schema-per-service.

| Schema | Service | Dữ liệu lưu trữ |
|---|---|---|
| `auth` | `auth-service` | Users, password hash, role, refresh tokens. |
| `course` | `course-service` | Courses, enrollments. |
| `content` | `content-service` | Lessons, metadata, text content, content URL. |
| `progress` | `progress-service` | Lesson progress, course progress. |
| `assessment` | `assessment-service` | Quizzes, questions, choices, attempts, attempt answers, score. |
| `ai_tutor` | `ai-tutor-service` | Documents, document chunks, embeddings vector, chat history, async jobs. |

Vì PostgreSQL chứa dữ liệu người dùng, tiến độ học, kết quả bài làm và vector embeddings cho AI Tutor, backup/restore là yêu cầu bắt buộc.

---

## 5. Repository structure đề xuất

Bổ sung phần CloudNativePG vào repo như sau:

```text
platform/
└── cloudnativepg/
    ├── operator/
    │   ├── namespace.yaml
    │   ├── helm-repository.yaml
    │   ├── helm-release.yaml
    │   └── kustomization.yaml
    │
    ├── barman-plugin/
    │   ├── helm-release.yaml
    │   └── kustomization.yaml
    │
    ├── cluster/
    │   ├── namespace.yaml
    │   ├── externalsecret-db.yaml
    │   ├── objectstore.yaml
    │   ├── postgres-cluster.yaml
    │   ├── scheduled-backup.yaml
    │   ├── servicemonitor.yaml
    │   └── kustomization.yaml
    │
    ├── restore/
    │   ├── postgres-restore-cluster.example.yaml
    │   └── README.md
    │
    └── README.md
```

Nếu nhóm muốn đặt cùng overlay:

```text
deploy/overlays/devsecops/platform/cloudnativepg/
```

Tuy nhiên khuyến nghị chính là:

```text
platform/cloudnativepg/
```

vì CloudNativePG là platform component, tương tự FluxCD, Kyverno, ESO và observability.

---

## 6. Phân chia trách nhiệm trong nhóm

CloudNativePG thuộc **Nhóm A — Platform & Runtime**.

| Thành viên | Trách nhiệm |
|---|---|
| **Thắng** | OpenTofu cho GKE, node pool, GCS bucket backup, IAM, Workload Identity, Secret Manager, namespace foundation. |
| **Member 3** | FluxCD manifests cho CloudNativePG operator, PostgreSQL Cluster CR, ScheduledBackup, ESO mapping, monitoring, restore runbook. |

Phối hợp với Nhóm B:

| Nhóm B cần cung cấp | Nhóm A cần dùng |
|---|---|
| DB connection env convention | Đưa vào ConfigMap/ExternalSecret cho app. |
| Migration workflow | Chạy Flyway/Alembic sau khi DB sẵn sàng. |
| Post-deploy smoke test | Kiểm tra app kết nối DB. |

---

## 7. OpenTofu cần làm gì?

OpenTofu không nên tạo trực tiếp PostgreSQL Cluster CR. OpenTofu chỉ quản lý cloud foundation.

### 7.1 OpenTofu quản lý

```text
GKE cluster
GKE node pool
VPC/Subnet
Cloud Storage bucket cho backup/WAL
Google service account cho CNPG backup
Workload Identity binding
Secret Manager secrets
IAM tối thiểu
```

### 7.2 FluxCD quản lý

```text
CloudNativePG operator
Barman Cloud Plugin
PostgreSQL Cluster CR
ObjectStore CR
ScheduledBackup CR
ExternalSecret
ServiceMonitor
Kyverno policies
```

### 7.3 GCS bucket cho backup

Tên gợi ý:

```text
sagelms-cnpg-backup-sagelms
```

Yêu cầu cấu hình:

```text
[ ] Uniform bucket-level access: enabled
[ ] Versioning: enabled
[ ] Lifecycle rule: giữ backup trong khoảng 7-30 ngày tùy ngân sách
[ ] Không public access
[ ] Chỉ service account backup có quyền đọc/ghi cần thiết
```

### 7.4 Terraform/OpenTofu pseudo-code

```hcl
resource "google_storage_bucket" "cnpg_backup" {
  name                        = "sagelms-cnpg-backup-sagelms"
  location                    = var.region
  uniform_bucket_level_access = true
  force_destroy               = false

  versioning {
    enabled = true
  }

  lifecycle_rule {
    condition {
      age = 30
    }
    action {
      type = "Delete"
    }
  }
}

resource "google_service_account" "cnpg_backup" {
  account_id   = "sagelms-devsecops-cnpg-sa"
  display_name = "SageLMS CloudNativePG Backup"
}

resource "google_storage_bucket_iam_member" "cnpg_backup_writer" {
  bucket = google_storage_bucket.cnpg_backup.name
  role   = "roles/storage.objectAdmin"
  member = "serviceAccount:${google_service_account.cnpg_backup.email}"
}
```

> Ghi chú: `roles/storage.objectAdmin` dễ dùng cho đồ án. Nếu muốn chặt hơn, tách quyền ghi, đọc, list theo nhu cầu thực tế.

---

## 8. GKE/node pool khuyến nghị cho CloudNativePG

### 8.1 Phương án tiết kiệm cho đồ án

```text
instances: 1
storage: 10Gi-20Gi
node pool: e2-standard-2 hoặc tương đương
backup: vẫn phải bật backup ra GCS
```

Phù hợp nếu ngân sách thấp, nhưng không demo HA thật.

### 8.2 Phương án khuyến nghị để bảo vệ đồ án tốt hơn

```text
instances: 3
storage: 20Gi mỗi instance
regional GKE cluster hoặc node pool phân tán zone nếu có thể
StorageClass: premium-rwo nếu ngân sách cho phép
backup/WAL: GCS
monitoring: enabled
```

### 8.3 Node pool gợi ý

Nếu có thể tách node pool:

```text
nodepool-platform  → FluxCD, ESO, Kyverno, CNPG operator
nodepool-data      → PostgreSQL pods
nodepool-app       → SageLMS services
```

Nếu ngân sách thấp, có thể dùng chung node pool nhưng cần:

```text
resource requests/limits rõ ràng
PodDisruptionBudget cho PostgreSQL
anti-affinity/topology spread nếu chạy 3 instances
không scale down node pool làm mất DB pods ngoài ý muốn
```

---

## 9. Cài CloudNativePG bằng FluxCD

### 9.1 Namespace operator

`platform/cloudnativepg/operator/namespace.yaml`

```yaml
apiVersion: v1
kind: Namespace
metadata:
  name: cnpg-system
  labels:
    app.kubernetes.io/name: cloudnativepg
    app.kubernetes.io/part-of: sagelms-platform
```

### 9.2 HelmRepository

`platform/cloudnativepg/operator/helm-repository.yaml`

```yaml
apiVersion: source.toolkit.fluxcd.io/v1
kind: HelmRepository
metadata:
  name: cnpg
  namespace: platform-system
spec:
  interval: 1h
  url: https://cloudnative-pg.github.io/charts
```

### 9.3 HelmRelease operator

`platform/cloudnativepg/operator/helm-release.yaml`

```yaml
apiVersion: helm.toolkit.fluxcd.io/v2
kind: HelmRelease
metadata:
  name: cloudnative-pg
  namespace: cnpg-system
spec:
  interval: 30m
  chart:
    spec:
      chart: cloudnative-pg
      version: "0.28.x" # pin version thực tế sau khi nhóm chọn
      sourceRef:
        kind: HelmRepository
        name: cnpg
        namespace: platform-system
  values:
    replicaCount: 1
    monitoring:
      podMonitorEnabled: true
```

> Lưu ý: pin version cụ thể thay vì để floating version. Kiểm tra chart version mới nhất trước khi triển khai.

---

## 10. Barman Cloud Plugin cho backup/WAL

Từ các version mới, CloudNativePG đang chuyển dần backup object store sang hướng plugin-based. Khuyến nghị dùng **Barman Cloud Plugin** nếu version CloudNativePG của nhóm hỗ trợ ổn định.

### 10.1 Cài plugin trong `cnpg-system`

`platform/cloudnativepg/barman-plugin/helm-release.yaml`

```yaml
apiVersion: helm.toolkit.fluxcd.io/v2
kind: HelmRelease
metadata:
  name: plugin-barman-cloud
  namespace: cnpg-system
spec:
  interval: 30m
  chart:
    spec:
      chart: plugin-barman-cloud
      version: "0.12.x" # pin version thực tế sau khi nhóm chọn
      sourceRef:
        kind: HelmRepository
        name: cnpg
        namespace: platform-system
```

> Plugin này thường cần cert-manager. Nếu cụm của bạn chưa có cert-manager, thêm `platform/cert-manager/` trước hoặc dùng cách cài phù hợp với version CNPG mà nhóm chọn.

---

## 11. PostgreSQL cluster manifest

### 11.1 Namespace database

`platform/cloudnativepg/cluster/namespace.yaml`

```yaml
apiVersion: v1
kind: Namespace
metadata:
  name: sagelms-data
  labels:
    app.kubernetes.io/part-of: sagelms
    sagelms.io/tier: data
```

### 11.2 DB credentials

Nên lưu secret thật ở Google Secret Manager, sau đó ESO sync sang Kubernetes Secret.

Secret names gợi ý trong Google Secret Manager:

```text
sagelms-devsecops-cnpg-app-username
sagelms-devsecops-cnpg-app-password
sagelms-devsecops-cnpg-superuser-password
```

Kubernetes Secret mong muốn:

```text
sagelms-postgres-app-secret
sagelms-postgres-superuser-secret
```

Ví dụ ExternalSecret:

```yaml
apiVersion: external-secrets.io/v1beta1
kind: ExternalSecret
metadata:
  name: sagelms-postgres-app-secret
  namespace: sagelms-data
spec:
  refreshInterval: 1h
  secretStoreRef:
    name: gcp-secret-store
    kind: ClusterSecretStore
  target:
    name: sagelms-postgres-app-secret
    creationPolicy: Owner
    template:
      type: kubernetes.io/basic-auth
  data:
    - secretKey: username
      remoteRef:
        key: sagelms-devsecops-cnpg-app-username
    - secretKey: password
      remoteRef:
        key: sagelms-devsecops-cnpg-app-password
```

### 11.3 ObjectStore cho backup

Ví dụ theo hướng plugin-based. Kiểm tra lại schema đúng với version plugin đang dùng trước khi apply.

```yaml
apiVersion: barmancloud.cnpg.io/v1
kind: ObjectStore
metadata:
  name: sagelms-postgres-backup-store
  namespace: sagelms-data
spec:
  configuration:
    destinationPath: gs://sagelms-cnpg-backup-sagelms/sagelms-postgres
    wal:
      compression: gzip
    data:
      compression: gzip
  retentionPolicy: "30d"
```

Foundation hiện tại ưu tiên Workload Identity, không dùng JSON key. KSA dự kiến là `sagelms-data/sagelms-postgres`, map sang GSA `sagelms-devsecops-cnpg-sa@sagelms.iam.gserviceaccount.com`. Kiểm tra lại trường cấu hình credentials theo đúng version CloudNativePG/Barman plugin đang dùng trước khi apply.

### 11.4 PostgreSQL Cluster CR

```yaml
apiVersion: postgresql.cnpg.io/v1
kind: Cluster
metadata:
  name: sagelms-postgres
  namespace: sagelms-data
  labels:
    app.kubernetes.io/name: sagelms-postgres
    app.kubernetes.io/part-of: sagelms
    sagelms.io/component: database
spec:
  instances: 3

  imageName: ghcr.io/cloudnative-pg/postgresql:16

  primaryUpdateStrategy: supervised

  storage:
    size: 20Gi
    storageClass: premium-rwo

  enableSuperuserAccess: true
  superuserSecret:
    name: sagelms-postgres-superuser-secret

  bootstrap:
    initdb:
      database: sagelms
      owner: sagelms_app
      secret:
        name: sagelms-postgres-app-secret
      postInitSQL:
        - CREATE EXTENSION IF NOT EXISTS vector;
        - CREATE EXTENSION IF NOT EXISTS pgcrypto;

  plugins:
    - name: barman-cloud.cloudnative-pg.io
      isWALArchiver: true
      parameters:
        barmanObjectName: sagelms-postgres-backup-store

  monitoring:
    enablePodMonitor: true

  resources:
    requests:
      cpu: "500m"
      memory: "1Gi"
    limits:
      cpu: "2"
      memory: "4Gi"

  postgresql:
    parameters:
      max_connections: "200"
      shared_buffers: "256MB"
```

> Nếu `storageClass: premium-rwo` chưa có hoặc ngân sách thấp, đổi thành StorageClass thực tế của GKE cluster. Với database, nên ưu tiên SSD nếu có thể.

### 11.5 ScheduledBackup

```yaml
apiVersion: postgresql.cnpg.io/v1
kind: ScheduledBackup
metadata:
  name: sagelms-postgres-daily-backup
  namespace: sagelms-data
spec:
  schedule: "0 0 1 * * *" # 01:00 mỗi ngày, dạng cron có seconds tùy version
  backupOwnerReference: self
  cluster:
    name: sagelms-postgres
  method: plugin
  pluginConfiguration:
    name: barman-cloud.cloudnative-pg.io
```

> WAL archiving chạy liên tục qua plugin. ScheduledBackup tạo base backup định kỳ.

---

## 12. App services kết nối PostgreSQL

CloudNativePG sẽ tạo service nội bộ. App nên dùng read-write service:

```text
sagelms-postgres-rw.sagelms-data.svc.cluster.local
```

Biến môi trường cho app:

```text
DB_HOST=sagelms-postgres-rw.sagelms-data.svc.cluster.local
DB_PORT=5432
DB_NAME=sagelms
DB_USER=sagelms_app
DB_PASSWORD=<from secret>
```

Vì các app chạy ở namespace `sagelms-devsecops`, DB password nên được sync sang namespace app bằng ExternalSecret riêng, hoặc tạo một secret riêng cho từng service:

```text
auth-db-credentials
course-db-credentials
content-db-credentials
progress-db-credentials
assessment-db-credentials
ai-tutor-db-credentials
```

Nếu MVP dùng chung DB user `sagelms_app`, vẫn nên ghi rõ post-MVP có thể tách user per service.

---

## 13. Migration strategy với CloudNativePG

Thiết kế hiện tại:

| Service | Migration tool |
|---|---|
| Java services | Flyway |
| Python AI Tutor | Alembic |

Khi dùng CloudNativePG, migration không đổi về logic. Chỉ đổi endpoint DB.

### 13.1 Thứ tự migration

```text
1. CloudNativePG cluster Ready
2. pgvector extension đã tạo
3. App DB credentials sẵn sàng
4. Chạy Flyway cho Java services
5. Chạy Alembic cho ai-tutor-service
6. Verify đủ 6 schema và 15 bảng
```

### 13.2 Quy tắc an toàn

```text
[ ] PR thay đổi entity/schema phải kèm migration.
[ ] Không sửa migration đã chạy trên môi trường DevSecOps.
[ ] Trước migration quan trọng phải có backup mới.
[ ] Nếu breaking change, dùng expand-and-contract strategy.
[ ] Migration job phải có log và artifact/evidence khi demo.
```

---

## 14. Backup/WAL/PITR strategy

### 14.1 Khái niệm

| Thành phần | Vai trò |
|---|---|
| Base backup | Ảnh chụp vật lý của database tại một thời điểm. |
| WAL archive | Nhật ký thay đổi sau base backup. |
| PITR | Point-in-Time Recovery, khôi phục về một thời điểm cụ thể. |
| Restore drill | Thực hành restore để chứng minh backup dùng được. |

### 14.2 Chính sách đề xuất cho đồ án

```text
Base backup: 1 lần/ngày
WAL archive: liên tục
Retention: 7-30 ngày tùy ngân sách
Restore drill: ít nhất 1 lần trước demo
Backup storage: Google Cloud Storage ngoài cluster
```

### 14.3 RPO/RTO mục tiêu cho đồ án

| Chỉ số | Mục tiêu đồ án |
|---|---|
| RPO | Dưới 15 phút nếu WAL archive hoạt động ổn định. |
| RTO | 30-60 phút cho restore thủ công sang cluster mới. |

> Đây là mục tiêu demo/đồ án, không phải SLA production thật.

---

## 15. Restore runbook khi GKE cluster lỗi nặng

Trường hợp giả định:

```text
GKE cluster bị lỗi nặng hoặc bị xóa.
PostgreSQL pods/PVC không còn tin cậy.
Backup/WAL vẫn còn trong Google Cloud Storage.
```

### 15.1 Quy trình restore

```text
1. Dùng OpenTofu tạo lại GKE cluster hoặc tạo cluster mới.
2. Bootstrap FluxCD vào cluster mới.
3. FluxCD cài lại cert-manager nếu cần.
4. FluxCD cài lại CloudNativePG operator vào cnpg-system.
5. FluxCD cài lại Barman Cloud Plugin vào cnpg-system.
6. Tạo namespace sagelms-data.
7. Tạo secrets/Workload Identity để đọc GCS backup.
8. Apply restore Cluster CR trong sagelms-data.
9. CloudNativePG restore base backup + WAL archive từ GCS.
10. Kiểm tra cluster Ready.
11. Kiểm tra database sagelms, extension vector, 6 schema, 15 bảng.
12. Trỏ app services về service mới nếu tên service thay đổi.
13. Chạy smoke test: login, course query, quiz query, AI chunk query.
14. Ghi lại thời gian restore và lỗi phát sinh.
```

### 15.2 Restore Cluster CR ví dụ

```yaml
apiVersion: postgresql.cnpg.io/v1
kind: Cluster
metadata:
  name: sagelms-postgres-restore
  namespace: sagelms-data
spec:
  instances: 3

  imageName: ghcr.io/cloudnative-pg/postgresql:16

  storage:
    size: 20Gi
    storageClass: premium-rwo

  bootstrap:
    recovery:
      source: sagelms-postgres-backup
      # Nếu muốn PITR, mở phần recoveryTarget:
      # recoveryTarget:
      #   targetTime: "2026-05-18 10:30:00+07"

  externalClusters:
    - name: sagelms-postgres-backup
      plugin:
        name: barman-cloud.cloudnative-pg.io
        parameters:
          barmanObjectName: sagelms-postgres-backup-store
          serverName: sagelms-postgres
```

> Manifest restore có thể thay đổi tùy CloudNativePG/Barman plugin version. Luôn kiểm tra docs version đang dùng trước khi apply.

---

## 16. Monitoring và alerting cho PostgreSQL

### 16.1 Metrics cần theo dõi

| Metric | Ý nghĩa |
|---|---|
| PostgreSQL pod health | Pod primary/replica có Ready không. |
| Replication lag | Replica có bị trễ so với primary không. |
| Disk usage | PVC có gần đầy không. |
| Connections | Số connection hiện tại so với `max_connections`. |
| Backup success/failure | Backup gần nhất có thành công không. |
| WAL archive failure | WAL có đẩy ra GCS lỗi không. |
| Restart count | DB pod có restart bất thường không. |
| Query latency | Truy vấn có chậm không. |

### 16.2 Alert tối thiểu

```text
[ ] PostgreSQL primary down
[ ] No ready replica
[ ] Replication lag high
[ ] PVC usage > 80%
[ ] Backup failed
[ ] WAL archiving failed
[ ] Too many connections
[ ] PostgreSQL pod crashloop
```

### 16.3 Dashboard Grafana đề xuất

Dashboard nên có:

```text
Cluster status
Primary/replica status
CPU/memory
Disk usage
Connections
Replication lag
Transactions per second
Backup status
WAL archive status
Top slow queries nếu có exporter hỗ trợ
```

---

## 17. Kyverno policy cho CloudNativePG

Áp dụng policy vừa đủ, tránh làm khó triển khai ban đầu.

### 17.1 Ban đầu nên audit

```text
require resource requests/limits
require labels
disallow privileged containers
restrict hostPath
require runAsNonRoot nếu compatible
```

### 17.2 Trước demo có thể enforce

```text
CNPG pods phải có resource requests/limits
Không cho privileged containers
Không cho hostPath tùy tiện
Namespace sagelms-data chỉ cho phép workload database/platform được duyệt
```

Không nên enforce quá sớm policy phức tạp làm chặn operator hoặc database pods.

---

## 18. Security và secret management

### 18.1 Không commit secret

Không được commit:

```text
DB password
superuser password
GCS service account key
connection string có password
LLM API key
JWT secret
```

### 18.2 Secret nên nằm ở đâu?

| Secret | Nơi lưu nguồn | K8s target |
|---|---|---|
| DB app username/password | Google Secret Manager | `sagelms-postgres-app-secret` |
| DB superuser password | Google Secret Manager | `sagelms-postgres-superuser-secret` |
| GCS backup credentials | Workload Identity hoặc Secret Manager | `cnpg-backup-gcp-credentials` nếu cần key |
| App DB credentials | Google Secret Manager | Secret trong `sagelms-devsecops` |

### 18.3 Ưu tiên Workload Identity

Production-oriented nên ưu tiên:

```text
Kubernetes ServiceAccount
→ Google Service Account bằng Workload Identity
→ quyền ghi/đọc GCS bucket backup
```

Nếu dùng JSON key cho demo, phải ghi rõ là giải pháp đơn giản hóa và cần rotate/xóa sau demo.

---

## 19. Thay đổi trong kế hoạch tổng thể

### 19.1 Stack sau khi thay đổi

Thay dòng:

```text
Database: Cloud SQL PostgreSQL + pgvector
```

thành:

```text
Database: CloudNativePG trên GKE + PostgreSQL 16 + pgvector
Database backup: Google Cloud Storage + base backup + WAL archive/PITR
```

### 19.2 Hạ tầng OpenTofu sau khi thay đổi

Bỏ hoặc tắt module:

```text
cloud-sql
```

Thêm hoặc mở rộng module:

```text
storage/cnpg-backup-bucket
iam/cnpg-backup-service-account
workload-identity/cnpg-backup
```

### 19.3 Runtime/GitOps sau khi thay đổi

Bổ sung:

```text
platform/cloudnativepg/operator
platform/cloudnativepg/barman-plugin
platform/cloudnativepg/cluster
platform/cloudnativepg/restore
```

---

## 20. Thứ tự triển khai khuyến nghị

Trạng thái sau lần chạy ngày 2026-05-18: cloud chưa có dữ liệu nên Cloud SQL đã được thay bằng CloudNativePG trực tiếp. Các bước foundation/runtime dưới đây đã chạy thủ công để unblock triển khai; nếu nhóm muốn bám GitOps-first tuyệt đối, cần chuyển các Helm install/manifest runtime này vào FluxCD ở bước hardening tiếp theo.

### Phase 1 — Cloud foundation

Owner: Thắng

```text
[x] Bỏ/tắt Cloud SQL module trong OpenTofu.
[x] Tạo GCS bucket cho CNPG backup.
[x] Tạo Google Service Account cho backup.
[x] Cấp IAM tối thiểu trên bucket.
[x] Cấu hình Workload Identity cho KSA `sagelms-data/sagelms-postgres`.
[x] Tạo lại GKE node pool trước khi deploy runtime database.
[x] Output bucket name, GSA email, Workload Identity pool.
```

### Phase 2 — Install platform components

Owner: Member 3

```text
[x] Cài cert-manager nếu Barman Plugin cần.
[x] Cài CloudNativePG operator vào cnpg-system bằng Helm thủ công.
[x] Cài Barman Cloud Plugin vào cnpg-system bằng Helm thủ công.
[x] Kiểm tra CRDs và operator health.
[ ] Chuyển Helm install sang FluxCD HelmRelease nếu cần bám GitOps-first.
```

### Phase 3 — Deploy PostgreSQL cluster

Owner: Member 3 + Thắng

```text
[x] Tạo namespace sagelms-data.
[x] Tạo ExternalSecret cho DB credentials.
[x] Tạo ObjectStore cho GCS backup.
[x] Tạo Cluster CR sagelms-postgres.
[x] Chờ cluster Ready.
[x] Kiểm tra service sagelms-postgres-rw.
[x] Kiểm tra extension vector và pgcrypto.
```

### Phase 4 — Migration và app integration

Owner: Member 1/2 phối hợp Nhóm A

```text
[ ] Cập nhật DB_HOST cho app services.
[ ] Chạy Flyway migrations cho Java services.
[ ] Chạy Alembic migration cho ai-tutor-service.
[ ] Verify 6 schemas, 15 tables.
[ ] Chạy smoke test auth/course/assessment/ai_tutor.
```

### Phase 5 — Backup/restore hardening

Owner: Thắng + Member 3

```text
[x] Bật ScheduledBackup.
[x] Kiểm tra WAL archive vào GCS.
[ ] Thực hiện restore drill vào cluster/namespace restore.
[ ] Ghi RTO/RPO ước lượng.
[ ] Bổ sung dashboard/alert.
[x] Viết runbook thao tác thủ công hiện tại.
```

---

## 21. Lệnh kiểm tra hữu ích

### 21.1 Kiểm tra operator

```bash
kubectl get pods -n cnpg-system
kubectl get deployments -n cnpg-system
kubectl get crds | grep cnpg
```

### 21.2 Kiểm tra PostgreSQL cluster

```bash
kubectl get cluster -n sagelms-data
kubectl get pods -n sagelms-data
kubectl get svc -n sagelms-data
kubectl describe cluster sagelms-postgres -n sagelms-data
```

### 21.3 Kiểm tra PVC

```bash
kubectl get pvc -n sagelms-data
kubectl describe pvc -n sagelms-data
```

### 21.4 Kiểm tra backup

```bash
kubectl get backup -n sagelms-data
kubectl get scheduledbackup -n sagelms-data
```

### 21.5 Port-forward để kiểm tra DB

```bash
kubectl port-forward -n sagelms-data svc/sagelms-postgres-rw 5432:5432
psql "host=127.0.0.1 port=5432 dbname=sagelms user=sagelms_app password=<password>"
```

### 21.6 Query kiểm tra extension/schema

```sql
SELECT extname FROM pg_extension WHERE extname IN ('vector', 'pgcrypto');

SELECT schema_name
FROM information_schema.schemata
WHERE schema_name IN ('auth', 'course', 'content', 'progress', 'assessment', 'ai_tutor');

SELECT table_schema, table_name
FROM information_schema.tables
WHERE table_schema IN ('auth', 'course', 'content', 'progress', 'assessment', 'ai_tutor')
ORDER BY table_schema, table_name;
```

---

## 22. Checklist nghiệm thu

### 22.1 Cloud foundation

```text
[x] Cloud SQL đã được thay thế bằng CloudNativePG trong kế hoạch.
[x] OpenTofu không tạo Cloud SQL nữa hoặc Cloud SQL module được disable.
[x] GCS bucket backup được tạo bằng OpenTofu.
[x] Bucket không public và có versioning/lifecycle.
[x] Service account backup có quyền tối thiểu.
[x] Có Workload Identity hoặc phương án credential rõ ràng.
```

### 22.2 CloudNativePG runtime

```text
[x] Namespace cnpg-system tồn tại.
[x] CloudNativePG operator Ready.
[x] Barman Cloud Plugin Ready nếu dùng plugin-based backup.
[x] Namespace sagelms-data tồn tại.
[x] PostgreSQL cluster sagelms-postgres Ready.
[x] Có service sagelms-postgres-rw.
[x] Có PVC cho PostgreSQL.
[x] PostgreSQL 16 chạy ổn định.
[x] Extension vector đã bật.
[x] Extension pgcrypto đã bật.
```

### 22.3 Data safety

```text
[x] Base backup chạy thành công.
[x] WAL archive được đẩy ra GCS.
[x] Có retention policy.
[ ] Có restore manifest mẫu.
[ ] Có restore runbook đầy đủ cho restore drill.
[ ] Đã thực hiện restore drill tối thiểu.
[ ] Có ghi RTO/RPO ước lượng.
```

### 22.4 App integration

```text
[ ] App services kết nối DB qua sagelms-postgres-rw.sagelms-data.svc.cluster.local.
[ ] DB credentials không hardcode.
[ ] Flyway migrations chạy thành công.
[ ] Alembic migration chạy thành công.
[ ] 6 schema và 15 bảng được tạo.
[ ] Auth/course/quiz/ai_tutor smoke test pass.
```

### 22.5 Observability

```text
[ ] ServiceMonitor/PodMonitor cho PostgreSQL hoạt động.
[ ] Grafana có dashboard PostgreSQL cơ bản.
[ ] Có alert backup fail.
[ ] Có alert WAL archive fail.
[ ] Có alert PVC usage cao.
[ ] Có alert primary down hoặc replica unavailable.
```

---

## 23. Rủi ro và phương án giảm thiểu

| Rủi ro | Ảnh hưởng | Giảm thiểu |
|---|---|---|
| GKE cluster lỗi nặng | App và DB cùng bị ảnh hưởng | Backup/WAL ra GCS, restore sang cluster mới. |
| PVC bị xóa | Mất dữ liệu trên volume | Không coi PVC là backup; dùng object store backup. |
| WAL archive lỗi | RPO tăng, mất dữ liệu sau base backup | Alert WAL archive failure, kiểm tra định kỳ. |
| Backup không restore được | Backup vô dụng | Restore drill bắt buộc trước demo. |
| Operator upgrade gây switchover | Có thể downtime ngắn | Pin version, đọc release notes, dùng maintenance window. |
| Thiếu resource node | DB chậm hoặc evict pod | Requests/limits, node pool phù hợp, không overcommit. |
| Secret lộ trong Git | Rủi ro bảo mật | ESO + Secret Manager, Gitleaks PR scan. |

---

## 24. Cách giải thích khi bảo vệ

Có thể trình bày như sau:

> Ban đầu kế hoạch sử dụng Cloud SQL PostgreSQL để giảm độ phức tạp vận hành. Sau khi điều chỉnh, nhóm chọn CloudNativePG để triển khai PostgreSQL theo hướng cloud-native và GitOps-native ngay trong GKE. Nhóm nhận thức rằng khi database chạy trong cùng cluster, database sẽ phụ thuộc vào failure domain của GKE. Vì vậy nhóm không coi PVC là lớp bảo vệ cuối cùng, mà cấu hình base backup và WAL archive ra Google Cloud Storage. Khi cluster lỗi nặng, nhóm có thể dựng lại GKE bằng OpenTofu, cài lại CloudNativePG bằng FluxCD và restore database từ GCS backup/WAL archive. Cách này giúp vừa chứng minh được stateful workload trên Kubernetes, vừa có chiến lược bảo vệ dữ liệu rõ ràng.

---

## 25. Tài liệu tham khảo chính thức

- CloudNativePG Documentation: https://cloudnative-pg.io/documentation/
- CloudNativePG Backup: https://cloudnative-pg.io/documentation/current/backup/
- CloudNativePG Recovery: https://cloudnative-pg.io/documentation/current/recovery/
- CloudNativePG Helm Charts: https://github.com/cloudnative-pg/charts
- Barman Cloud Plugin: https://cloudnative-pg.io/plugin-barman-cloud/docs/intro/
- Google Cloud — Deploy PostgreSQL to GKE using CloudNativePG: https://docs.cloud.google.com/kubernetes-engine/docs/tutorials/stateful-workloads/cloudnativepg

---

## 26. Tóm tắt việc Thắng cần làm

Vì Thắng phụ trách Cloud/IaC + Platform Foundation, phần việc chính là:

```text
1. Cập nhật kế hoạch: thay Cloud SQL bằng CloudNativePG.
2. Disable/remove OpenTofu module Cloud SQL.
3. Thêm OpenTofu module tạo GCS bucket backup.
4. Thêm IAM/GSA/Workload Identity cho CNPG backup.
5. Đảm bảo GKE/node pool đủ tài nguyên cho PostgreSQL.
6. Bàn giao bucket name, GSA email, Workload Identity config cho Member 3.
7. Review manifests CloudNativePG do Member 3 tạo.
8. Kiểm tra backup/WAL archive có ghi ra GCS.
9. Tham gia restore drill và ghi RTO/RPO.
10. Cập nhật báo cáo/slide bảo vệ về trade-off CloudNativePG.
```
