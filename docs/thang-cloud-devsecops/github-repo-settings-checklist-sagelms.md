# GitHub Repo Settings Checklist cho SageLMS CI/CD

Cập nhật lần cuối: 2026-05-21.

Tài liệu này ghi lại những setting cần cấu hình trên GitHub repo để các workflow hiện tại có thể chạy đầy đủ. File này có thể gửi cho owner repo chính `daithang59/sagelms` để tạo GitHub variables, secrets và environments cần thiết.

## 1. Nguyên tắc cấu hình

- Không commit secret vào repo.
- Secret/variable dùng cho publish image nên đặt trong GitHub Environment `devsecops-build`.
- Secret/variable dùng cho OpenTofu remote plan nên đặt trong GitHub Environment `devsecops-infra`.
- Variable/secret dùng cho PR validation có thể đặt ở Repository-level vì job PR không khai báo GitHub Environment.
- Trên fork, các workflow có cloud credential hoặc protected environment có thể không chạy nếu WIF/GitHub Environment chưa được cấp quyền cho fork.

## 2. Repository-level Settings

Vào:

```
GitHub repo -> Settings
```

### 2.1 Actions permissions

Vào:

```
Settings -> Actions -> General
```

Khuyến nghị:

```
Actions permissions:
Allow all actions and reusable workflows

Workflow permissions:
Read repository contents permission

Allow GitHub Actions to create and approve pull requests:
Off by default
```

Ghi chú:

- Workflow `infra-plan.yml` đã khai báo `pull-requests: write`, nhưng remote plan hiện tại chỉ upload artifact, chưa comment PR.
- Nếu sau này thêm job comment plan vào PR, cần đảm bảo workflow permissions cho phép ghi PR.

### 2.2 Branch protection cho `main`

Vào:

```
Settings -> Branches -> Branch protection rules
```

Khuyến nghị tạo rule cho:

```
main
```

Bật các mục:

```
Require a pull request before merging
Require status checks to pass before merging
Require branches to be up to date before merging
```

Required status check quan trọng:

```
CI Status
```

Có thể thêm sau khi ổn định:

```
OpenTofu fmt/validate
Checkov OpenTofu scan
Build, scan, and SBOM
Publish to container registry
```

Khuyến nghị chỉ require `CI Status` cho PR validation vì job này tổng hợp các job con và chấp nhận job bị skip hợp lệ.

## 3. Repository Variables

Vào:

```
Settings -> Secrets and variables -> Actions -> Variables
```

### 3.1 SonarCloud cho PR Validation

Dùng cho workflow:

```
.github/workflows/ci-pr.yml
```

SonarCloud đã được test thành công trên fork. Repo chính nên cấu hình SonarCloud là quality gate chính cho PR validation:

```
ENABLE_SONARCLOUD=true
SONAR_PROJECT_KEY=<sonarcloud-project-key>
SONAR_ORGANIZATION=<sonarcloud-organization-key>
```

Ghi chú:

- Nên tắt Automatic Analysis trong SonarCloud project nếu dùng GitHub Actions CI analysis.
- Job SonarCloud hiện compile các Maven service trước khi scan để cung cấp `sonar.java.binaries`.
- Nếu muốn tạm thời tắt SonarCloud, set `ENABLE_SONARCLOUD=false`.

## 4. Repository Secrets

Vào:

```
Settings -> Secrets and variables -> Actions -> Secrets
```

### 4.1 SonarCloud token

Dùng cho SonarCloud GitHub Actions analysis:

```
SONAR_TOKEN=<token>
```

Token này lấy từ SonarCloud và cần có quyền analyze project tương ứng.

Ghi chú:

- Trong fork, secret repository-level thường không có sẵn nếu chưa tạo lại trên fork.
- PR từ fork ngoài repo chính có thể không nhận được secret tùy theo security model của GitHub.

## 5. GitHub Environment: `devsecops-build`

Dùng cho workflow:

```
.github/workflows/build-publish.yml
```

Vào:

```
Settings -> Environments -> New environment
```

Tạo environment:

```
devsecops-build
```

### 5.1 Environment Variables cho Harbor

Vào environment `devsecops-build` -> Variables:

```
REGISTRY_HOST=<harbor-host-khong-co-https>
REGISTRY_NAMESPACE=sagelms-app
```

Ví dụ:

```
REGISTRY_HOST=harbor.sagelms.id.vn
REGISTRY_NAMESPACE=sagelms-app
```

Nếu Harbor có port riêng:

```
REGISTRY_HOST=harbor.example.com:8443
```

Không thêm `https://` vào `REGISTRY_HOST` vì Docker login/push dùng registry host, không dùng URL đầy đủ.

### 5.2 Environment Secrets cho Harbor robot account push

Vào environment `devsecops-build` -> Secrets:

```
REGISTRY_USERNAME=<harbor-robot-username>
REGISTRY_PASSWORD=<harbor-robot-token-or-password>
```

Ví dụ tên robot account Harbor thường có dạng:

```
robot$sagelms-ci
```

Image hiện tại được push theo format:

```
<REGISTRY_HOST>/<REGISTRY_NAMESPACE>/<service-name>:<short-sha>
```

Ví dụ:

```
harbor.sagelms.id.vn/sagelms-app/auth-service:a1b2c3d
harbor.sagelms.id.vn/sagelms-app/gateway:a1b2c3d
harbor.sagelms.id.vn/sagelms-app/web:a1b2c3d
```

### 5.3 Protection rules

Khuyến nghị cho repo chính:

```
Required reviewers: bật nếu muốn approve trước khi push image lên Harbor
Deployment branches: main only
```

Với fork để test nhanh, có thể chưa bật reviewer.

### 5.4 Lưu ý Harbor TLS

Nếu Harbor dùng certificate self-signed hoặc certificate không public-trusted, GitHub-hosted runner có thể fail ở bước:

```
docker login
docker push
docker buildx imagetools inspect
```

Hướng xử lý:

- Dùng TLS certificate public-trusted cho Harbor.
- Hoặc chạy publish job trên self-hosted runner đã trust CA của Harbor.

## 6. GitHub Environment: `devsecops-infra`

Dùng cho workflow:

```
.github/workflows/infra-plan.yml
```

Tạo environment:

```
devsecops-infra
```

### 6.1 Environment Variables cho GCP WIF/OpenTofu

Vào environment `devsecops-infra` -> Variables:

```
GCP_WORKLOAD_IDENTITY_PROVIDER=projects/384858175117/locations/global/workloadIdentityPools/sagelms-devsecops-github-pool/providers/github
GCP_SERVICE_ACCOUNT=sagelms-devsecops-gha-sa@sagelms.iam.gserviceaccount.com
TF_VAR_GITHUB_OWNER=daithang59
```

Ghi chú:

- `TF_VAR_GITHUB_OWNER` nên là owner repo chính nếu OpenTofu cần quản lý resource theo repo chính.
- Trên fork `duyimew/sagelms`, remote plan có thể fail nếu WIF condition chỉ cho phép `daithang59/sagelms`.

### 6.2 Environment Secrets cho OpenTofu

Optional:

```
TOFU_TFVARS=<noi-dung-HCL-cua-ci.auto.tfvars>
```

Chỉ dùng `TOFU_TFVARS` cho config không nên commit, ví dụ:

```hcl
master_authorized_networks = [
  {
    cidr_block   = "x.x.x.x/32"
    display_name = "team-ip"
  }
]
```

Không đưa secret thật vào `TOFU_TFVARS` nếu có cách quản lý bằng Secret Manager/IAM.

### 6.3 Protection rules

Khuyến nghị:

```
Required reviewers: bật
Deployment branches: main only
```

Lý do:

- `workflow_dispatch` của infra plan có quyền authenticate vào GCP bằng WIF.
- Remote plan nên là thao tác có approval, khác với PR validate thông thường.

## 7. Built-in secrets không cần tạo

GitHub tự tạo:

```
GITHUB_TOKEN
```

Workflow `ci-pr.yml` đang dùng token này cho job validate PR title:

```
amannn/action-semantic-pull-request
```

Không cần tạo secret `GITHUB_TOKEN` thủ công.

## 8. Harbor robot account tách push và pull

Khuyến nghị team tạo 2 robot account riêng:

```
robot account push: dùng cho GitHub Actions push image
robot account pull: dùng cho Kubernetes/GKE pull image
```

### 8.1 Push robot

Gắn vào GitHub Environment `devsecops-build`:

```
REGISTRY_USERNAME=<push-robot-name>
REGISTRY_PASSWORD=<push-robot-token>
```

Quyền Harbor tối thiểu:

```
push image
pull image
read project/repository metadata
```

### 8.2 Pull robot

Không đặt pull robot vào GitHub Actions nếu không cần.

Dùng để tạo Kubernetes imagePullSecret trong namespace workload:

```
sagelms-devsecops
```

Image pull secret nên do Member 2/infra/GitOps quản lý, vì nó thuộc runtime deployment hơn là CI publish.

## 9. Checklist cấu hình nhanh cho fork hiện tại

Nếu chỉ cần test PR validation:

```
Repository Variables:
ENABLE_SONARCLOUD=false

Repository Secrets:
không bắt buộc
```

Nếu cần test SonarCloud:

```
Repository Variables:
ENABLE_SONARCLOUD=true
SONAR_PROJECT_KEY=<project-key>
SONAR_ORGANIZATION=<organization-key>

Repository Secrets:
SONAR_TOKEN=<sonarcloud-token>
```

Nếu cần test push image lên Harbor:

```
Environment: devsecops-build

Variables:
REGISTRY_HOST=<harbor-host>
REGISTRY_NAMESPACE=sagelms-app

Secrets:
REGISTRY_USERNAME=<harbor-push-robot>
REGISTRY_PASSWORD=<harbor-push-robot-token>
```

Nếu cần test OpenTofu remote plan:

```
Environment: devsecops-infra

Variables:
GCP_WORKLOAD_IDENTITY_PROVIDER=projects/384858175117/locations/global/workloadIdentityPools/sagelms-devsecops-github-pool/providers/github
GCP_SERVICE_ACCOUNT=sagelms-devsecops-gha-sa@sagelms.iam.gserviceaccount.com
TF_VAR_GITHUB_OWNER=daithang59

Secrets:
TOFU_TFVARS=<optional>
```

Cần xác nhận GCP WIF provider đã cho phép repo đang chạy workflow. Nếu WIF chỉ allow `daithang59/sagelms`, fork `duyimew/sagelms` sẽ không remote plan được.

## 10. Các workflow liên quan

```
.github/workflows/ci-pr.yml
  - PR validation
  - secret scan
  - conventional PR title/branch/commit
  - Java/frontend tests
  - Docker smoke build
  - Trivy filesystem scan
  - Checkov
  - SonarCloud optional quality gate

.github/workflows/infra-plan.yml
  - OpenTofu fmt/validate
  - Checkov OpenTofu scan
  - manual remote plan qua workflow_dispatch

.github/workflows/build-publish.yml
  - build application image
  - Trivy image scan
  - CycloneDX SBOM artifact
  - push image lên registry nếu devsecops-build được cấu hình
```

## 11. Những việc cần cập nhật sau khi đồng bộ với `origin/main`

Repo `origin/main` đã có Dockerfile cho nhiều service. `build-publish.yml` nên được cập nhật từ vertical slice `auth-service` sang matrix nhiều image:

```
gateway
auth-service
course-service
content-service
assessment-service
progress-service
worker
web
```

Ghi chú về `worker`:

- `origin/main` hiện vẫn có `worker` trong `infra/k8s/base/apps/kustomization.yaml`.
- `origin/main` hiện vẫn có image override cho `worker` trong `infra/k8s/devsecops/apps/kustomization.yaml`.
- Vì vậy có thể đưa `worker` vào publish matrix nếu Dockerfile build pass và team vẫn deploy worker trong môi trường DevSecOps.
- Nếu sau này team bỏ worker khỏi Kustomize deployment thật sự, lúc đó mới nên loại `worker` khỏi publish matrix để tránh build/push image không được deploy.

Workflow publish nên tiếp tục push tag immutable theo commit:

```
<service-name>:<short-sha>
```

Không nên push đè lên tag đang được FluxCD dùng, ví dụ:

```
dev
latest
```

Sau khi thêm Cosign signing, workflow nên sign image theo digest:

```
<REGISTRY_HOST>/<REGISTRY_NAMESPACE>/<service-name>@sha256:<digest>
```

## 12. Secrets/variables có thể cần thêm sau khi bật Cosign signing

Nếu team dùng Cosign keyless signing với GitHub OIDC, workflow cần:

```yaml
permissions:
  contents: read
  id-token: write
```

Không cần tạo Cosign private key/password nếu dùng keyless signing.

Nếu team chọn key-based signing, cần thêm secrets trong environment `devsecops-build`:

```
COSIGN_PRIVATE_KEY=<cosign-private-key>
COSIGN_PASSWORD=<cosign-key-password>
```

Khuyến nghị hiện tại: ưu tiên keyless signing nếu Harbor/Kyverno verification policy của team hỗ trợ identity từ GitHub Actions.
