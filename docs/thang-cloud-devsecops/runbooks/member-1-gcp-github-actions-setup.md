# Member 1 GCP/GitHub Actions Setup Runbook

Last updated: 2026-05-21.

Runbook này hướng dẫn cấp quyền và setup cho Member 1, người phụ trách CI/CD
Automation của SageLMS. Member 1 không cần Owner của GCP project. Quyền nên cấp
theo least privilege và tách rõ quyền người dùng cá nhân với quyền của GitHub
Actions service account.

Phạm vi của Member 1 theo phân công:

- GitHub Actions workflows.
- PR validation, path filter, quality/security gates.
- OpenTofu fmt/validate/plan cho PR hạ tầng.
- Build/publish workflow phối hợp Member 2.
- GitOps update workflow, approval, post-deploy smoke test.
- Demo evidence cho pipeline.

## 1. Thông tin môi trường

| Mục | Giá trị |
| --- | --- |
| GCP project ID | `sagelms` |
| Project number | `384858175117` |
| Region | `asia-southeast1` |
| GKE cluster | `sagelms-devsecops-gke` |
| GitHub repository | `daithang59/sagelms` |
| GitHub WIF provider | `projects/384858175117/locations/global/workloadIdentityPools/sagelms-devsecops-github-pool/providers/github` |
| GitHub Actions GSA | `sagelms-devsecops-gha-sa@sagelms.iam.gserviceaccount.com` |
| OpenTofu state bucket | `sagelms-devsecops-tofu-state` |
| Evidence bucket | `sagelms-devsecops-evidence` |
| App namespace | `sagelms-devsecops` |

## 2. Quyền cần cấp cho Member 1

Các lệnh dưới đây chạy bởi Thắng hoặc người đang có Owner/IAM Admin.

```powershell
$projectId = "sagelms"
$member1Email = "member1@example.com"
```

### 2.1. GCP IAM cho tài khoản cá nhân

Quyền tối thiểu để Member 1 kiểm tra project, GKE, log/metric và Secret Manager
metadata. Không cấp quyền đọc secret value mặc định.

```powershell
gcloud projects add-iam-policy-binding $projectId `
  --member="user:$member1Email" `
  --role="roles/browser"

gcloud projects add-iam-policy-binding $projectId `
  --member="user:$member1Email" `
  --role="roles/container.developer"

gcloud projects add-iam-policy-binding $projectId `
  --member="user:$member1Email" `
  --role="roles/logging.viewer"

gcloud projects add-iam-policy-binding $projectId `
  --member="user:$member1Email" `
  --role="roles/monitoring.viewer"

gcloud projects add-iam-policy-binding $projectId `
  --member="user:$member1Email" `
  --role="roles/secretmanager.viewer"
```

Nếu Member 1 cần chạy `tofu plan` local với remote state, cấp quyền đọc state
bucket:

```powershell
gcloud storage buckets add-iam-policy-binding gs://sagelms-devsecops-tofu-state `
  --member="user:$member1Email" `
  --role="roles/storage.objectViewer"
```

Nếu Member 1 cần upload CI logs/reports làm evidence:

```powershell
gcloud storage buckets add-iam-policy-binding gs://sagelms-devsecops-evidence `
  --member="user:$member1Email" `
  --role="roles/storage.objectCreator"
```

Không cấp `roles/owner`, `roles/editor`, `roles/secretmanager.secretAccessor`
hoặc quyền apply infra cho tài khoản cá nhân nếu chưa có lý do rõ. Luồng deploy
nên chạy qua GitHub Actions service account và approval.

### 2.2. Kubernetes RBAC cho smoke test

IAM GCP cho phép lấy credential GKE, còn Kubernetes RBAC quyết định thao tác
trong cluster. Nếu Member 1 chỉ cần post-deploy check:

```powershell
kubectl create rolebinding member-1-app-runtime-view `
  --namespace sagelms-devsecops `
  --clusterrole=view `
  --user=$member1Email
```

Kiểm tra:

```powershell
kubectl auth can-i get pods -n sagelms-devsecops --as=$member1Email
kubectl auth can-i get deployments -n sagelms-devsecops --as=$member1Email
```

Nếu Member 1 cần port-forward để smoke test thủ công, tạo role riêng thay vì
cấp `cluster-admin`:

```powershell
kubectl create role member-1-port-forward `
  --namespace sagelms-devsecops `
  --verb=get,list `
  --resource=pods,services

kubectl create role member-1-pod-portforward `
  --namespace sagelms-devsecops `
  --verb=create `
  --resource=pods/portforward

kubectl create rolebinding member-1-port-forward `
  --namespace sagelms-devsecops `
  --role=member-1-port-forward `
  --user=$member1Email

kubectl create rolebinding member-1-pod-portforward `
  --namespace sagelms-devsecops `
  --role=member-1-pod-portforward `
  --user=$member1Email
```

### 2.3. GitHub repository permissions

Member 1 cần quyền trên GitHub repository để làm CI/CD:

```text
Repository role: Maintain hoặc Admin
```

Tối thiểu cần quyền:

- Tạo/sửa workflow trong `.github/workflows`.
- Quản lý GitHub Actions secrets/variables/environments.
- Cấu hình branch protection/check required status.
- Xem workflow runs và artifacts.
- Tạo PR GitOps update hoặc workflow commit nếu nhóm chọn automation trực tiếp.

Nếu không muốn cấp `Admin`, người giữ quyền Admin cần tự cấu hình branch
protection/environment theo đề xuất của Member 1.

## 3. Quyền cho GitHub Actions service account

GitHub Actions không dùng service account key JSON. Dự án đã có WIF provider và
GSA:

```text
sagelms-devsecops-gha-sa@sagelms.iam.gserviceaccount.com
```

### 3.1. Cho GitHub OIDC impersonate GSA

```powershell
$projectId = "sagelms"
$projectNumber = "384858175117"
$poolId = "sagelms-devsecops-github-pool"
$repo = "daithang59/sagelms"
$ghaSa = "sagelms-devsecops-gha-sa@sagelms.iam.gserviceaccount.com"
$principal = "principalSet://iam.googleapis.com/projects/$projectNumber/locations/global/workloadIdentityPools/$poolId/attribute.repository/$repo"

gcloud iam service-accounts add-iam-policy-binding $ghaSa `
  --project $projectId `
  --member=$principal `
  --role="roles/iam.workloadIdentityUser"
```

Không bind toàn bộ pool nếu không cần. Bind theo `attribute.repository` hoặc
điều kiện branch/environment để tránh workflow ngoài repo dùng nhầm GSA.

### 3.2. Quyền GCP cho infra plan trong CI

Nếu workflow chỉ chạy `tofu plan`/refresh read-only trên PR:

```powershell
gcloud projects add-iam-policy-binding $projectId `
  --member="serviceAccount:$ghaSa" `
  --role="roles/viewer"

gcloud projects add-iam-policy-binding $projectId `
  --member="serviceAccount:$ghaSa" `
  --role="roles/iam.securityReviewer"

gcloud storage buckets add-iam-policy-binding gs://sagelms-devsecops-tofu-state `
  --member="serviceAccount:$ghaSa" `
  --role="roles/storage.objectViewer"
```

Nếu workflow được phép upload evidence:

```powershell
gcloud storage buckets add-iam-policy-binding gs://sagelms-devsecops-evidence `
  --member="serviceAccount:$ghaSa" `
  --role="roles/storage.objectCreator"
```

Không cấp quyền apply/destroy hạ tầng cho GHA SA ở bước đầu nếu pipeline mới
dừng ở PR plan. Nếu sau này cần apply từ `main`, tách workflow apply riêng, gắn
GitHub Environment approval, và rà lại IAM với Thắng.

### 3.3. Quyền GKE cho post-deploy check trong CI

Nếu GitHub Actions cần chạy `kubectl rollout status` hoặc smoke test:

```powershell
gcloud projects add-iam-policy-binding $projectId `
  --member="serviceAccount:$ghaSa" `
  --role="roles/container.developer"

kubectl create rolebinding github-actions-post-deploy-view `
  --namespace sagelms-devsecops `
  --clusterrole=view `
  --user=$ghaSa
```

Nếu smoke test chỉ gọi public ingress bằng `curl`, không cần quyền Kubernetes.

## 4. Setup máy Member 1

### 4.1. Công cụ cần cài

- Git.
- GitHub CLI `gh`.
- Google Cloud CLI `gcloud`.
- OpenTofu nếu chạy infra plan local.
- `kubectl` và `gke-gcloud-auth-plugin` nếu chạy smoke test local.
- Node.js 20 nếu debug workflow frontend.
- Java 17 nếu debug workflow backend.

Kiểm tra:

```powershell
git --version
gh --version
gcloud --version
tofu version
kubectl version --client
gke-gcloud-auth-plugin --version
```

### 4.2. Đăng nhập GitHub và GCP

```powershell
gh auth login
gh repo view daithang59/sagelms

gcloud auth login
gcloud config set project sagelms
gcloud config set compute/region asia-southeast1
gcloud projects describe sagelms
```

Nếu cần Kubernetes:

```powershell
gcloud components install kubectl
gcloud components install gke-gcloud-auth-plugin
gcloud container clusters get-credentials sagelms-devsecops-gke `
  --region asia-southeast1 `
  --project sagelms
kubectl get ns
```

Nếu `kubectl` timeout, IP public của Member 1 chưa nằm trong
`master_authorized_networks`. Lấy IP:

```powershell
(Invoke-RestMethod "https://api.ipify.org") + "/32"
```

Gửi CIDR này cho người giữ `terraform.tfvars` để cập nhật OpenTofu.

## 5. GitHub Actions variables/secrets đề xuất

Các giá trị không nhạy cảm nên dùng GitHub Variables:

```powershell
gh variable set GCP_PROJECT_ID --repo daithang59/sagelms --body "sagelms"
gh variable set GCP_PROJECT_NUMBER --repo daithang59/sagelms --body "384858175117"
gh variable set GCP_REGION --repo daithang59/sagelms --body "asia-southeast1"
gh variable set GKE_CLUSTER --repo daithang59/sagelms --body "sagelms-devsecops-gke"
gh variable set GCP_WORKLOAD_IDENTITY_PROVIDER --repo daithang59/sagelms --body "projects/384858175117/locations/global/workloadIdentityPools/sagelms-devsecops-github-pool/providers/github"
gh variable set GCP_SERVICE_ACCOUNT --repo daithang59/sagelms --body "sagelms-devsecops-gha-sa@sagelms.iam.gserviceaccount.com"
```

Không tạo `GCP_SERVICE_ACCOUNT_KEY` hoặc lưu JSON key vào GitHub Secrets. Dùng
OIDC/WIF.

Secret nhạy cảm do Member 2/nhóm khác cung cấp, ví dụ Harbor robot credential,
chỉ tạo khi workflow build/push cần dùng. Nếu Harbor credential cũng được lưu
trong GCP Secret Manager, tránh copy dư sang GitHub trừ khi workflow thật sự
cần.

## 6. Workflow OIDC mẫu

Workflow muốn gọi GCP bằng WIF cần `id-token: write`:

```yaml
permissions:
  contents: read
  id-token: write

steps:
  - uses: actions/checkout@v4
  - uses: google-github-actions/auth@v2
    with:
      workload_identity_provider: ${{ vars.GCP_WORKLOAD_IDENTITY_PROVIDER }}
      service_account: ${{ vars.GCP_SERVICE_ACCOUNT }}
  - uses: google-github-actions/setup-gcloud@v2
  - run: gcloud projects describe ${{ vars.GCP_PROJECT_ID }}
```

GitOps update workflow cần thêm quyền GitHub tối thiểu:

```yaml
permissions:
  contents: write
  pull-requests: write
  id-token: write
```

Chỉ cấp `contents: write` cho job thật sự cần tạo commit/PR GitOps.

## 7. Lệnh kiểm tra nhanh

Kiểm tra WIF provider và GSA:

```powershell
gcloud iam workload-identity-pools providers describe github `
  --workload-identity-pool=sagelms-devsecops-github-pool `
  --location=global `
  --project=sagelms

gcloud iam service-accounts get-iam-policy `
  sagelms-devsecops-gha-sa@sagelms.iam.gserviceaccount.com `
  --project=sagelms
```

Kiểm tra GitHub workflows:

```powershell
gh workflow list --repo daithang59/sagelms
gh run list --repo daithang59/sagelms --limit 10
gh secret list --repo daithang59/sagelms
gh variable list --repo daithang59/sagelms
```

Kiểm tra CI hiện có:

```powershell
gh workflow view ci-pr.yml --repo daithang59/sagelms
```

## 8. Checklist bàn giao cho Member 1

```text
[ ] Member 1 có GitHub Maintain/Admin hoặc có người Admin hỗ trợ settings.
[ ] Member 1 có GCP roles/browser, container.developer, logging.viewer, monitoring.viewer, secretmanager.viewer.
[ ] Nếu chạy tofu plan local, Member 1 có storage.objectViewer trên state bucket.
[ ] Nếu upload evidence, Member 1 hoặc GHA SA có storage.objectCreator trên evidence bucket.
[ ] GitHub WIF principal được bind roles/iam.workloadIdentityUser vào GHA SA.
[ ] GHA SA có roles/viewer + roles/iam.securityReviewer cho infra plan read-only.
[ ] Workflow dùng OIDC/WIF, không dùng service account key JSON.
[ ] GitHub variables GCP_* đã được tạo.
[ ] Nếu workflow post-deploy dùng kubectl, GHA SA có GKE IAM + Kubernetes RBAC view.
[ ] IP của Member 1 được allowlist nếu chạy kubectl local.
```

## 9. Tài liệu chính thức

- GitHub OIDC với Google Cloud: `https://docs.github.com/actions/deployment/security-hardening-your-deployments/configuring-openid-connect-in-google-cloud-platform`
- GitHub OIDC permissions: `https://docs.github.com/en/actions/reference/security/oidc`
- GitHub workflow permissions: `https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax`
- Google Workload Identity Federation: `https://cloud.google.com/iam/docs/workload-identity-federation`
- GKE IAM/RBAC access control: `https://cloud.google.com/kubernetes-engine/docs/concepts/access-control`
