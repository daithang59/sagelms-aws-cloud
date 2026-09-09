# Tổng hợp Kubernetes manifests triển khai SageLMS services lên GKE

Tài liệu này tổng hợp phần việc đã thực hiện để chuẩn bị triển khai các workload ứng dụng SageLMS lên GKE bằng Kubernetes YAML/Kustomize. Nội dung tập trung vào ý nghĩa các file đã tạo/chỉnh, cách chúng liên kết với nhau, điều kiện cần trước khi apply và các bước kiểm tra cơ bản.

## 1. Mục tiêu

Mục tiêu của phần việc này là bổ sung bộ manifest Kubernetes cho các service ứng dụng SageLMS theo hướng:

- Có Kustomize base dùng lại được.
- Có overlay riêng cho môi trường `devsecops` trên GKE.
- Không commit plaintext secret vào Git.
- Dùng External Secrets Operator để lấy secret từ Google Secret Manager.
- Deploy được các workload chính: `web`, `gateway`, backend services và `worker`.
- Không deploy `ai-tutor-service` vì module này chưa thuộc phạm vi hiện tại.
- Có health check, resource requests/limits và security context cơ bản.

## 2. Phạm vi service hiện tại

Các service được đưa vào manifest:

| Service | Loại workload | Port container | Có Kubernetes Service? | Expose public? |
|---|---|---:|---|---|
| `web` | React static app chạy qua Nginx | 8080 | Có | Có, qua Ingress |
| `gateway` | Spring Cloud Gateway | 8080 | Có | Có, qua Ingress |
| `auth-service` | Spring Boot API | 8081 | Có | Không |
| `course-service` | Spring Boot API | 8082 | Có | Không |
| `content-service` | Spring Boot API | 8083 | Có | Không |
| `progress-service` | Spring Boot API | 8084 | Có | Không |
| `assessment-service` | Spring Boot API | 8085 | Có | Không |
| `worker` | Background worker | Không mở HTTP port | Không | Không |

Ghi chú: `ai-tutor-service` không được đưa vào Kustomize base/overlay ở giai đoạn này.

## 3. Cấu trúc manifest sau khi bổ sung

```text
infra/k8s/
├── base/
│   ├── namespace.yaml
│   ├── kustomization.yaml
│   └── apps/
│       ├── kustomization.yaml
│       ├── gateway/
│       ├── auth-service/
│       ├── course-service/
│       ├── content-service/
│       ├── progress-service/
│       ├── assessment-service/
│       ├── worker/
│       └── web/
└── devsecops/
    ├── namespaces.yaml
    ├── cnpg-foundation.yaml
    ├── kustomization.yaml
    └── apps/
        ├── kustomization.yaml
        ├── app-shared-externalsecret.yaml
        ├── ingress.yaml
        └── README.md
```

## 4. Ý nghĩa các nhóm file đã tạo

### 4.1. `infra/k8s/base/namespace.yaml`

File này tạo namespace mặc định cho base:

```text
sagelms-dev
```

Ý nghĩa:

- Giúp `infra/k8s/base` tự render được bằng Kustomize.
- Dành cho môi trường dev/staging cũ hoặc kiểm thử local nếu cần.
- Overlay `devsecops` sẽ override namespace thành `sagelms-devsecops`.

### 4.2. `infra/k8s/base/kustomization.yaml`

File này gom các manifest base:

```yaml
resources:
  - namespace.yaml
  - apps
```

Ý nghĩa:

- Là entrypoint khi render toàn bộ application base.
- Trỏ vào `apps/` để gom các service workload.

Lệnh kiểm tra:

```powershell
kubectl kustomize infra\k8s\base
```

### 4.3. `infra/k8s/base/apps/kustomization.yaml`

File này gom các service ứng dụng:

```yaml
resources:
  - gateway
  - auth-service
  - course-service
  - content-service
  - progress-service
  - assessment-service
  - worker
  - web
```

Ý nghĩa:

- Là base chung cho toàn bộ workload ứng dụng.
- Không chứa cấu hình môi trường GKE cụ thể như Ingress, imagePullSecret hoặc ExternalSecret shared.

## 5. File trong từng service base

Mỗi service HTTP có các file:

```text
kustomization.yaml
serviceaccount.yaml
configmap.yaml
deployment.yaml
service.yaml
```

Riêng `worker` không có `service.yaml` vì không nhận traffic HTTP nội bộ.

### 5.1. `kustomization.yaml`

Ý nghĩa:

- Gom các manifest của riêng service đó.
- Giúp service có thể render độc lập nếu cần debug.

Ví dụ:

```text
infra/k8s/base/apps/auth-service/kustomization.yaml
```

### 5.2. `serviceaccount.yaml`

Ý nghĩa:

- Tạo Kubernetes ServiceAccount riêng cho từng workload.
- Tách identity theo service, thuận tiện nếu sau này cần Workload Identity hoặc RBAC riêng.
- Trong overlay `devsecops`, ServiceAccount được patch thêm `imagePullSecrets` để pull image từ Harbor private registry.

Ví dụ resource:

```text
auth-service
course-service
gateway
web
worker
```

### 5.3. `configmap.yaml`

Ý nghĩa:

- Chứa cấu hình non-secret.
- Không chứa password, JWT secret, internal secret.
- Các service Spring Boot đọc các biến này qua environment variables.

Một số cấu hình quan trọng:

- `DB_HOST=sagelms-postgres-rw.sagelms-data.svc.cluster.local`
- `DB_PORT=5432`
- `DB_NAME=sagelms`
- `SPRING_PROFILES_ACTIVE=gke`
- Gateway trỏ service nội bộ qua DNS Kubernetes:
  - `AUTH_SERVICE_HOST=auth-service`
  - `COURSE_SERVICE_HOST=course-service`
  - `CONTENT_SERVICE_HOST=content-service`
  - `PROGRESS_SERVICE_HOST=progress-service`
  - `ASSESSMENT_SERVICE_HOST=assessment-service`

### 5.4. `deployment.yaml`

Ý nghĩa:

- Tạo Kubernetes Deployment cho workload.
- Cấu hình image, port, env, health check, resource và security.

Các điểm chung:

- `replicas: 1` để tiết kiệm tài nguyên môi trường demo/devsecops.
- `revisionHistoryLimit: 3` để rollback rollout cơ bản.
- `automountServiceAccountToken: false` để pod không tự mount token Kubernetes nếu app không cần gọi Kubernetes API.
- `seccompProfile: RuntimeDefault`.
- `allowPrivilegeEscalation: false`.
- `runAsNonRoot: true`.
- `capabilities.drop: [ALL]`.

Các service Java chạy với user/group:

```yaml
runAsUser: 10001
runAsGroup: 10001
```

Service `web` dùng image Nginx unprivileged, chạy với user/group:

```yaml
runAsUser: 101
runAsGroup: 101
```

Health check:

- Spring Boot services dùng `/actuator/health`.
- Web dùng `/health`.
- Worker chưa có probe vì hiện là headless worker, không có HTTP health endpoint.

Secret references:

- Backend cần database dùng `db-app-secret`.
- Gateway/auth/course/content dùng thêm `app-shared-secret`.
- `progress-service` và `assessment-service` hiện chỉ cần DB theo `application.yml` hiện tại.

### 5.5. `service.yaml`

Ý nghĩa:

- Tạo `ClusterIP Service` để các pod khác gọi nội bộ qua Kubernetes DNS.
- Chỉ các service nhận traffic HTTP mới có Service.

Ví dụ:

```text
http://auth-service:8081
http://course-service:8082
http://content-service:8083
http://progress-service:8084
http://assessment-service:8085
http://gateway:8080
```

`worker` không có Service vì không nhận request HTTP.

## 6. Overlay DevSecOps

### 6.1. `infra/k8s/devsecops/namespaces.yaml`

Đã bổ sung namespace:

```text
sagelms-devsecops
```

File này hiện tạo 3 namespace:

- `sagelms-devsecops`: workload ứng dụng.
- `sagelms-data`: PostgreSQL/CloudNativePG runtime.
- `cnpg-system`: CloudNativePG operator/plugin.

### 6.2. `infra/k8s/devsecops/apps/kustomization.yaml`

Đây là entrypoint deploy ứng dụng lên môi trường DevSecOps:

```powershell
kubectl apply -k infra\k8s\devsecops\apps
```

Nội dung chính:

- Override namespace thành `sagelms-devsecops`.
- Include app base từ `../../base/apps`.
- Include `app-shared-externalsecret.yaml`.
- Include `ingress.yaml`.
- Set image `harbor.sagelms.id.vn/sagelms-app/<service>:dev`.
- Patch `imagePullSecrets` vào tất cả ServiceAccount.
- Patch GKE NEG annotation cho `web` và `gateway`.

Patch image pull secret:

```yaml
imagePullSecrets:
  - name: harbor-pull-secret
```

Ý nghĩa:

- Nếu Harbor là private registry, kubelet dùng secret này để pull image.
- Secret thật không được commit vào Git; tạo bằng `kubectl create secret docker-registry`.

### 6.3. `infra/k8s/devsecops/apps/app-shared-externalsecret.yaml`

File này tạo ExternalSecret:

```text
app-shared-secret
```

Secret này lấy dữ liệu từ Google Secret Manager thông qua:

```text
ClusterSecretStore/gcpsm-sagelms-devsecops
```

Các key được map:

| Kubernetes Secret key | Google Secret Manager key |
|---|---|
| `JWT_SECRET` | `sagelms-devsecops-jwt-secret` |
| `GATEWAY_SHARED_SECRET` | `sagelms-devsecops-gateway-shared-secret` |
| `INTERNAL_API_SECRET` | `sagelms-devsecops-internal-api-secret` |

Ý nghĩa:

- `JWT_SECRET`: gateway và auth-service dùng để xử lý JWT trong MVP.
- `GATEWAY_SHARED_SECRET`: auth/course/content dùng để xác thực request nội bộ từ gateway.
- `INTERNAL_API_SECRET`: course/content dùng cho gọi nội bộ giữa service.

### 6.4. `infra/k8s/devsecops/apps/ingress.yaml`

File này tạo GKE Ingress:

```text
sagelms-ingress
```

Routing:

```text
/api -> gateway:8080
/   -> web:80
```

Ý nghĩa:

- Người dùng truy cập web qua `/`.
- Frontend gọi API tương đối `/api/v1/...`.
- Traffic API được route đến gateway.
- Backend service nội bộ không expose public.

Ingress class:

```yaml
ingressClassName: gce
```

Ghi chú:

- Hiện chưa cấu hình domain/TLS trong file này.
- `allow-http: "true"` phù hợp demo ban đầu. Khi có domain/cert, nên bổ sung HTTPS/TLS hoặc ManagedCertificate.

### 6.5. `infra/k8s/devsecops/apps/README.md`

File này là runbook ngắn cho overlay app:

- Phạm vi workload deploy.
- Điều kiện trước khi apply.
- Cách tạo `harbor-pull-secret`.
- Lệnh render/apply.
- Lệnh kiểm tra rollout, pod, service, ingress.
- Lưu ý runtime cho gateway route progress/assessment và Redis của worker.

## 7. File đã chỉnh ngoài manifest

### 7.1. `apps/web/Dockerfile`

Đã bổ sung:

```dockerfile
ARG VITE_API_URL=/api/v1
ENV VITE_API_URL=$VITE_API_URL
```

Ý nghĩa:

- Vite build frontend sẽ bake API base URL vào static bundle tại build time.
- Nếu không set, code frontend fallback về `http://localhost:8080/api/v1`, không phù hợp khi chạy trong GKE/Ingress.
- Giá trị `/api/v1` giúp frontend gọi API cùng domain, để Ingress route `/api` về gateway.

Nếu sau này tách domain API riêng, có thể build image với:

```powershell
docker build --build-arg VITE_API_URL=https://api.example.com/api/v1 -t ...
```

### 7.2. `infra/k8s/README.md`

Đã cập nhật mô tả layout:

- `base/` hiện đã có app workloads.
- `devsecops/apps/` là overlay deploy ứng dụng.
- Foundation và app apply riêng.

### 7.3. `infra/k8s/devsecops/README.md`

Đã cập nhật:

- Bổ sung namespace `sagelms-devsecops`.
- Bổ sung thư mục `apps/`.
- Ghi rõ `apps/` deploy web/gateway/backend/worker sau khi foundation/database/secret store sẵn sàng.

## 8. Secret và cấu hình nhạy cảm

Không có plaintext secret được commit trong manifest.

Các secret cần có trước khi apply app:

### 8.1. Database secret

Đã có trong `infra/k8s/devsecops/cnpg-foundation.yaml`:

```text
db-app-secret
```

Key trong Kubernetes Secret:

```text
DB_USER
DB_PASSWORD
```

Các service dùng:

- `auth-service`
- `course-service`
- `content-service`
- `progress-service`
- `assessment-service`

### 8.2. Shared app secret

Tạo bởi `infra/k8s/devsecops/apps/app-shared-externalsecret.yaml`:

```text
app-shared-secret
```

Key:

```text
JWT_SECRET
GATEWAY_SHARED_SECRET
INTERNAL_API_SECRET
```

Các service dùng:

- `gateway`
- `auth-service`
- `course-service`
- `content-service`

### 8.3. Harbor pull secret

Không tạo bằng YAML vì chứa credential thật.

Tạo thủ công:

```powershell
kubectl create secret docker-registry harbor-pull-secret `
  --namespace sagelms-devsecops `
  --docker-server=harbor.sagelms.id.vn `
  --docker-username="<robot-account>" `
  --docker-password="<robot-password>"
```

## 9. Kiểm tra đã thực hiện

Đã render Kustomize thành công:

```powershell
kubectl kustomize infra\k8s\base
kubectl kustomize infra\k8s\devsecops
kubectl kustomize infra\k8s\devsecops\apps
```

Kết quả render `infra/k8s/devsecops/apps`:

```text
ConfigMap: 7
Deployment: 8
ExternalSecret: 1
Ingress: 1
Service: 7
ServiceAccount: 8
```

Đã kiểm tra Dockerfile web:

```powershell
docker build --check -f apps/web/Dockerfile apps/web
```

Kết quả:

```text
Check complete, no warnings found.
```

Chưa chạy được `kubectl apply --dry-run=client` vì kubectl cố truy cập GKE OpenAPI và `gke-gcloud-auth-plugin` cần ghi vào thư mục gcloud config trong user profile, bị sandbox chặn quyền. Đây là giới hạn môi trường chạy lệnh, không phải lỗi render Kustomize.

## 10. Điều kiện cần trước khi apply thật lên GKE

Trước khi chạy:

```powershell
kubectl apply -k infra\k8s\devsecops\apps
```

cần đảm bảo:

```text
[ ] GKE kubeconfig hoạt động.
[ ] Namespace/foundation đã apply: infra/k8s/devsecops.
[ ] External Secrets Operator đã Ready.
[ ] ClusterSecretStore gcpsm-sagelms-devsecops đã Ready.
[ ] CloudNativePG runtime đã tạo PostgreSQL service sagelms-postgres-rw.sagelms-data.svc.cluster.local.
[ ] Google Secret Manager có đủ các secret app/database.
[ ] Image các service đã build và push lên harbor.sagelms.id.vn/sagelms-app.
[ ] harbor-pull-secret đã tồn tại trong namespace sagelms-devsecops nếu Harbor private.
[ ] Redis endpoint đã có nếu muốn worker chạy thật.
```

## 11. Lệnh apply khuyến nghị

Apply foundation:

```powershell
kubectl apply -k infra\k8s\devsecops
```

Apply CloudNativePG runtime:

```powershell
kubectl apply -k infra\k8s\devsecops\cloudnativepg-runtime
```

Apply app workloads:

```powershell
kubectl apply -k infra\k8s\devsecops\apps
```

Kiểm tra:

```powershell
kubectl get pods -n sagelms-devsecops
kubectl get svc -n sagelms-devsecops
kubectl get ingress -n sagelms-devsecops
kubectl get externalsecret -n sagelms-devsecops
```

Rollout:

```powershell
kubectl rollout status deployment/gateway -n sagelms-devsecops
kubectl rollout status deployment/auth-service -n sagelms-devsecops
kubectl rollout status deployment/course-service -n sagelms-devsecops
kubectl rollout status deployment/content-service -n sagelms-devsecops
kubectl rollout status deployment/progress-service -n sagelms-devsecops
kubectl rollout status deployment/assessment-service -n sagelms-devsecops
kubectl rollout status deployment/worker -n sagelms-devsecops
kubectl rollout status deployment/web -n sagelms-devsecops
```

Port-forward test:

```powershell
kubectl port-forward svc/gateway 8080:8080 -n sagelms-devsecops
curl http://localhost:8080/actuator/health
```

```powershell
kubectl port-forward svc/web 3000:80 -n sagelms-devsecops
curl http://localhost:3000/health
```

## 12. Lưu ý và rủi ro còn lại

### 12.1. Gateway route cho progress/assessment

Trong `services/gateway/src/main/resources/application.yml`, route `progress-service` và `assessment-service` hiện đang comment. Vì vậy:

- Pod/service của `progress-service` và `assessment-service` có thể deploy.
- Nhưng gateway chưa route public API đến chúng cho tới khi bật route trong gateway config/source.

Chỉ nên bật route khi backend tương ứng đã có API cần expose và đã test.

### 12.2. Worker và Redis

`worker` hiện dùng:

```text
REDIS_HOST=redis
REDIS_PORT=6379
```

Nếu Redis không chạy với service name `redis` trong namespace `sagelms-devsecops`, worker có thể lỗi kết nối. Khi dùng Memorystore hoặc Redis namespace khác, cần patch ConfigMap/overlay.

### 12.3. Ingress HTTPS/domain

Ingress hiện phục vụ demo HTTP cơ bản. Khi có domain thật, nên bổ sung:

- Static IP.
- ManagedCertificate hoặc TLS secret.
- Annotation/cấu hình HTTPS redirect nếu cần.

### 12.4. Image tag

Overlay hiện dùng `newTag: dev`. Khi CI/CD hoàn thiện, nên chuyển sang digest để deploy tái lập:

```yaml
images:
  - name: harbor.sagelms.id.vn/sagelms-app/auth-service
    digest: sha256:...
```

## 13. Kết luận

Phần manifest ứng dụng hiện đã có nền tảng đủ để deploy SageLMS services lên GKE theo Kustomize:

```text
Base manifests
-> DevSecOps overlay
-> ExternalSecret cho app secret
-> GKE Ingress web/gateway
-> Security/resource/health check cơ bản
-> Không deploy AI Tutor
```

Bước tiếp theo hợp lý là build/push image cho tất cả service, tạo đủ secret trong Google Secret Manager/Harbor pull secret, rồi apply lần lượt foundation, database runtime và app overlay để kiểm tra rollout thực tế.
