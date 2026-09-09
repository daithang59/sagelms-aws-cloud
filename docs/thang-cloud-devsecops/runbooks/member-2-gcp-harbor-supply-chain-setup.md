# Member 2 GCP/Harbor Supply Chain Setup Runbook

Last updated: 2026-05-21.

Runbook này hướng dẫn cấp quyền và setup cho Member 2, người phụ trách Artifact
& Supply Chain của SageLMS. Member 2 không cần Owner của GCP project. Quyền GCP
chỉ nên cấp cho phần cần tích hợp với Secret Manager/evidence/GKE debug; quyền
Harbor và GitHub được tách riêng.

Phạm vi của Member 2 theo phân công:

- Dockerfile cho frontend, backend services, AI Tutor và worker.
- Docker BuildKit, image tag theo git SHA.
- Harbor project, robot account, retention policy.
- Trivy image scan, image digest, SBOM.
- Cosign signing.
- Image-related Kyverno policy draft.
- Cung cấp Harbor pull secret cho GKE qua Google Secret Manager.

## 1. Thông tin môi trường

| Mục | Giá trị |
| --- | --- |
| GCP project ID | `sagelms` |
| Region | `asia-southeast1` |
| Harbor registry convention | `harbor.sagelms.id.vn/sagelms-app/<service>` |
| Harbor pull secret in GSM | `sagelms-devsecops-harbor-pull-secret` |
| Kubernetes pull secret | `harbor-pull-secret` |
| App namespace | `sagelms-devsecops` |
| Evidence bucket | `sagelms-devsecops-evidence` |
| Materials bucket | `sagelms-devsecops-materials` |

Current runtime overlay reads the Harbor pull secret through:

```text
infra/k8s/devsecops/apps/harbor-pull-externalsecret.yaml
```

That ExternalSecret expects the Google Secret Manager value to be a Docker config
JSON with key `.dockerconfigjson`.

## 2. Quyền cần cấp cho Member 2

Các lệnh dưới đây chạy bởi Thắng hoặc người đang có Owner/IAM Admin.

```powershell
$projectId = "sagelms"
$member2Email = "member2@example.com"
```

### 2.1. GCP IAM tối thiểu

Cho phép Member 2 nhìn project và thêm version mới cho đúng secret Harbor pull.
Không cấp quyền đọc toàn bộ secret value mặc định.

```powershell
gcloud projects add-iam-policy-binding $projectId `
  --member="user:$member2Email" `
  --role="roles/browser"

gcloud secrets add-iam-policy-binding sagelms-devsecops-harbor-pull-secret `
  --project $projectId `
  --member="user:$member2Email" `
  --role="roles/secretmanager.viewer"

gcloud secrets add-iam-policy-binding sagelms-devsecops-harbor-pull-secret `
  --project $projectId `
  --member="user:$member2Email" `
  --role="roles/secretmanager.secretVersionAdder"
```

Nếu Member 2 cần disable/destroy secret versions cũ khi rotate credential, dùng
`roles/secretmanager.secretVersionManager` trên đúng secret này. Không cấp
project-wide nếu chỉ quản lý Harbor pull secret.

```powershell
gcloud secrets add-iam-policy-binding sagelms-devsecops-harbor-pull-secret `
  --project $projectId `
  --member="user:$member2Email" `
  --role="roles/secretmanager.secretVersionManager"
```

Nếu Member 2 cần upload scan report/SBOM/signature evidence:

```powershell
gcloud storage buckets add-iam-policy-binding gs://sagelms-devsecops-evidence `
  --member="user:$member2Email" `
  --role="roles/storage.objectCreator"

gcloud storage buckets add-iam-policy-binding gs://sagelms-devsecops-materials `
  --member="user:$member2Email" `
  --role="roles/storage.objectCreator"
```

Nếu Member 2 cần debug `ImagePullBackOff` trực tiếp trên GKE:

```powershell
gcloud projects add-iam-policy-binding $projectId `
  --member="user:$member2Email" `
  --role="roles/container.developer"

kubectl create rolebinding member-2-app-runtime-view `
  --namespace sagelms-devsecops `
  --clusterrole=view `
  --user=$member2Email
```

Nếu chỉ bàn giao image/digest/credential cho Member 3 debug runtime, không cần
cấp quyền GKE cho Member 2.

### 2.2. Harbor permissions

Trong Harbor project `sagelms-app`, Member 2 nên có:

```text
Harbor role: Project Admin
```

Lý do: Member 2 cần tạo robot account, retention policy, scan policy và quản lý
image artifacts.

Robot accounts đề xuất:

| Robot account | Quyền | Dùng cho |
| --- | --- | --- |
| `robot-sagelms-ci-push` | push + pull | GitHub Actions build/publish |
| `robot-sagelms-gke-pull` | pull only | GKE `harbor-pull-secret` |

Không dùng chung robot push credential cho GKE pull secret. GKE chỉ cần pull.

### 2.3. GitHub repository permissions

Member 2 cần quyền trên repo để sửa Dockerfile, workflow build/publish và tài
liệu supply chain:

```text
Repository role: Write
```

Nếu Member 2 tự tạo GitHub Actions secrets/variables cho Harbor credential,
GitHub docs cho phép collaborator có quyền write tạo secrets trong repository
organization. Nếu repo settings bị giới hạn, người giữ Admin/Maintain cần hỗ
trợ phần secrets/environment.

## 3. Setup máy Member 2

### 3.1. Công cụ cần cài

- Git.
- Docker Desktop hoặc Docker Engine.
- Google Cloud CLI `gcloud`.
- GitHub CLI `gh`.
- Trivy.
- Cosign.
- Java 17/Maven nếu build backend local.
- Node.js 20 nếu build frontend local.
- Python 3.11 nếu build AI Tutor local.
- `kubectl` optional nếu Member 2 debug runtime.

Kiểm tra:

```powershell
git --version
docker version
gcloud --version
gh --version
trivy --version
cosign version
```

### 3.2. Đăng nhập GCP/GitHub

```powershell
gcloud auth login
gcloud config set project sagelms
gcloud projects describe sagelms

gh auth login
gh repo view daithang59/sagelms
```

## 4. Image naming convention

Format chuẩn:

```text
harbor.sagelms.id.vn/sagelms-app/<service-name>:<git-sha>
harbor.sagelms.id.vn/sagelms-app/<service-name>@sha256:<digest>
```

Không dùng `latest`. Runtime GitOps nên pin bằng digest.

Services hiện tại:

```text
gateway
auth-service
course-service
content-service
progress-service
assessment-service
worker
web
ai-tutor-service
```

`ai-tutor-service` chưa nằm trong overlay app hiện tại, nhưng vẫn có thể chuẩn
bị Dockerfile nếu nhóm mở rộng phạm vi.

## 5. Build, scan, push và ký image

Ví dụ với `auth-service`:

```powershell
$service = "auth-service"
$sha = git rev-parse --short HEAD
$image = "harbor.sagelms.id.vn/sagelms-app/$service`:$sha"

docker build -t $image services/$service
trivy image --severity HIGH,CRITICAL --exit-code 1 $image
docker push $image
```

Resolve digest:

```powershell
$repoDigest = docker inspect --format='{{index .RepoDigests 0}}' $image
$repoDigest
```

Generate SBOM:

```powershell
trivy image --format cyclonedx --output "$service-sbom.cdx.json" $repoDigest
```

Sign bằng Cosign. Trong GitHub Actions, dùng keyless signing với OIDC; workflow
cần `id-token: write`. Local signing có thể mở browser để xác thực OIDC.

```powershell
cosign sign $repoDigest
cosign verify $repoDigest
```

Thông tin bàn giao cho Member 1/3 sau mỗi image:

```text
Service: auth-service
Git SHA: <sha>
Image tag: harbor.sagelms.id.vn/sagelms-app/auth-service:<sha>
Image digest: harbor.sagelms.id.vn/sagelms-app/auth-service@sha256:<digest>
Trivy: passed hoặc report path
SBOM: auth-service-sbom.cdx.json
Cosign: signed/verified
```

## 6. Tạo Harbor pull secret cho GKE qua Secret Manager

Tạo Docker config JSON bằng robot pull-only. Dùng thư mục Docker config tạm để
không vô tình upload credential registry khác trên máy cá nhân.

```powershell
$projectId = "sagelms"
$dockerConfig = Join-Path $env:TEMP "sagelms-harbor-dockerconfig"
New-Item -ItemType Directory -Force $dockerConfig | Out-Null
$oldDockerConfig = $env:DOCKER_CONFIG
$env:DOCKER_CONFIG = $dockerConfig
$secureToken = Read-Host "Harbor robot pull token" -AsSecureString
$bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secureToken)
$plainToken = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($bstr)

$plainToken | docker login harbor.sagelms.id.vn `
  --username "<robot-sagelms-gke-pull>" `
  --password-stdin

gcloud secrets versions add sagelms-devsecops-harbor-pull-secret `
  --project $projectId `
  --data-file="$dockerConfig\config.json"

[Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr)

if ($oldDockerConfig) {
  $env:DOCKER_CONFIG = $oldDockerConfig
} else {
  Remove-Item Env:\DOCKER_CONFIG
}
Remove-Item -Recurse -Force $dockerConfig
Remove-Variable dockerConfig, oldDockerConfig, projectId, secureToken, bstr, plainToken
```

Không commit Docker config JSON, robot token, `.env`, SBOM có secret, hoặc scan
report chứa credential. Nếu phải lưu evidence, rà lại nội dung trước khi upload.

Kiểm tra version đã thêm, không đọc value:

```powershell
gcloud secrets versions list sagelms-devsecops-harbor-pull-secret `
  --project sagelms `
  --filter="state:enabled" `
  --format="table(name,state,createTime)"
```

Member 3 kiểm tra ESO đồng bộ:

```powershell
kubectl -n sagelms-devsecops get externalsecret harbor-pull-secret
kubectl -n sagelms-devsecops get secret harbor-pull-secret -o jsonpath='{.type}'
```

Kết quả type mong muốn:

```text
kubernetes.io/dockerconfigjson
```

## 7. GitHub Actions integration notes

Build/publish workflow do Member 1 và Member 2 phối hợp. Job build image cần:

```yaml
permissions:
  contents: read
  id-token: write
```

Nếu job tạo PR cập nhật digest vào GitOps overlay, job đó cần:

```yaml
permissions:
  contents: write
  pull-requests: write
```

Không ký mutable tag; ký digest:

```bash
cosign sign harbor.sagelms.id.vn/sagelms-app/auth-service@sha256:<digest>
```

Không đưa Harbor robot token vào source code hoặc Docker build args. Nếu workflow
cần login Harbor, dùng GitHub secret/environment secret hoặc OIDC-compatible
registry auth nếu Harbor được cấu hình hỗ trợ.

## 8. Troubleshooting nhanh

### `gcloud secrets versions add` bị 403

Kiểm tra Member 2 có role trên đúng secret:

```powershell
gcloud secrets get-iam-policy sagelms-devsecops-harbor-pull-secret --project sagelms
```

Cần ít nhất:

```text
roles/secretmanager.secretVersionAdder
```

Nếu chỉ có `roles/secretmanager.viewer`, Member 2 xem được metadata nhưng không
thêm version.

### GKE báo `ImagePullBackOff`

Kiểm tra theo thứ tự:

```powershell
kubectl -n sagelms-devsecops describe pod <pod-name>
kubectl -n sagelms-devsecops get secret harbor-pull-secret
kubectl -n sagelms-devsecops get externalsecret harbor-pull-secret
```

Nguyên nhân thường gặp:

- Robot pull token sai hoặc hết hạn.
- Docker config JSON không đúng format.
- Image name/tag/digest không tồn tại trong Harbor.
- ServiceAccount chưa có `imagePullSecrets`.
- Harbor domain/TLS chưa truy cập được từ GKE nodes.

### Trivy fail vì vulnerability Critical/High

Không bỏ qua bằng cách tắt scan. Cần:

- Cập nhật base image/dependency.
- Ghi allowlist có lý do nếu vulnerability không exploitable trong phạm vi demo.
- Lưu report làm evidence.

## 10. Checklist bàn giao cho Member 2

```text
[ ] Member 2 có GitHub Write hoặc quyền phù hợp để sửa Dockerfile/workflow.
[ ] Member 2 có Harbor Project Admin trong project sagelms-app.
[ ] Có robot CI push và robot GKE pull tách riêng.
[ ] Member 2 có roles/browser trên project sagelms.
[ ] Member 2 có roles/secretmanager.viewer + roles/secretmanager.secretVersionAdder trên secret sagelms-devsecops-harbor-pull-secret.
[ ] Nếu cần evidence, có storage.objectCreator trên evidence/materials bucket.
[ ] Nếu cần debug runtime, có container.developer + Kubernetes RBAC view.
[ ] Docker/Trivy/Cosign đã cài và chạy được.
[ ] Image tag dùng git SHA, không dùng latest.
[ ] Image được scan trước khi push hoặc trước khi promotion.
[ ] Digest, SBOM và Cosign verification được bàn giao cho Member 1/3.
[ ] Harbor pull secret đã có enabled version trong Secret Manager.
```

## 11. Tài liệu chính thức

- Secret Manager add secret version: `https://cloud.google.com/secret-manager/docs/add-secret-version`
- Secret Manager IAM roles: `https://cloud.google.com/iam/docs/roles-permissions/secretmanager`
- GitHub Actions secrets: `https://docs.github.com/en/actions/how-tos/write-workflows/choose-what-workflows-do/use-secrets`
- GitHub OIDC permissions: `https://docs.github.com/en/actions/reference/security/oidc`
- Sigstore/Cosign signing overview: `https://docs.sigstore.dev/cosign/signing/overview/`
