# Member 2 GCP Usage Guide

Last updated: 2026-05-21.

Tài liệu này dành cho Member 2 sau khi Thắng/admin đã cấp quyền theo
`member-2-gcp-harbor-supply-chain-setup.md`. Mục tiêu là hướng dẫn Member 2 kết
nối vào GCP và dùng các lệnh phục vụ workload Artifact & Supply Chain, không
phải hướng dẫn cấp quyền.

Phạm vi của Member 2:

- Dockerfile, Docker BuildKit và image tag.
- Harbor image push/pull, robot account.
- Trivy image scan, SBOM.
- Cosign signing.
- Cập nhật Harbor pull secret vào Google Secret Manager.
- Bàn giao image digest/evidence cho Member 1 và Member 3.

## 1. Thông tin cần nhớ

| Mục | Giá trị |
| --- | --- |
| GCP project ID | `sagelms` |
| Region | `asia-southeast1` |
| Harbor registry | `harbor.sagelms.id.vn` |
| Harbor project | `sagelms-app` |
| Image format | `harbor.sagelms.id.vn/sagelms-app/<service>:<git-sha>` |
| Runtime image format | `harbor.sagelms.id.vn/sagelms-app/<service>@sha256:<digest>` |
| GSM Harbor pull secret | `sagelms-devsecops-harbor-pull-secret` |
| Kubernetes pull secret | `harbor-pull-secret` |
| App namespace | `sagelms-devsecops` |
| Evidence bucket | `gs://sagelms-devsecops-evidence` |
| Materials bucket | `gs://sagelms-devsecops-materials` |

## 2. Cài công cụ trên máy cá nhân

Trên Windows, Member 2 cần:

- Git.
- Docker Desktop hoặc Docker Engine.
- Google Cloud CLI `gcloud`.
- GitHub CLI `gh`.
- Trivy.
- Cosign.
- Java 17/Maven nếu build backend local.
- Node.js 20 nếu build frontend local.
- Python 3.11 nếu build AI Tutor local.
- `kubectl` optional nếu cần debug `ImagePullBackOff`.

Kiểm tra:

```powershell
git --version
docker version
gcloud --version
gh --version
trivy --version
cosign version
```

Nếu cần debug GKE:

```powershell
gcloud components install kubectl
gcloud components install gke-gcloud-auth-plugin
kubectl version --client
gke-gcloud-auth-plugin --version
```

## 3. Đăng nhập GCP và GitHub

```powershell
gcloud auth login
gcloud config set project sagelms
gcloud config set compute/region asia-southeast1
gcloud auth list
gcloud projects describe sagelms

gh auth login
gh repo view daithang59/sagelms
```

Nếu `gcloud projects describe sagelms` lỗi `403`, quyền GCP chưa được cấp đúng
hoặc đang login sai Google account.

## 4. Kiểm tra quyền Secret Manager cho Harbor pull secret

Member 2 cần thêm version mới cho đúng secret này:

```text
sagelms-devsecops-harbor-pull-secret
```

Kiểm tra metadata và version, không đọc value:

```powershell
gcloud secrets describe sagelms-devsecops-harbor-pull-secret --project sagelms

gcloud secrets versions list sagelms-devsecops-harbor-pull-secret `
  --project sagelms `
  --filter="state:enabled" `
  --format="table(name,state,createTime)"
```

Nếu lệnh `versions list` chạy được nhưng `versions add` bị 403, thiếu quyền
`roles/secretmanager.secretVersionAdder` trên secret này.

## 5. Đăng nhập Harbor

Không dùng robot token của GKE pull để push image. Cần tách:

```text
robot-sagelms-ci-push  = push + pull
robot-sagelms-gke-pull = pull only
```

Đăng nhập Harbor để push image:

```powershell
$secureToken = Read-Host "Harbor CI push robot token" -AsSecureString
$bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secureToken)
$plainToken = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($bstr)
$plainToken | docker login harbor.sagelms.id.vn `
  --username "<robot-sagelms-ci-push>" `
  --password-stdin
[Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr)
Remove-Variable secureToken, bstr, plainToken
```

Không gõ token trực tiếp vào command line bằng `--password`, vì có thể lưu vào
shell history hoặc log.

## 6. Build, scan, push image

Ví dụ với `auth-service`:

```powershell
$service = "auth-service"
$sha = git rev-parse --short HEAD
$image = "harbor.sagelms.id.vn/sagelms-app/$service`:$sha"

docker build -t $image services/$service
trivy image --severity HIGH,CRITICAL --exit-code 1 $image
docker push $image
```

Ví dụ với `gateway`:

```powershell
$service = "gateway"
$sha = git rev-parse --short HEAD
$image = "harbor.sagelms.id.vn/sagelms-app/$service`:$sha"

docker build -t $image services/$service
trivy image --severity HIGH,CRITICAL --exit-code 1 $image
docker push $image
```

Ví dụ với `web`, nếu cần build arg cho API URL:

```powershell
$service = "web"
$sha = git rev-parse --short HEAD
$image = "harbor.sagelms.id.vn/sagelms-app/$service`:$sha"

docker build `
  --build-arg VITE_API_URL=/api/v1 `
  -t $image `
  apps/web

trivy image --severity HIGH,CRITICAL --exit-code 1 $image
docker push $image
```

Không dùng tag `latest`. Tag chính dùng short git SHA.

## 7. Resolve digest, tạo SBOM và ký image

Sau khi push:

```powershell
$repoDigest = docker inspect --format='{{index .RepoDigests 0}}' $image
$repoDigest
```

Tạo SBOM CycloneDX:

```powershell
trivy image --format cyclonedx --output "$service-sbom.cdx.json" $repoDigest
```

Ký image digest bằng Cosign:

```powershell
cosign sign $repoDigest
cosign verify $repoDigest
```

Chỉ ký digest, không ký mutable tag.

Thông tin cần bàn giao cho Member 1/3:

```text
Service: <service>
Git SHA: <sha>
Image tag: harbor.sagelms.id.vn/sagelms-app/<service>:<sha>
Image digest: harbor.sagelms.id.vn/sagelms-app/<service>@sha256:<digest>
Trivy result: passed hoặc report path
SBOM: <service>-sbom.cdx.json
Cosign: signed/verified
```

## 8. Cập nhật Harbor pull secret vào GCP Secret Manager

Chỉ làm bước này bằng robot pull-only cho GKE.

Tạo Docker config JSON tạm:

```powershell
$projectId = "sagelms"
$dockerConfig = Join-Path $env:TEMP "sagelms-harbor-dockerconfig"
New-Item -ItemType Directory -Force $dockerConfig | Out-Null
$oldDockerConfig = $env:DOCKER_CONFIG
$env:DOCKER_CONFIG = $dockerConfig
$secureToken = Read-Host "Harbor GKE pull robot token" -AsSecureString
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
Remove-Variable projectId, dockerConfig, oldDockerConfig, secureToken, bstr, plainToken
```

Kiểm tra đã có version enabled, không đọc value:

```powershell
gcloud secrets versions list sagelms-devsecops-harbor-pull-secret `
  --project sagelms `
  --filter="state:enabled" `
  --format="table(name,state,createTime)"
```

Không commit:

- `config.json` Docker.
- Robot token.
- `.env`.
- Scan report có credential.
- Bất kỳ file secret nào.

## 9. Upload SBOM/report/evidence nếu cần

Rà lại file không chứa secret trước khi upload:

```powershell
gcloud storage cp .\auth-service-sbom.cdx.json gs://sagelms-devsecops-evidence/sbom/
gcloud storage cp .\trivy-auth-service.txt gs://sagelms-devsecops-evidence/trivy/
```

Nếu bị 403, thiếu quyền `storage.objectCreator` trên evidence bucket.

## 10. Optional: kiểm tra GKE khi image pull lỗi

Chỉ cần nếu Member 2 được giao debug runtime.

```powershell
gcloud container clusters get-credentials sagelms-devsecops-gke `
  --region asia-southeast1 `
  --project sagelms

kubectl get pods -n sagelms-devsecops
kubectl get externalsecret harbor-pull-secret -n sagelms-devsecops
kubectl get secret harbor-pull-secret -n sagelms-devsecops -o jsonpath='{.type}'
```

Type mong muốn:

```text
kubernetes.io/dockerconfigjson
```

Debug pod lỗi:

```powershell
kubectl describe pod <pod-name> -n sagelms-devsecops
```

Nếu `kubectl` timeout, IP public của máy chưa nằm trong
`master_authorized_networks`. Lấy IP rồi gửi cho Thắng:

```powershell
(Invoke-RestMethod "https://api.ipify.org") + "/32"
```

Nếu `kubectl` trả `Forbidden`, quyền Kubernetes RBAC chưa đủ. Member 2 vẫn có
thể bàn giao image/digest/Harbor credential cho Member 3 debug runtime.

## 11. Troubleshooting nhanh

### `docker push` bị unauthorized

Kiểm tra:

- Đang dùng robot push, không phải robot pull.
- Robot account còn hiệu lực.
- Harbor project là `sagelms-app`.
- Image name đúng `harbor.sagelms.id.vn/sagelms-app/<service>:<sha>`.

### Trivy fail vì High/Critical

Không tắt scan để pass. Cần:

- Cập nhật base image hoặc dependency.
- Nếu không exploitable trong demo, ghi allowlist có lý do.
- Lưu report để bảo vệ quyết định.

### `gcloud secrets versions add` bị 403

Kiểm tra quyền trên đúng secret:

```powershell
gcloud secrets get-iam-policy sagelms-devsecops-harbor-pull-secret --project sagelms
```

Cần có `roles/secretmanager.secretVersionAdder` hoặc quyền tương đương trên
secret `sagelms-devsecops-harbor-pull-secret`.

### GKE `ImagePullBackOff`

Nguyên nhân thường gặp:

- Harbor pull secret chưa đồng bộ từ ESO.
- Docker config JSON sai format.
- Robot pull token sai hoặc hết hạn.
- Image digest không tồn tại.
- Harbor TLS/domain không truy cập được từ GKE nodes.

## 12. Checklist cho Member 2

```text
[ ] Cài Git, Docker, gcloud, gh, Trivy, Cosign.
[ ] `gcloud auth login` đúng account.
[ ] `gcloud projects describe sagelms` chạy được.
[ ] Xem được metadata secret sagelms-devsecops-harbor-pull-secret.
[ ] Đăng nhập Harbor bằng robot push để push image.
[ ] Đăng nhập Harbor bằng robot pull khi tạo GKE pull secret.
[ ] Image tag dùng git SHA, không dùng latest.
[ ] Trivy scan chạy trước khi push hoặc trước promotion.
[ ] Resolve được image digest sau khi push.
[ ] SBOM được tạo bằng Trivy.
[ ] Cosign ký và verify image digest.
[ ] Harbor pull secret đã có enabled version trong Secret Manager.
[ ] Bàn giao digest/SBOM/scan/signature cho Member 1 và Member 3.
```

## 13. Tài liệu liên quan

- `docs/thang-cloud-devsecops/runbooks/member-2-gcp-harbor-supply-chain-setup.md` - quyền cần cấp cho Member 2.
- `docs/runbooks/secret-manager-values-guide.md` - cách quản lý Secret Manager values.
- `infra/k8s/devsecops/apps/harbor-pull-externalsecret.yaml` - mapping Harbor pull secret.
- `docs/thang-cloud-devsecops/tong-hop-k8s-app-manifests-devsecops-sagelms.md` - manifest app và image convention.
