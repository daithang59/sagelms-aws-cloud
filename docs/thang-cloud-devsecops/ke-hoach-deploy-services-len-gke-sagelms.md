# Kế hoạch thực hiện: Viết Kubernetes YAML/Kustomize để triển khai SageLMS Microservices lên GKE

> **Phạm vi cá nhân:** Viết các file YAML/Kustomize để triển khai các service của hệ thống web microservices SageLMS lên Google Kubernetes Engine (GKE), kiểm tra các workload chạy ổn định, các service giao tiếp được với nhau, gateway/web truy cập được, và có tài liệu/debug evidence phục vụ nghiệm thu.

---

## 1. Mục tiêu công việc

Mục tiêu của phần việc này là xây dựng bộ Kubernetes manifests có thể triển khai toàn bộ hệ thống SageLMS lên GKE theo cách rõ ràng, dễ kiểm tra, dễ mở rộng và phù hợp với hướng DevSecOps/GitOps của dự án.

Kết quả cuối cùng cần đạt:

```text
[ ] Có cấu trúc thư mục deploy rõ ràng bằng Kustomize
[ ] Có YAML cho namespace, Deployment, Service, ConfigMap, ServiceAccount cho từng service
[ ] Có Secret reference, không commit plaintext secret vào Git
[ ] Có Ingress hoặc phương án expose gateway/web ra ngoài
[ ] Các pod chạy được trên GKE, không CrashLoopBackOff
[ ] Các service có readinessProbe/livenessProbe
[ ] Các service có resource requests/limits
[ ] Các service có securityContext cơ bản
[ ] Các service giao tiếp được với nhau qua Kubernetes DNS
[ ] Gateway/web truy cập được từ bên ngoài hoặc qua port-forward khi demo
[ ] Có README/runbook hướng dẫn deploy, kiểm tra, debug và rollback cơ bản
```

---

## 2. Phạm vi trách nhiệm

### 2.1. Những việc thuộc phạm vi của tôi

Tôi phụ trách phần **Kubernetes application deployment** cho các service của SageLMS.

Cụ thể gồm:

| Nhóm việc | Nội dung |
|---|---|
| Cấu trúc deploy | Tạo thư mục `deploy/base` và `deploy/overlays/devsecops` |
| Namespace | Tạo namespace chạy app, ví dụ `sagelms-devsecops` |
| Deployment | Viết Deployment cho gateway, backend services, worker, web |
| Service | Viết ClusterIP Service cho các service nhận traffic nội bộ |
| ConfigMap | Tách cấu hình non-secret ra ConfigMap |
| Secret reference | Tham chiếu Kubernetes Secret/ExternalSecret, không ghi secret thật vào Git |
| ServiceAccount | Tạo ServiceAccount riêng cho từng service hoặc theo nhóm service |
| Health check | Cấu hình readinessProbe/livenessProbe |
| Resource | Cấu hình CPU/memory requests và limits |
| Security | Cấu hình securityContext cơ bản |
| Ingress | Expose gateway/web nếu cần truy cập ngoài cluster |
| Kustomize | Quản lý base và overlay cho môi trường GKE/devsecops |
| Validation | Deploy thử, kiểm tra rollout, log, service DNS, health endpoint |
| Runbook | Viết tài liệu deploy/debug/rollback |

### 2.2. Những việc không thuộc phạm vi chính

Các phần sau không phải trách nhiệm chính của tôi, nhưng cần phối hợp để lấy đầu vào:

| Phần việc | Owner/phối hợp | Tôi cần gì từ họ |
|---|---|---|
| GKE cluster, VPC, IAM, Workload Identity | Cloud/IaC Owner | Cluster name, region, kubeconfig, namespace convention, service account info |
| Dockerfile và container image | Artifact/Supply Chain Owner | Image name, tag/digest, exposed port, health endpoint |
| Harbor/registry | Artifact/Supply Chain Owner | Registry domain, project name, image pull secret nếu private |
| GitHub Actions/GitOps update | CI/CD Owner | Format cập nhật image tag/digest vào overlay |
| Database/Redis endpoint | Cloud/IaC Owner hoặc backend owner | Host, port, database name, secret name |
| App environment variables | Backend/frontend owner | Danh sách biến môi trường bắt buộc |

---

## 3. Danh sách service cần triển khai

Hệ thống SageLMS gồm các thành phần chính sau:

| Thành phần | Loại | Port dự kiến | Cần Service? | Expose ra ngoài? | Ghi chú |
|---|---:|---:|---|---|---|
| `web` | Frontend React | 80 hoặc 3000 | Có | Có | Người dùng truy cập UI |
| `gateway` | API Gateway | 8080 | Có | Có | Entry point cho backend API |
| `auth-service` | Spring Boot | 8081 | Có | Không | Xác thực, JWT, RBAC |
| `course-service` | Spring Boot | 8082 | Có | Không | Course, enrollment |
| `content-service` | Spring Boot | 8083 | Có | Không | Lesson/material metadata |
| `progress-service` | Spring Boot | 8084 | Có | Không | Theo dõi tiến độ học |
| `assessment-service` | Spring Boot | 8085 | Có | Không | Quiz, attempt, grading |
| `worker` | Background worker | Không cố định | Không bắt buộc | Không | Consume Redis queue |

Lưu ý phạm vi hiện tại: chưa triển khai `ai-tutor-service` vì dự án chưa có module AI Tutor. Nếu module này được phát triển sau, có thể bổ sung vào Kustomize base/overlay như một service riêng.

Nguyên tắc expose:

```text
Chỉ expose public:
- web
- gateway

Không expose public:
- auth-service
- course-service
- content-service
- progress-service
- assessment-service
- worker
```

---

## 4. Chiến lược triển khai

### 4.1. Không viết toàn bộ một lần

Cách làm tối ưu là triển khai theo từng lớp, bắt đầu từ service đơn giản và quan trọng nhất.

Thứ tự đề xuất:

```text
Phase 1: namespace + auth-service
Phase 2: gateway + auth-service
Phase 3: course/content/progress/assessment
Phase 4: worker
Phase 5: web + ingress
Phase 6: kiểm tra end-to-end và hoàn thiện runbook
```

Lý do:

- `auth-service` là service mẫu tốt để kiểm tra Deployment, Service, ConfigMap, Secret và health check.
- `gateway` cần auth-service để kiểm tra route và JWT flow.
- Các service LMS core có pattern gần giống nhau, có thể nhân rộng sau khi auth-service chạy ổn.
- `worker` có thể có thêm phụ thuộc vào Redis/database nên nên làm sau các service HTTP chính.
- `web` nên làm sau khi backend/gateway đã có endpoint để test.

---

## 5. Cấu trúc thư mục đề xuất

Tạo cấu trúc như sau:

```text
deploy/
├── base/
│   ├── namespace.yaml
│   ├── kustomization.yaml
│   ├── gateway/
│   │   ├── kustomization.yaml
│   │   ├── serviceaccount.yaml
│   │   ├── configmap.yaml
│   │   ├── deployment.yaml
│   │   └── service.yaml
│   ├── auth-service/
│   │   ├── kustomization.yaml
│   │   ├── serviceaccount.yaml
│   │   ├── configmap.yaml
│   │   ├── deployment.yaml
│   │   └── service.yaml
│   ├── course-service/
│   ├── content-service/
│   ├── progress-service/
│   ├── assessment-service/
│   ├── worker/
│   └── web/
└── overlays/
    └── devsecops/
        ├── kustomization.yaml
        ├── ingress.yaml
        ├── config-patch.yaml
        └── README.md
```

Nếu sau này tích hợp GitOps/FluxCD, overlay chính mà FluxCD theo dõi nên là:

```text
deploy/overlays/devsecops
```

---

## 6. Quy ước đặt tên Kubernetes resource

### 6.1. Namespace

```text
sagelms-devsecops
```

### 6.2. Deployment

```text
<service-name>
```

Ví dụ:

```text
auth-service
course-service
```

### 6.3. Service

Dùng cùng tên với service:

```text
auth-service
course-service
gateway
web
```

### 6.4. ConfigMap

```text
<service-name>-config
```

Ví dụ:

```text
auth-service-config
course-service-config
```

### 6.5. Secret

```text
<service-name>-secret
```

Ví dụ:

```text
auth-service-secret
```

### 6.6. ServiceAccount

```text
<service-name>
```

Ví dụ:

```text
auth-service
worker
```

---

## 7. Kubernetes YAML cần viết cho từng service

### 7.1. `namespace.yaml`

File:

```text
deploy/base/namespace.yaml
```

Nội dung mẫu:

```yaml
apiVersion: v1
kind: Namespace
metadata:
  name: sagelms-devsecops
  labels:
    app.kubernetes.io/part-of: sagelms
    app.kubernetes.io/managed-by: kustomize
```

---

### 7.2. `serviceaccount.yaml`

File mẫu:

```text
deploy/base/auth-service/serviceaccount.yaml
```

Nội dung mẫu:

```yaml
apiVersion: v1
kind: ServiceAccount
metadata:
  name: auth-service
  labels:
    app.kubernetes.io/name: auth-service
    app.kubernetes.io/part-of: sagelms
```

Nếu có dùng Workload Identity trên GKE, cần thêm annotation theo Google Service Account do người phụ trách GCP cung cấp:

```yaml
metadata:
  annotations:
    iam.gke.io/gcp-service-account: auth-service@sagelms-project.iam.gserviceaccount.com
```

---

### 7.3. `configmap.yaml`

File mẫu:

```text
deploy/base/auth-service/configmap.yaml
```

Nội dung mẫu:

```yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: auth-service-config
  labels:
    app.kubernetes.io/name: auth-service
    app.kubernetes.io/part-of: sagelms
data:
  SERVER_PORT: "8081"
  SPRING_PROFILES_ACTIVE: "gke"
  DB_HOST: "postgres"
  DB_PORT: "5432"
  DB_NAME: "sagelms"
  REDIS_HOST: "redis"
  REDIS_PORT: "6379"
  LOG_LEVEL: "INFO"
```

Lưu ý:

- `DB_PASSWORD`, `JWT_SECRET`, `REDIS_PASSWORD` không được để trong ConfigMap.
- Các giá trị endpoint thật của DB/Redis cần cập nhật theo hạ tầng thực tế.

---

### 7.4. Secret reference

Không commit file Secret chứa giá trị thật vào Git.

Trong Deployment chỉ reference:

```yaml
envFrom:
  - configMapRef:
      name: auth-service-config
  - secretRef:
      name: auth-service-secret
```

Có 2 cách tạo secret:

#### Cách 1: Demo nhanh bằng `kubectl create secret`

Ví dụ:

```bash
kubectl create secret generic auth-service-secret \
  --namespace sagelms-devsecops \
  --from-literal=DB_USER=sagelms \
  --from-literal=DB_PASSWORD='change-me' \
  --from-literal=JWT_SECRET='change-me'
```

#### Cách 2: Dùng External Secrets Operator

Nếu dự án đã dùng Google Secret Manager + External Secrets Operator, cần tạo `ExternalSecret` để đồng bộ secret từ GCP về Kubernetes Secret.

Ví dụ file:

```text
platform/external-secrets/auth-service-externalsecret.yaml
```

Nội dung mẫu:

```yaml
apiVersion: external-secrets.io/v1beta1
kind: ExternalSecret
metadata:
  name: auth-service-secret
  namespace: sagelms-devsecops
spec:
  refreshInterval: 1h
  secretStoreRef:
    name: gcp-secret-store
    kind: SecretStore
  target:
    name: auth-service-secret
    creationPolicy: Owner
  data:
    - secretKey: DB_USER
      remoteRef:
        key: sagelms-devsecops-db-user
    - secretKey: DB_PASSWORD
      remoteRef:
        key: sagelms-devsecops-db-password
    - secretKey: JWT_SECRET
      remoteRef:
        key: sagelms-devsecops-jwt-secret
```

---

### 7.5. `deployment.yaml` cho Spring Boot service

File mẫu:

```text
deploy/base/auth-service/deployment.yaml
```

Nội dung mẫu:

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: auth-service
  labels:
    app.kubernetes.io/name: auth-service
    app.kubernetes.io/part-of: sagelms
spec:
  replicas: 1
  revisionHistoryLimit: 3
  selector:
    matchLabels:
      app.kubernetes.io/name: auth-service
  template:
    metadata:
      labels:
        app.kubernetes.io/name: auth-service
        app.kubernetes.io/part-of: sagelms
    spec:
      serviceAccountName: auth-service
      containers:
        - name: auth-service
          image: harbor.sagelms.id.vn/sagelms-app/auth-service:dev
          imagePullPolicy: IfNotPresent
          ports:
            - name: http
              containerPort: 8081
          envFrom:
            - configMapRef:
                name: auth-service-config
            - secretRef:
                name: auth-service-secret
          readinessProbe:
            httpGet:
              path: /actuator/health
              port: http
            initialDelaySeconds: 20
            periodSeconds: 10
            timeoutSeconds: 3
            failureThreshold: 6
          livenessProbe:
            httpGet:
              path: /actuator/health
              port: http
            initialDelaySeconds: 45
            periodSeconds: 20
            timeoutSeconds: 3
            failureThreshold: 3
          resources:
            requests:
              cpu: 100m
              memory: 256Mi
            limits:
              cpu: 500m
              memory: 768Mi
          securityContext:
            allowPrivilegeEscalation: false
            runAsNonRoot: true
            capabilities:
              drop:
                - ALL
```

Cần thay đổi cho từng service:

| Service | Container port | Image |
|---|---:|---|
| `gateway` | 8080 | `harbor.sagelms.id.vn/sagelms-app/gateway:dev` |
| `auth-service` | 8081 | `harbor.sagelms.id.vn/sagelms-app/auth-service:dev` |
| `course-service` | 8082 | `harbor.sagelms.id.vn/sagelms-app/course-service:dev` |
| `content-service` | 8083 | `harbor.sagelms.id.vn/sagelms-app/content-service:dev` |
| `progress-service` | 8084 | `harbor.sagelms.id.vn/sagelms-app/progress-service:dev` |
| `assessment-service` | 8085 | `harbor.sagelms.id.vn/sagelms-app/assessment-service:dev` |
| `worker` | không cố định | `harbor.sagelms.id.vn/sagelms-app/worker:dev` |
| `web` | 80 hoặc 3000 | `harbor.sagelms.id.vn/sagelms-app/web:dev` |

---

### 7.6. `deployment.yaml` cho worker

Worker thường không cần Service vì không nhận HTTP traffic. Deployment chỉ cần chạy container và đọc Redis queue.

Ví dụ:

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: worker
  labels:
    app.kubernetes.io/name: worker
    app.kubernetes.io/part-of: sagelms
spec:
  replicas: 1
  selector:
    matchLabels:
      app.kubernetes.io/name: worker
  template:
    metadata:
      labels:
        app.kubernetes.io/name: worker
        app.kubernetes.io/part-of: sagelms
    spec:
      serviceAccountName: worker
      containers:
        - name: worker
          image: harbor.sagelms.id.vn/sagelms-app/worker:dev
          envFrom:
            - configMapRef:
                name: worker-config
            - secretRef:
                name: worker-secret
          resources:
            requests:
              cpu: 100m
              memory: 256Mi
            limits:
              cpu: 500m
              memory: 768Mi
          securityContext:
            allowPrivilegeEscalation: false
            runAsNonRoot: true
            capabilities:
              drop:
                - ALL
```

Nếu worker có health endpoint, nên thêm readiness/liveness. Nếu không có, có thể bỏ probe ở giai đoạn đầu để tránh pod bị restart liên tục.

---

### 7.7. `service.yaml`

File mẫu:

```text
deploy/base/auth-service/service.yaml
```

Nội dung:

```yaml
apiVersion: v1
kind: Service
metadata:
  name: auth-service
  labels:
    app.kubernetes.io/name: auth-service
    app.kubernetes.io/part-of: sagelms
spec:
  type: ClusterIP
  selector:
    app.kubernetes.io/name: auth-service
  ports:
    - name: http
      port: 8081
      targetPort: http
```

Với từng service, đổi `name` và `port` tương ứng.

---

### 7.8. `kustomization.yaml` cho từng service

Ví dụ:

```text
deploy/base/auth-service/kustomization.yaml
```

Nội dung:

```yaml
apiVersion: kustomize.config.k8s.io/v1beta1
kind: Kustomization

resources:
  - serviceaccount.yaml
  - configmap.yaml
  - deployment.yaml
  - service.yaml
```

Với worker:

```yaml
apiVersion: kustomize.config.k8s.io/v1beta1
kind: Kustomization

resources:
  - serviceaccount.yaml
  - configmap.yaml
  - deployment.yaml
```

---

### 7.9. `deploy/base/kustomization.yaml`

```yaml
apiVersion: kustomize.config.k8s.io/v1beta1
kind: Kustomization

resources:
  - namespace.yaml
  - gateway
  - auth-service
  - course-service
  - content-service
  - progress-service
  - assessment-service
  - worker
  - web
```

---

### 7.10. `deploy/overlays/devsecops/kustomization.yaml`

```yaml
apiVersion: kustomize.config.k8s.io/v1beta1
kind: Kustomization

namespace: sagelms-devsecops

resources:
  - ../../base
  - ingress.yaml

images:
  - name: harbor.sagelms.id.vn/sagelms-app/gateway
    newName: harbor.sagelms.id.vn/sagelms-app/gateway
    newTag: dev
  - name: harbor.sagelms.id.vn/sagelms-app/auth-service
    newName: harbor.sagelms.id.vn/sagelms-app/auth-service
    newTag: dev
  - name: harbor.sagelms.id.vn/sagelms-app/course-service
    newName: harbor.sagelms.id.vn/sagelms-app/course-service
    newTag: dev
  - name: harbor.sagelms.id.vn/sagelms-app/content-service
    newName: harbor.sagelms.id.vn/sagelms-app/content-service
    newTag: dev
  - name: harbor.sagelms.id.vn/sagelms-app/progress-service
    newName: harbor.sagelms.id.vn/sagelms-app/progress-service
    newTag: dev
  - name: harbor.sagelms.id.vn/sagelms-app/assessment-service
    newName: harbor.sagelms.id.vn/sagelms-app/assessment-service
    newTag: dev
  - name: harbor.sagelms.id.vn/sagelms-app/worker
    newName: harbor.sagelms.id.vn/sagelms-app/worker
    newTag: dev
  - name: harbor.sagelms.id.vn/sagelms-app/web
    newName: harbor.sagelms.id.vn/sagelms-app/web
    newTag: dev
```

Giai đoạn demo có thể dùng `newTag: dev`. Khi CI/CD hoàn thiện, nên chuyển sang image digest:

```yaml
images:
  - name: harbor.sagelms.id.vn/sagelms-app/auth-service
    newName: harbor.sagelms.id.vn/sagelms-app/auth-service
    digest: sha256:abc123...
```

---

## 8. Ingress cho web/gateway

### 8.1. Mục tiêu

Ingress dùng để expose public traffic vào cluster.

Có 2 hướng:

#### Hướng A: Web và API cùng domain, khác path

```text
https://sagelms.example.com/        -> web
https://sagelms.example.com/api     -> gateway
```

#### Hướng B: Tách domain/subdomain

```text
https://sagelms.example.com         -> web
https://api.sagelms.example.com     -> gateway
```

Với demo môn học, hướng A đơn giản hơn.

### 8.2. Ingress mẫu

File:

```text
deploy/overlays/devsecops/ingress.yaml
```

Ví dụ:

```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: sagelms-ingress
  annotations:
    kubernetes.io/ingress.class: "gce"
spec:
  rules:
    - host: sagelms.example.com
      http:
        paths:
          - path: /
            pathType: Prefix
            backend:
              service:
                name: web
                port:
                  number: 80
          - path: /api
            pathType: Prefix
            backend:
              service:
                name: gateway
                port:
                  number: 8080
```

Lưu ý:

- Với GKE Ingress, cần kiểm tra service backend và health check.
- Nếu chưa có domain, có thể dùng `kubectl port-forward` hoặc LoadBalancer tạm cho demo.
- Nếu gateway cần nhận `/api/...`, phải đảm bảo route trong gateway xử lý đúng prefix.

---

## 9. Cấu hình giao tiếp giữa các service

Trong Kubernetes, các service cùng namespace có thể gọi nhau bằng DNS:

```text
http://auth-service:8081
http://course-service:8082
http://content-service:8083
http://progress-service:8084
http://assessment-service:8085
```

Gateway config nên trỏ đến các URL nội bộ này.

Ví dụ trong `gateway-config`:

```yaml
data:
  AUTH_SERVICE_URL: "http://auth-service:8081"
  COURSE_SERVICE_URL: "http://course-service:8082"
  CONTENT_SERVICE_URL: "http://content-service:8083"
  PROGRESS_SERVICE_URL: "http://progress-service:8084"
  ASSESSMENT_SERVICE_URL: "http://assessment-service:8085"
```

Nếu Spring Cloud Gateway dùng `application.yml`, cần map các env vars này vào cấu hình route.

---

## 10. Database và Redis

### 10.1. Nếu dùng CloudNativePG/PostgreSQL trong cluster

Các service có thể trỏ DB_HOST tới service name của PostgreSQL trong namespace data, ví dụ:

```text
sagelms-postgres-rw.sagelms-data.svc.cluster.local
```

Cần xác nhận tên service thực tế từ người phụ trách database.

### 10.2. Nếu dùng Cloud SQL PostgreSQL

Có thể dùng private IP hoặc Cloud SQL connector/proxy.

Cần lấy:

```text
DB_HOST
DB_PORT
DB_NAME
DB_USER
DB_PASSWORD secret name
```

### 10.3. Redis

Nếu Redis chạy trong cluster:

```text
redis.sagelms-devsecops.svc.cluster.local:6379
```

Nếu dùng Memorystore:

```text
REDIS_HOST=<private-ip-memorystore>
REDIS_PORT=6379
```

---

## 11. Resource requests/limits đề xuất cho demo

Vì đây là môi trường demo/devsecops dùng chung, nên cấu hình tài nguyên vừa phải.

| Service | CPU request | Memory request | CPU limit | Memory limit |
|---|---:|---:|---:|---:|
| `gateway` | 100m | 256Mi | 500m | 768Mi |
| `auth-service` | 100m | 256Mi | 500m | 768Mi |
| `course-service` | 100m | 256Mi | 500m | 768Mi |
| `content-service` | 100m | 256Mi | 500m | 768Mi |
| `progress-service` | 100m | 256Mi | 500m | 768Mi |
| `assessment-service` | 100m | 256Mi | 500m | 768Mi |
| `worker` | 100m | 256Mi | 500m | 768Mi |
| `web` | 50m | 128Mi | 250m | 256Mi |

Có thể giảm replicas xuống `1` trong demo để tiết kiệm tài nguyên.

---

## 12. SecurityContext cơ bản

Mỗi container nên có:

```yaml
securityContext:
  allowPrivilegeEscalation: false
  runAsNonRoot: true
  capabilities:
    drop:
      - ALL
```

Nếu image hiện tại chạy bằng root, `runAsNonRoot: true` có thể làm pod fail. Khi đó cần báo lại người làm Dockerfile để thêm non-root user vào image.

Không nên bỏ securityContext ngay lập tức; chỉ nên tạm bỏ để debug và ghi rõ lý do.

---

## 13. Image pull secret

Nếu Harbor/registry là private, cần image pull secret.

Tạo secret:

```bash
kubectl create secret docker-registry harbor-pull-secret \
  --namespace sagelms-devsecops \
  --docker-server=harbor.sagelms.id.vn \
  --docker-username='<robot-account>' \
  --docker-password='<robot-password>'
```

Sau đó thêm vào Deployment hoặc ServiceAccount.

Cách tốt hơn: thêm vào ServiceAccount:

```yaml
apiVersion: v1
kind: ServiceAccount
metadata:
  name: auth-service
imagePullSecrets:
  - name: harbor-pull-secret
```

---

## 14. Quy trình triển khai thủ công lên GKE

### 14.1. Lấy kubeconfig

Người phụ trách GKE cung cấp lệnh dạng:

```bash
gcloud container clusters get-credentials <cluster-name> \
  --region <region> \
  --project <project-id>
```

Kiểm tra kết nối:

```bash
kubectl cluster-info
kubectl get nodes
```

### 14.2. Render YAML bằng Kustomize

```bash
kubectl kustomize deploy/overlays/devsecops
```

Nếu có lỗi, sửa trước khi apply.

### 14.3. Apply lên GKE

```bash
kubectl apply -k deploy/overlays/devsecops
```

### 14.4. Kiểm tra resource

```bash
kubectl get all -n sagelms-devsecops
kubectl get pods -n sagelms-devsecops
kubectl get svc -n sagelms-devsecops
kubectl get ingress -n sagelms-devsecops
```

### 14.5. Kiểm tra rollout

```bash
kubectl rollout status deployment/gateway -n sagelms-devsecops
kubectl rollout status deployment/auth-service -n sagelms-devsecops
kubectl rollout status deployment/course-service -n sagelms-devsecops
kubectl rollout status deployment/content-service -n sagelms-devsecops
kubectl rollout status deployment/progress-service -n sagelms-devsecops
kubectl rollout status deployment/assessment-service -n sagelms-devsecops
kubectl rollout status deployment/worker -n sagelms-devsecops
kubectl rollout status deployment/web -n sagelms-devsecops
```

---

## 15. Kiểm tra hoạt động

### 15.1. Kiểm tra pod status

```bash
kubectl get pods -n sagelms-devsecops -o wide
```

Pod đạt yêu cầu khi:

```text
STATUS = Running
READY = 1/1 hoặc đúng số container
RESTARTS không tăng liên tục
```

### 15.2. Kiểm tra log

```bash
kubectl logs deployment/auth-service -n sagelms-devsecops
kubectl logs deployment/gateway -n sagelms-devsecops
```

Nếu cần xem log liên tục:

```bash
kubectl logs -f deployment/auth-service -n sagelms-devsecops
```

### 15.3. Kiểm tra describe khi lỗi

```bash
kubectl describe pod <pod-name> -n sagelms-devsecops
```

Các lỗi thường gặp:

| Lỗi | Nguyên nhân thường gặp | Cách xử lý |
|---|---|---|
| `ImagePullBackOff` | Sai image name/tag, thiếu imagePullSecret | Kiểm tra registry, tag, secret |
| `CrashLoopBackOff` | App start lỗi, thiếu env/secret, DB không kết nối được | Xem logs, kiểm tra env, DB, Redis |
| `CreateContainerConfigError` | ConfigMap/Secret thiếu | Kiểm tra `kubectl get cm,secret` |
| `Readiness probe failed` | Health endpoint sai path hoặc app chưa sẵn sàng | Kiểm tra endpoint, tăng initialDelaySeconds |
| `OOMKilled` | Memory limit quá thấp | Tăng memory limit |
| `Pending` | Cluster thiếu tài nguyên | Giảm replicas/requests hoặc scale node |

### 15.4. Port-forward test từng service

```bash
kubectl port-forward svc/auth-service 8081:8081 -n sagelms-devsecops
curl http://localhost:8081/actuator/health
```

Gateway:

```bash
kubectl port-forward svc/gateway 8080:8080 -n sagelms-devsecops
curl http://localhost:8080/actuator/health
```

### 15.5. Kiểm tra DNS nội bộ

Tạo pod test:

```bash
kubectl run curl-test \
  --rm -it \
  --image=curlimages/curl \
  -n sagelms-devsecops \
  -- sh
```

Trong pod:

```bash
curl http://auth-service:8081/actuator/health
curl http://course-service:8082/actuator/health
curl http://content-service:8083/actuator/health
curl http://progress-service:8084/actuator/health
curl http://assessment-service:8085/actuator/health
curl http://gateway:8080/actuator/health
```

---

## 16. Kiểm tra end-to-end tối thiểu

Sau khi deploy xong, cần có luồng kiểm tra tối thiểu.

### 16.1. Backend health

```text
[ ] gateway health OK
[ ] auth-service health OK
[ ] course-service health OK
[ ] content-service health OK
[ ] progress-service health OK
[ ] assessment-service health OK
[ ] worker pod Running
```

### 16.2. Gateway routing

Qua gateway, kiểm tra route tới service nội bộ:

```bash
curl http://localhost:8080/api/v1/auth/health
curl http://localhost:8080/api/v1/courses/health
```

Endpoint thực tế cần theo cấu hình gateway/backend.

### 16.3. Web truy cập được

Nếu dùng port-forward:

```bash
kubectl port-forward svc/web 3000:80 -n sagelms-devsecops
```

Mở:

```text
http://localhost:3000
```

Nếu dùng Ingress:

```bash
kubectl get ingress -n sagelms-devsecops
```

Sau đó truy cập domain hoặc IP được cấp.

---

## 17. Rollback cơ bản

### 17.1. Rollback bằng Kubernetes rollout

```bash
kubectl rollout history deployment/auth-service -n sagelms-devsecops
kubectl rollout undo deployment/auth-service -n sagelms-devsecops
```

### 17.2. Rollback bằng Git/Kustomize

Nếu triển khai theo GitOps hoặc quản lý image trong `kustomization.yaml`, rollback bằng cách:

```text
1. Revert commit đổi image tag/digest
2. Apply lại overlay
3. Kiểm tra rollout status
```

Lệnh:

```bash
kubectl apply -k deploy/overlays/devsecops
kubectl rollout status deployment/auth-service -n sagelms-devsecops
```

---

## 18. Evidence cần thu thập để báo cáo

Để chứng minh phần việc đã hoàn thành, cần lưu lại ảnh chụp màn hình hoặc log output của các lệnh sau:

```bash
kubectl get nodes
kubectl get ns
kubectl get all -n sagelms-devsecops
kubectl get ingress -n sagelms-devsecops
kubectl rollout status deployment/auth-service -n sagelms-devsecops
kubectl logs deployment/auth-service -n sagelms-devsecops
curl http://localhost:8081/actuator/health
curl http://localhost:8080/actuator/health
```

Nếu có web:

```text
[ ] Ảnh truy cập trang web
[ ] Ảnh gọi API qua gateway
[ ] Ảnh pod/service/ingress đang chạy trên GKE
```

---

## 19. Checklist phối hợp trước khi bắt đầu

Trước khi viết YAML đầy đủ, cần hỏi các thành viên khác những thông tin sau.

### 19.1. Hỏi người phụ trách image/container

```text
[ ] Image name của từng service là gì?
[ ] Image tag hiện tại là gì?
[ ] Có dùng Harbor không? Harbor domain là gì?
[ ] Registry có private không?
[ ] Có cần imagePullSecret không?
[ ] Container port chính xác của từng service là gì?
[ ] Service nào đã có Dockerfile build được?
```

### 19.2. Hỏi người phụ trách backend

```text
[ ] Health endpoint của từng service là gì?
[ ] Env vars bắt buộc của từng service là gì?
[ ] Service nào cần DB?
[ ] Service nào cần Redis?
[ ] Gateway route tới từng service như thế nào?
```

### 19.3. Hỏi người phụ trách GKE/GCP

```text
[ ] GCP project ID là gì?
[ ] GKE cluster name là gì?
[ ] Region/zone là gì?
[ ] Lệnh lấy kubeconfig là gì?
[ ] Namespace convention có chốt là sagelms-devsecops không?
[ ] Có dùng Workload Identity không?
[ ] DB/Redis chạy ở đâu?
[ ] Có domain/Ingress IP chưa?
```

---

## 20. Definition of Done

Phần việc được xem là hoàn thành khi đạt các tiêu chí sau:

```text
[ ] Repository có thư mục deploy/base và deploy/overlays/devsecops
[ ] Có namespace sagelms-devsecops
[ ] Có YAML/Kustomize cho web, gateway, auth, course, content, progress, assessment, worker
[ ] Các backend service có Deployment, Service, ConfigMap, ServiceAccount
[ ] Worker có Deployment, ConfigMap, ServiceAccount
[ ] Web có Deployment, Service và phương án expose
[ ] Gateway/web expose được qua Ingress hoặc port-forward cho demo
[ ] Không có secret plaintext trong Git
[ ] Các pod chạy được trên GKE
[ ] Các pod không CrashLoopBackOff
[ ] Các service có readiness/liveness probe phù hợp
[ ] Các service có resource requests/limits
[ ] Các container có securityContext cơ bản
[ ] Các service gọi được nhau bằng Kubernetes DNS
[ ] Health endpoint trả về OK
[ ] Có evidence rollout/log/health check
[ ] Có README hoặc runbook hướng dẫn deploy/debug/rollback
```

---

## 21. Kế hoạch thực hiện theo ngày/công đoạn

### Công đoạn 1: Chuẩn bị thông tin đầu vào

```text
[ ] Lấy danh sách image/tag/digest từng service
[ ] Lấy danh sách env vars từng service
[ ] Lấy health endpoint từng service
[ ] Lấy thông tin DB/Redis
[ ] Lấy thông tin GKE cluster/kubeconfig
```

### Công đoạn 2: Tạo skeleton deploy

```text
[ ] Tạo deploy/base
[ ] Tạo deploy/overlays/devsecops
[ ] Tạo namespace.yaml
[ ] Tạo kustomization.yaml cấp base và overlay
```

### Công đoạn 3: Deploy auth-service trước

```text
[ ] Viết ServiceAccount
[ ] Viết ConfigMap
[ ] Viết Deployment
[ ] Viết Service
[ ] Render bằng kubectl kustomize
[ ] Apply lên GKE
[ ] Kiểm tra pod/log/health
```

### Công đoạn 4: Deploy gateway

```text
[ ] Viết YAML cho gateway
[ ] Cấu hình gateway gọi auth-service bằng DNS nội bộ
[ ] Kiểm tra gateway health
[ ] Kiểm tra gateway route tới auth-service
```

### Công đoạn 5: Nhân rộng sang LMS core services

```text
[ ] course-service
[ ] content-service
[ ] progress-service
[ ] assessment-service
[ ] Kiểm tra health từng service
[ ] Kiểm tra DNS nội bộ từ gateway hoặc curl pod
```

### Công đoạn 6: Deploy worker

```text
[ ] worker
[ ] Cấu hình Redis/DB secret reference nếu worker cần
[ ] Kiểm tra pod chạy ổn định
```

### Công đoạn 7: Deploy web và expose

```text
[ ] web Deployment
[ ] web Service
[ ] Ingress cho web/gateway
[ ] Kiểm tra truy cập UI
```

### Công đoạn 8: Hoàn thiện tài liệu và evidence

```text
[ ] Viết README deploy
[ ] Viết runbook debug pod/service/ingress
[ ] Viết rollback guide
[ ] Lưu output kubectl/curl làm evidence
```

---

## 22. Rủi ro và cách xử lý

| Rủi ro | Ảnh hưởng | Cách xử lý |
|---|---|---|
| Chưa có image cho tất cả service | Không deploy được toàn bộ | Deploy trước service đã có image, để placeholder cho service còn lại |
| Image chạy bằng root | `runAsNonRoot` làm pod fail | Yêu cầu sửa Dockerfile hoặc tạm điều chỉnh securityContext có ghi chú |
| Thiếu env/secret | Pod CrashLoopBackOff | Xem log, bổ sung ConfigMap/Secret |
| Health endpoint sai | Readiness/liveness fail | Xác nhận endpoint thật, chỉnh probe |
| DB/Redis chưa sẵn sàng | App start lỗi | Mock/tắt kết nối nếu demo, hoặc chờ hạ tầng DB/Redis |
| Ingress GKE cấu hình lâu | Không truy cập được public ngay | Dùng port-forward hoặc LoadBalancer tạm để demo |
| Cluster thiếu tài nguyên | Pod Pending | Giảm replicas, giảm requests hoặc scale node |
| Gateway route sai | Web/API không gọi được backend | Kiểm tra DNS, service name, route prefix |

---

## 23. Kết luận

Phần việc của tôi tập trung vào việc đưa các service của SageLMS từ container image lên môi trường GKE bằng Kubernetes manifests/Kustomize.

Kết quả tốt nhất cần đạt không chỉ là có file YAML, mà là:

```text
Manifest viết đúng
→ Apply được lên GKE
→ Pod chạy ổn định
→ Service giao tiếp được
→ Gateway/web truy cập được
→ Có health check/log/evidence
→ Có tài liệu debug và rollback
```

Cách làm nên đi từ nhỏ đến lớn: triển khai `auth-service` trước, sau đó thêm `gateway`, tiếp theo là các service LMS core, rồi `worker` và cuối cùng là `web`/Ingress. Cách này giúp giảm rủi ro, dễ debug và phù hợp với mục tiêu demo end-to-end của dự án.
