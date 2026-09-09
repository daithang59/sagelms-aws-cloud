# Member 1 GCP Usage Guide

Last updated: 2026-05-21.

Tài liệu này dành cho Member 1 sau khi Thắng/admin đã cấp quyền theo
`member-1-gcp-github-actions-setup.md`. Mục tiêu là hướng dẫn Member 1 kết nối
vào GCP và dùng các lệnh phục vụ workload CI/CD Automation, không phải hướng dẫn
cấp quyền.

Phạm vi của Member 1:

- GitHub Actions PR validation và quality/security gates.
- Workload Identity Federation cho GitHub Actions.
- OpenTofu fmt/validate/plan cho PR hạ tầng.
- GitOps update workflow và post-deploy smoke test.
- Lưu evidence pipeline khi cần.

## 1. Thông tin cần nhớ

| Mục | Giá trị |
| --- | --- |
| GCP project ID | `sagelms` |
| Project number | `384858175117` |
| Region | `asia-southeast1` |
| GKE cluster | `sagelms-devsecops-gke` |
| GitHub repository | `daithang59/sagelms` |
| GitHub Actions GSA | `sagelms-devsecops-gha-sa@sagelms.iam.gserviceaccount.com` |
| WIF provider | `projects/384858175117/locations/global/workloadIdentityPools/sagelms-devsecops-github-pool/providers/github` |
| OpenTofu env path | `infra/opentofu/envs/devsecops` |
| App namespace | `sagelms-devsecops` |
| Evidence bucket | `gs://sagelms-devsecops-evidence` |

## 2. Cài công cụ trên máy cá nhân

Trên Windows, Member 1 cần tối thiểu:

- Git.
- GitHub CLI `gh`.
- Google Cloud CLI `gcloud`.
- OpenTofu nếu chạy infra plan local.
- `kubectl` + `gke-gcloud-auth-plugin` nếu cần smoke test GKE local.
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

Nếu thiếu `kubectl` hoặc plugin GKE:

```powershell
gcloud components install kubectl
gcloud components install gke-gcloud-auth-plugin
```

## 3. Đăng nhập GCP và kiểm tra quyền

```powershell
gcloud auth login
gcloud config set project sagelms
gcloud config set compute/region asia-southeast1
gcloud auth list
gcloud config list
gcloud projects describe sagelms
```

Nếu `gcloud projects describe sagelms` lỗi `403`, quyền GCP chưa được cấp đúng
hoặc đang login sai Google account.

Kiểm tra các tài nguyên Member 1 thường cần xem:

```powershell
gcloud container clusters describe sagelms-devsecops-gke `
  --region asia-southeast1 `
  --project sagelms

gcloud iam workload-identity-pools providers describe github `
  --workload-identity-pool=sagelms-devsecops-github-pool `
  --location=global `
  --project=sagelms

gcloud iam service-accounts describe `
  sagelms-devsecops-gha-sa@sagelms.iam.gserviceaccount.com `
  --project=sagelms
```

## 4. Đăng nhập GitHub và kiểm tra workflow

```powershell
gh auth login
gh repo view daithang59/sagelms
gh workflow list --repo daithang59/sagelms
gh run list --repo daithang59/sagelms --limit 10
```

Kiểm tra workflow PR hiện có:

```powershell
gh workflow view ci-pr.yml --repo daithang59/sagelms
```

Kiểm tra variables/secrets đã được cấu hình:

```powershell
gh variable list --repo daithang59/sagelms
gh secret list --repo daithang59/sagelms
```

Các GitHub variables GCP nên có:

```text
GCP_PROJECT_ID=sagelms
GCP_PROJECT_NUMBER=384858175117
GCP_REGION=asia-southeast1
GKE_CLUSTER=sagelms-devsecops-gke
GCP_WORKLOAD_IDENTITY_PROVIDER=projects/384858175117/locations/global/workloadIdentityPools/sagelms-devsecops-github-pool/providers/github
GCP_SERVICE_ACCOUNT=sagelms-devsecops-gha-sa@sagelms.iam.gserviceaccount.com
```

Không tạo hoặc dùng `GCP_SERVICE_ACCOUNT_KEY`. Dự án dùng OIDC/WIF, không dùng
service account key JSON.

## 5. Kiểm tra Workload Identity Federation

Xem IAM policy của GHA service account:

```powershell
gcloud iam service-accounts get-iam-policy `
  sagelms-devsecops-gha-sa@sagelms.iam.gserviceaccount.com `
  --project=sagelms
```

Kết quả cần có binding `roles/iam.workloadIdentityUser` cho repository
`daithang59/sagelms`.

Workflow muốn gọi GCP bằng OIDC phải có:

```yaml
permissions:
  contents: read
  id-token: write
```

Step auth mẫu:

```yaml
- uses: google-github-actions/auth@v2
  with:
    workload_identity_provider: ${{ vars.GCP_WORKLOAD_IDENTITY_PROVIDER }}
    service_account: ${{ vars.GCP_SERVICE_ACCOUNT }}
- uses: google-github-actions/setup-gcloud@v2
- run: gcloud projects describe ${{ vars.GCP_PROJECT_ID }}
```

Nếu job cần tạo PR/commit GitOps update, chỉ job đó mới dùng:

```yaml
permissions:
  contents: write
  pull-requests: write
  id-token: write
```

## 6. Chạy OpenTofu check local

Member 1 có thể chạy check read-only để debug workflow infra. Không commit
`terraform.tfvars`, `*.tfplan`, state file hoặc token.

```powershell
cd C:\NT548_Project\SageLMS\sagelms\infra\opentofu\envs\devsecops
tofu fmt -check -recursive ..\..
tofu init
tofu validate
tofu plan -no-color -detailed-exitcode
```

Ý nghĩa exit code của `tofu plan -detailed-exitcode`:

```text
0 = không có thay đổi
1 = lỗi
2 = có thay đổi trong plan
```

Nếu `tofu init/plan` lỗi đọc state bucket, báo Thắng kiểm tra quyền
`storage.objectViewer` trên bucket `sagelms-devsecops-tofu-state`.

## 7. Lấy kubeconfig để smoke test local

Chỉ cần bước này nếu Member 1 phải chạy `kubectl rollout status`, port-forward,
hoặc kiểm tra app trong GKE.

```powershell
gcloud container clusters get-credentials sagelms-devsecops-gke `
  --region asia-southeast1 `
  --project sagelms

kubectl config current-context
kubectl get ns
kubectl get pods -n sagelms-devsecops
```

Kiểm tra quyền Kubernetes:

```powershell
kubectl auth can-i get pods -n sagelms-devsecops
kubectl auth can-i get deployments -n sagelms-devsecops
```

Nếu `kubectl` timeout, IP public của máy chưa nằm trong
`master_authorized_networks`. Lấy IP rồi gửi cho Thắng:

```powershell
(Invoke-RestMethod "https://api.ipify.org") + "/32"
```

Nếu `kubectl` trả `Forbidden`, quyền Kubernetes RBAC chưa đủ cho smoke test.

## 8. Post-deploy smoke test

Kiểm tra rollout:

```powershell
kubectl rollout status deployment/gateway -n sagelms-devsecops
kubectl rollout status deployment/auth-service -n sagelms-devsecops
kubectl rollout status deployment/web -n sagelms-devsecops
```

Port-forward gateway:

```powershell
kubectl port-forward svc/gateway 8080:8080 -n sagelms-devsecops
curl http://localhost:8080/actuator/health
```

Port-forward web:

```powershell
kubectl port-forward svc/web 3000:80 -n sagelms-devsecops
curl http://localhost:3000/health
```

Nếu smoke test chạy trong GitHub Actions và chỉ gọi public Ingress bằng `curl`,
workflow không cần kubeconfig. Nếu workflow chạy `kubectl`, phải dùng WIF +
`gcloud container clusters get-credentials` trong job.

## 9. Upload evidence nếu cần

Lưu workflow evidence local trước, rà lại không chứa secret, rồi upload:

```powershell
gcloud storage cp .\ci-summary.txt gs://sagelms-devsecops-evidence/ci/
gcloud storage cp .\post-deploy-smoke.txt gs://sagelms-devsecops-evidence/ci/
```

Không upload:

- Access token.
- Secret value.
- Service account key JSON.
- Harbor robot token.
- `.env`, `terraform.tfvars`, kubeconfig.

## 10. Troubleshooting nhanh

### `gcloud projects describe sagelms` bị 403

Đang login sai account hoặc thiếu GCP IAM. Kiểm tra:

```powershell
gcloud auth list
gcloud config list
```

### GitHub Actions auth GCP lỗi

Kiểm tra:

```powershell
gh run view --repo daithang59/sagelms --log
gcloud iam service-accounts get-iam-policy `
  sagelms-devsecops-gha-sa@sagelms.iam.gserviceaccount.com `
  --project=sagelms
```

Nguyên nhân thường gặp:

- Workflow thiếu `id-token: write`.
- Sai `GCP_WORKLOAD_IDENTITY_PROVIDER`.
- Sai `GCP_SERVICE_ACCOUNT`.
- GHA service account chưa có binding `roles/iam.workloadIdentityUser`.
- WIF provider giới hạn repo/branch không khớp workflow đang chạy.

### `tofu plan` lỗi credential

Nếu chạy local:

```powershell
gcloud auth application-default login
```

Hoặc dùng token tạm trong phiên shell:

```powershell
$env:GOOGLE_OAUTH_ACCESS_TOKEN = gcloud auth print-access-token
```

### `kubectl` timeout

IP chưa được allowlist vào `master_authorized_networks`.

```powershell
(Invoke-RestMethod "https://api.ipify.org") + "/32"
```

Gửi CIDR này cho người giữ file `terraform.tfvars` local.

## 11. Checklist cho Member 1

```text
[ ] Cài Git, gh, gcloud, OpenTofu.
[ ] Cài kubectl + gke-gcloud-auth-plugin nếu cần smoke test local.
[ ] `gcloud auth login` đúng account.
[ ] `gcloud projects describe sagelms` chạy được.
[ ] `gh repo view daithang59/sagelms` chạy được.
[ ] GitHub variables GCP_* tồn tại.
[ ] Workflow dùng OIDC/WIF, không dùng service account key JSON.
[ ] `tofu fmt/init/validate/plan` chạy được nếu cần debug infra workflow.
[ ] `kubectl get pods -n sagelms-devsecops` chạy được nếu cần smoke test local.
[ ] Evidence upload không chứa secret.
```

## 12. Tài liệu liên quan

- `docs/thang-cloud-devsecops/runbooks/member-1-gcp-github-actions-setup.md` - quyền cần cấp cho Member 1.
- `infra/opentofu/outputs.md` - thông tin GCP/GKE/WIF bàn giao.
- `.github/workflows/ci-pr.yml` - workflow PR hiện tại.
- `docs/runbooks/devsecops-cloud-iac-manual-operations.md` - runbook Cloud/IaC.
