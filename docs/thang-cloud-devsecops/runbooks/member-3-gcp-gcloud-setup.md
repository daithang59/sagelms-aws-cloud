# Member 3 GCP/gcloud Setup Runbook

Last updated: 2026-05-21.

Runbook này hướng dẫn Member 3 truy cập Google Cloud project `sagelms`, dùng
`gcloud` để lấy kubeconfig GKE và dùng `kubectl`/`helm`/`flux` cho phần Runtime
Platform của SageLMS.

Phạm vi của Member 3 theo phân công:

- FluxCD, Helm, Kustomize.
- External Secrets Operator và ExternalSecret resources.
- Kyverno runtime policies.
- Observability cơ bản.
- Runbook rollback/debug FluxCD, ESO, Kyverno và rollout.

Không cần SSH key để dùng `gcloud` hoặc `kubectl` với GKE. SSH key chỉ cần nếu
phải SSH vào VM Compute Engine, việc này không phải luồng vận hành chính của
môi trường SageLMS DevSecOps.

## 1. Thông tin môi trường

| Mục | Giá trị |
| --- | --- |
| GCP project ID | `sagelms` |
| Project number | `384858175117` |
| Environment | `devsecops` |
| Region | `asia-southeast1` |
| GKE cluster | `sagelms-devsecops-gke` |
| GKE node pool | `sagelms-devsecops-main-pool` |
| Workload Identity pool | `sagelms.svc.id.goog` |
| App namespace | `sagelms-devsecops` |
| Platform namespace | `platform-system` |
| Database namespace | `sagelms-data` |
| CloudNativePG operator namespace | `cnpg-system` |
| Monitoring namespace | `monitoring` |
| Harbor namespace | `harbor` |
| ClusterSecretStore | `gcpsm-sagelms-devsecops` |
| PostgreSQL service | `sagelms-postgres-rw.sagelms-data.svc.cluster.local:5432` |

## 2. Điều kiện truy cập đã có và việc còn cần chuẩn bị

Member 3 đã là Owner của GCP project `sagelms`, nên không cần cấp thêm các IAM
role cơ bản như `roles/browser`, `roles/container.developer`,
`roles/secretmanager.viewer`, `roles/logging.viewer` hoặc
`roles/monitoring.viewer`.

Member 3 vẫn cần kiểm tra đang đăng nhập đúng Google account Owner:

```powershell
gcloud auth list
gcloud config set project sagelms
gcloud projects describe sagelms
```

Nếu các lệnh trên chạy được, phần IAM project đã ổn. Với trách nhiệm Runtime
Platform, Member 3 vẫn nên hạn chế đọc hoặc in secret value thật ra terminal dù
có quyền Owner. Khi debug ESO, thường chỉ cần xem secret metadata/version.

### 2.1. Cho phép IP của Member 3 truy cập GKE control plane

Cluster đang dùng private nodes và public control plane có
`master_authorized_networks`. Nếu IP public của Member 3 chưa được allowlist,
`kubectl` có thể bị timeout dù Member 3 là Owner của project.

Member 3 lấy IP public hiện tại:

```powershell
(Invoke-RestMethod "https://api.ipify.org") + "/32"
```

Thêm CIDR đó vào `infra/opentofu/envs/devsecops/terraform.tfvars`:

```hcl
master_authorized_networks = [
  {
    cidr_block   = "LEADER_PUBLIC_IP/32"
    display_name = "leader-workstation"
  },
  {
    cidr_block   = "MEMBER3_PUBLIC_IP/32"
    display_name = "member-3-workstation"
  }
]
```

Sau đó apply bằng OpenTofu theo runbook Cloud/IaC:

```powershell
cd C:\NT548_Project\SageLMS\sagelms\infra\opentofu\envs\devsecops
tofu plan -out devsecops.tfplan
tofu apply devsecops.tfplan
```

Không commit `terraform.tfvars` hoặc `*.tfplan`.

Nếu chỉ Thắng đang giữ file `terraform.tfvars` local, Member 3 gửi CIDR public
cho Thắng để cập nhật. Nếu Member 3 tự vận hành OpenTofu, tạo file
`terraform.tfvars` local từ `terraform.tfvars.example` và giữ file này ngoài Git.

### 2.2. Kubernetes RBAC

Vì Member 3 đã là Owner của project, cứ thử lấy kubeconfig và kiểm tra quyền
trước. Chỉ tạo Kubernetes `ClusterRoleBinding` riêng nếu `kubectl` kết nối được
nhưng thao tác trong cluster bị `Forbidden`.

Kiểm tra nhanh:

```powershell
kubectl auth can-i get pods --all-namespaces
kubectl auth can-i create deployments -n sagelms-devsecops
kubectl auth can-i patch deployments -n sagelms-devsecops
kubectl auth can-i create customresourcedefinitions
kubectl auth can-i create clusterrolebindings
```

Nếu vẫn bị `Forbidden` trong môi trường demo/devsecops và Member 3 cần quản lý
FluxCD, ESO, Kyverno, CRD và observability, có thể cấp tạm `cluster-admin`:

```powershell
$memberEmail = "member3@example.com"

kubectl create clusterrolebinding member-3-runtime-platform-admin `
  --clusterrole=cluster-admin `
  --user=$memberEmail
```

Sau demo hoặc khi cần hardening, thay binding này bằng RBAC giới hạn theo
namespace/nhóm tài nguyên cụ thể. Không tạo binding này nếu các lệnh `kubectl`
đã chạy được bằng quyền Owner hiện có.

## 3. Cài công cụ trên máy Member 3

Các lệnh dưới đây dùng PowerShell trên Windows.

### 3.1. Cài Google Cloud CLI

Cách ổn định nhất là cài bằng Google Cloud CLI installer cho Windows:

```text
https://cloud.google.com/sdk/docs/install
```

Sau khi cài, mở PowerShell mới và kiểm tra:

```powershell
gcloud --version
```

Nếu `gcloud` chưa nằm trong `PATH`, thêm Cloud SDK vào phiên shell hiện tại:

```powershell
$env:Path = "$env:LOCALAPPDATA\Google\Cloud SDK\google-cloud-sdk\bin;$env:Path"
gcloud --version
```

Nếu dùng đúng workstation đã được ghi nhận trong tài liệu cloud foundation,
Cloud SDK có thể nằm ở:

```text
C:\Users\THANG\AppData\Local\Google\Cloud SDK\google-cloud-sdk\bin
```

### 3.2. Cài kubectl và GKE auth plugin

```powershell
gcloud components install kubectl
gcloud components install gke-gcloud-auth-plugin
kubectl version --client
gke-gcloud-auth-plugin --version
```

`gke-gcloud-auth-plugin` là plugin cần thiết để `kubectl` xác thực với GKE bằng
credential của `gcloud`.

### 3.3. Cài Helm và Flux CLI

Nếu máy có `winget`:

```powershell
winget install Helm.Helm
winget install FluxCD.Flux
```

Kiểm tra:

```powershell
helm version
flux --version
```

Nếu không dùng `winget`, cài theo hướng dẫn chính thức của Helm và FluxCD, sau
đó đảm bảo `helm.exe` và `flux.exe` nằm trong `PATH`.

## 4. Đăng nhập GCP bằng gcloud

```powershell
gcloud auth login
gcloud config set project sagelms
gcloud config set compute/region asia-southeast1
```

Kiểm tra account và config:

```powershell
gcloud auth list
gcloud config list
gcloud projects describe sagelms
```

Application Default Credentials chỉ cần khi chạy tool/library cần ADC, ví dụ
OpenTofu hoặc SDK local. Với Member 3, chỉ chạy thêm khi thật sự cần:

```powershell
gcloud auth application-default login
```

Không tạo service account key JSON cho workstation cá nhân nếu chưa có lý do rõ.
Ưu tiên user login bằng `gcloud auth login`.

## 5. Lấy kubeconfig GKE

```powershell
gcloud container clusters get-credentials sagelms-devsecops-gke `
  --region asia-southeast1 `
  --project sagelms
```

Kiểm tra context:

```powershell
kubectl config current-context
kubectl cluster-info
kubectl get nodes -o wide
kubectl get ns
```

Kết quả mong muốn:

- Context trỏ tới cluster `sagelms-devsecops-gke`.
- Thấy các namespace `sagelms-devsecops`, `platform-system`, `cnpg-system`,
  `sagelms-data`, `harbor`, `monitoring`.
- `kubectl get nodes` trả về node `Ready` nếu node pool đang bật.

## 6. Lệnh gcloud thường dùng cho Member 3

### 6.1. Xem cluster và node pool

```powershell
gcloud container clusters describe sagelms-devsecops-gke `
  --region asia-southeast1 `
  --project sagelms

gcloud container node-pools list `
  --cluster sagelms-devsecops-gke `
  --region asia-southeast1 `
  --project sagelms
```

### 6.2. Xem GCP service accounts liên quan

```powershell
gcloud iam service-accounts list `
  --project sagelms `
  --filter="email:sagelms-devsecops"
```

Service accounts chính:

- `sagelms-devsecops-eso-sa@sagelms.iam.gserviceaccount.com`
- `sagelms-devsecops-flux-sa@sagelms.iam.gserviceaccount.com`
- `sagelms-devsecops-app-sa@sagelms.iam.gserviceaccount.com`
- `sagelms-devsecops-cnpg-sa@sagelms.iam.gserviceaccount.com`
- `sagelms-devsecops-gke-nodes@sagelms.iam.gserviceaccount.com`

### 6.3. Xem Secret Manager metadata, không đọc secret value

```powershell
gcloud secrets list `
  --project sagelms `
  --filter="name:sagelms-devsecops"

gcloud secrets versions list sagelms-devsecops-jwt-secret `
  --project sagelms `
  --filter="state:enabled" `
  --format="table(name,state,createTime)"
```

Chỉ dùng `gcloud secrets versions access` khi được giao nhiệm vụ đọc giá trị
thật. Khi debug ESO, thường chỉ cần biết secret có version `enabled` hay chưa.

### 6.4. Xem Redis và backup bucket

```powershell
gcloud redis instances describe sagelms-devsecops-redis `
  --region asia-southeast1 `
  --project sagelms

gcloud storage ls gs://sagelms-cnpg-backup-sagelms/sagelms-postgres/
```

Redis runtime đang bật TLS. App client cần cấu hình TLS/trust-store tương ứng.

## 7. Lệnh kubectl/Helm/Flux thường dùng

### 7.1. Kiểm tra platform controllers

```powershell
kubectl -n platform-system get deploy
kubectl -n platform-system get pods
kubectl get clustersecretstore
kubectl describe clustersecretstore gcpsm-sagelms-devsecops
```

### 7.2. Kiểm tra External Secrets và Kubernetes Secrets

```powershell
kubectl -n sagelms-devsecops get externalsecret
kubectl -n sagelms-devsecops get secret
kubectl -n sagelms-data get externalsecret
kubectl -n sagelms-data get secret
```

Không decode hoặc in secret value ra terminal nếu không cần thiết cho incident.

### 7.3. Kiểm tra CloudNativePG runtime

```powershell
kubectl -n cnpg-system get deploy,pods
kubectl -n sagelms-data get clusters.postgresql.cnpg.io
kubectl -n sagelms-data get pods
kubectl -n sagelms-data get svc
kubectl -n sagelms-data get backups.postgresql.cnpg.io
kubectl -n sagelms-data get scheduledbackups.postgresql.cnpg.io
```

Database service cho app:

```text
sagelms-postgres-rw.sagelms-data.svc.cluster.local:5432
```

### 7.4. Render và apply Kustomize manifests

Từ repo root:

```powershell
kubectl kustomize infra\k8s\devsecops
kubectl kustomize infra\k8s\devsecops\cloudnativepg-runtime
kubectl kustomize infra\k8s\devsecops\apps
```

Apply theo thứ tự:

```powershell
kubectl apply -k infra\k8s\devsecops
kubectl apply -k infra\k8s\devsecops\cloudnativepg-runtime
kubectl apply -k infra\k8s\devsecops\apps
```

Không apply app workloads trước khi:

- `ClusterSecretStore/gcpsm-sagelms-devsecops` Ready.
- CloudNativePG service `sagelms-postgres-rw` tồn tại.
- Secret Manager có đủ secret app/database.
- `harbor-pull-secret` đã được ESO đồng bộ hoặc tạo đúng trong namespace
  `sagelms-devsecops` nếu Harbor private.
- Image service đã được Member 2 build/push đúng registry.

### 7.5. Kiểm tra app rollout

```powershell
kubectl -n sagelms-devsecops get pods
kubectl -n sagelms-devsecops get svc
kubectl -n sagelms-devsecops get ingress

kubectl rollout status deployment/gateway -n sagelms-devsecops
kubectl rollout status deployment/auth-service -n sagelms-devsecops
kubectl rollout status deployment/course-service -n sagelms-devsecops
kubectl rollout status deployment/content-service -n sagelms-devsecops
kubectl rollout status deployment/progress-service -n sagelms-devsecops
kubectl rollout status deployment/assessment-service -n sagelms-devsecops
kubectl rollout status deployment/worker -n sagelms-devsecops
kubectl rollout status deployment/web -n sagelms-devsecops
```

Debug một pod lỗi:

```powershell
kubectl -n sagelms-devsecops describe pod <pod-name>
kubectl -n sagelms-devsecops logs <pod-name>
kubectl -n sagelms-devsecops logs deploy/gateway --tail=100
```

Port-forward kiểm tra nhanh:

```powershell
kubectl port-forward svc/gateway 8080:8080 -n sagelms-devsecops
curl http://localhost:8080/actuator/health
```

```powershell
kubectl port-forward svc/web 3000:80 -n sagelms-devsecops
curl http://localhost:3000/health
```

### 7.6. FluxCD cơ bản

Sau khi bootstrap FluxCD, dùng các lệnh kiểm tra:

```powershell
flux check
flux get sources git -A
flux get kustomizations -A
flux reconcile source git <source-name> -n <namespace>
flux reconcile kustomization <kustomization-name> -n <namespace>
```

Tên source/kustomization sẽ phụ thuộc cấu hình FluxCD do Member 3 tạo. Ghi lại
tên thật vào runbook FluxCD sau khi bootstrap.

### 7.7. Helm cơ bản

```powershell
helm list -A
helm repo list
helm status external-secrets -n platform-system
```

Nếu Member 3 cài chart mới, luôn lưu command/values vào Git hoặc runbook; không
chỉ cài tay rồi để cluster drift khỏi repo.

## 8. SSH key dùng khi nào?

Không cần SSH key cho các việc sau:

- `gcloud auth login`
- `gcloud container clusters get-credentials`
- `kubectl get/apply/logs/describe`
- `helm` thao tác với Kubernetes API
- `flux` thao tác với Kubernetes API

Nếu sau này thật sự cần SSH vào VM Compute Engine:

```powershell
gcloud compute ssh VM_NAME --zone ZONE --project sagelms
```

Lần đầu chạy, `gcloud` thường tự tạo key:

```text
C:\Users\<WINDOWS_USER>\.ssh\google_compute_engine
C:\Users\<WINDOWS_USER>\.ssh\google_compute_engine.pub
```

File không có `.pub` là private key, không gửi cho ai và không commit vào Git.
File `.pub` là public key. Với GKE private nodes, không dùng SSH node cho vận
hành thông thường; ưu tiên `kubectl`, logs, events và metrics.

## 9. Troubleshooting nhanh

### `gcloud` không nhận lệnh

```powershell
$env:Path = "$env:LOCALAPPDATA\Google\Cloud SDK\google-cloud-sdk\bin;$env:Path"
gcloud --version
```

Mở PowerShell mới sau khi cài nếu PATH chưa cập nhật.

### `kubectl` báo thiếu `gke-gcloud-auth-plugin`

```powershell
gcloud components install gke-gcloud-auth-plugin
gke-gcloud-auth-plugin --version
gcloud container clusters get-credentials sagelms-devsecops-gke `
  --region asia-southeast1 `
  --project sagelms
```

### `kubectl` timeout khi gọi cluster

Khả năng cao IP public chưa nằm trong `master_authorized_networks`.

```powershell
(Invoke-RestMethod "https://api.ipify.org") + "/32"
```

Cập nhật CIDR này vào `master_authorized_networks` bằng OpenTofu. Nếu file
`terraform.tfvars` local do Thắng giữ, gửi CIDR cho Thắng; nếu Member 3 tự vận
hành OpenTofu, cập nhật `terraform.tfvars` local rồi chạy `tofu plan/apply`.

### `403 Forbidden` hoặc `permission denied`

Kiểm tra đang login đúng tài khoản:

```powershell
gcloud auth list
gcloud config list
kubectl config current-context
```

Nếu `gcloud projects describe sagelms` lỗi, đang đăng nhập sai account hoặc
account chưa phải Owner của project `sagelms`. Nếu `kubectl` kết nối được nhưng
thao tác Kubernetes lỗi `Forbidden`, kiểm tra `kubectl auth can-i ...`; chỉ tạo
`ClusterRoleBinding` riêng khi quyền Owner hiện có vẫn không đủ cho thao tác
runtime cần làm.

### ExternalSecret không đồng bộ

```powershell
kubectl describe clustersecretstore gcpsm-sagelms-devsecops
kubectl -n sagelms-devsecops describe externalsecret <name>
kubectl -n platform-system logs deploy/external-secrets --tail=100
gcloud secrets versions list <secret-id> --project sagelms --filter="state:enabled"
```

Nguyên nhân thường gặp:

- Secret Manager chưa có version `enabled`.
- ESO Workload Identity binding sai.
- `remoteRef.key` trong ExternalSecret không đúng secret ID.
- ESO controller chưa Ready.

### Pod `ImagePullBackOff`

```powershell
kubectl -n sagelms-devsecops describe pod <pod-name>
kubectl -n sagelms-devsecops get secret harbor-pull-secret
```

Phối hợp Member 2 kiểm tra Harbor endpoint, image name, tag/digest và robot
credential. Không hardcode Harbor password vào manifest.

## 10. Checklist bàn giao cho Member 3

```text
[ ] Member 3 đã đăng nhập đúng Google account Owner của project sagelms.
[ ] IP public của Member 3 đã nằm trong master_authorized_networks hoặc đã gửi cho người giữ terraform.tfvars.
[ ] `kubectl auth can-i` đã kiểm tra quyền runtime; chỉ cấp thêm ClusterRoleBinding nếu còn bị Forbidden.
[ ] Máy đã cài gcloud, kubectl và gke-gcloud-auth-plugin.
[ ] Máy đã cài helm và flux CLI.
[ ] `gcloud auth login` dùng đúng account.
[ ] `gcloud config set project sagelms` đã chạy.
[ ] `gcloud container clusters get-credentials` chạy thành công.
[ ] `kubectl get nodes` và `kubectl get ns` chạy được.
[ ] Kiểm tra được ESO/ClusterSecretStore.
[ ] Render được `infra\k8s\devsecops` và `infra\k8s\devsecops\apps`.
[ ] Không commit secret, kubeconfig, terraform.tfvars, tfplan hoặc private key.
```

## 11. Tài liệu liên quan trong repo

- `infra/opentofu/outputs.md` - thông tin bàn giao hạ tầng hiện tại.
- `docs/cloud-foundation.md` - baseline cloud/GKE/CloudNativePG/Redis.
- `docs/runbooks/devsecops-cloud-iac-manual-operations.md` - vận hành Cloud/IaC.
- `docs/runbooks/secret-manager-values-guide.md` - quản lý Secret Manager values.
- `infra/k8s/devsecops/apps/README.md` - deploy app workloads lên GKE.
- `docs/thang-cloud-devsecops/tong-hop-k8s-app-manifests-devsecops-sagelms.md` - tổng hợp manifest app.

## 12. Tài liệu chính thức

- Google Cloud CLI install: `https://cloud.google.com/sdk/docs/install`
- GKE cluster access for kubectl: `https://cloud.google.com/kubernetes-engine/docs/how-to/cluster-access-for-kubectl`
- `gcloud container clusters get-credentials`: `https://cloud.google.com/sdk/gcloud/reference/container/clusters/get-credentials`
- Compute Engine SSH keys: `https://cloud.google.com/compute/docs/connect/create-ssh-keys`
