# SageLMS DevSecOps Diagram Blueprints

Tài liệu này là bản phác họa để vẽ lại bằng draw.io. Trọng tâm là pipeline DevSecOps; kiến trúc web/microservices chỉ đóng vai trò workload context.

## Cách dùng khi vẽ draw.io

- Dùng 5 sơ đồ chính cho slide bảo vệ.
- Giữ mỗi sơ đồ trong một trang hoặc một slide riêng.
- Ưu tiên box rõ ràng, arrow một chiều, hạn chế chữ dài trong node.
- Có thể dùng các block Mermaid bên dưới làm bản nháp, rồi import/redraw lại bằng draw.io.
- Dùng màu theo nhóm:
  - Source/Git: xanh dương.
  - Security gates: đỏ/cam.
  - Artifact/registry: tím.
  - GitOps/deployment: xanh lá.
  - Runtime/GKE/GCP: xám/xanh nhạt.
  - Edge/networking: xanh cyan.

## Bộ 5 sơ đồ chính

Bản này gom 7 sơ đồ ban đầu thành 5 sơ đồ tối ưu cho slide:

```text
1 + 7  -> Overall DevSecOps Architecture
2      -> SageLMS Microservices Runtime
3 + 4  -> End-to-End CI/CD Pipeline with PR Gates
5      -> Artifact Trust & Supply Chain Security
6      -> GitOps Deployment, Approval & Rollback
```

## 1. Overall DevSecOps Architecture

### Mục đích

Gom bối cảnh hệ thống và platform runtime vào một sơ đồ. Sơ đồ này trả lời: từ developer đến shared GKE DevSecOps environment có những thành phần nào và chúng liên kết ra sao.

### Box chính

- Developer / Team
- External Users / Browser
- Cloudflare Edge / DNS / Tunnel
- GitHub Repository
- GitHub Actions CI/CD
- Security Reports / Evidence
- Harbor Registry
- GitOps Manifests
- FluxCD
- GKE Shared DevSecOps Environment
- Namespace `sagelms-devsecops`
- Namespace `cloudflare`
- Namespace `platform-system`
- Namespace `sagelms-data`
- Namespace `harbor`
- Namespace `monitoring`
- Google Secret Manager / External Secrets Operator
- `cloudflared` tunnel connectors
- CloudNativePG / Redis
- Kyverno
- GCS Backup / WAL Archive

### Mermaid

```mermaid
flowchart LR
    Users["External users / Browser"] --> CFEdge["Cloudflare Edge / DNS / Tunnel"]
    Dev["Developer / Team"] --> Repo["GitHub Repository"]
    Repo --> CI["GitHub Actions CI/CD"]
    CI --> Reports["Security Reports / Evidence"]
    CI --> Harbor["Harbor Registry"]
    Repo --> GitOps["GitOps Manifests"]
    GitOps --> Flux["FluxCD"]

    GSM["Google Secret Manager"] --> ESO["External Secrets Operator"]
    Kyverno["Kyverno Admission Policies"] --> Workloads
    CNPG["CloudNativePG PostgreSQL + pgvector"] --> GCS["GCS backup / WAL archive"]
    CFEdge --> Cloudflared

    subgraph GKE["GKE Shared DevSecOps Environment"]
        subgraph AppNs["sagelms-devsecops"]
            Workloads["web, gateway, services, worker"]
        end

        subgraph CloudflareNs["cloudflare"]
            Cloudflared["cloudflared tunnel connectors"]
        end

        subgraph PlatformNs["platform-system"]
            ESO
            FluxRuntime["FluxCD controllers"]
            Policy["policy components"]
        end

        subgraph DataNs["sagelms-data"]
            CNPG
            Redis["Redis"]
        end

        subgraph HarborNs["harbor"]
            HarborRuntime["registry / pull secret integration"]
        end

        subgraph MonitoringNs["monitoring"]
            Observability["Prometheus, Grafana, Loki, Tempo"]
        end
    end

    Harbor --> HarborRuntime
    Flux --> FluxRuntime
    HarborRuntime --> Workloads
    FluxRuntime --> Workloads
    ESO --> K8sSecrets["Kubernetes Secrets"]
    K8sSecrets --> Workloads
    K8sSecrets --> Cloudflared
    Cloudflared --> Workloads
```

### Phác họa draw.io

```text
External Users / Browser
   |
   v
Cloudflare Edge / DNS / Tunnel
   |
   v
cloudflare namespace: cloudflared connectors
   |
   v
sagelms-devsecops workloads: web/gateway/services/worker

Developer / Team
   |
   v
GitHub Repository -----> GitHub Actions CI/CD -----> Security Reports / Evidence
   |                              |
   |                              v
   |                        Harbor Registry
   |                              |
   v                              v
GitOps Manifests -------------> FluxCD -------------> GKE Shared DevSecOps Environment
                                                     |-- sagelms-devsecops: web/gateway/services/worker
                                                     |-- cloudflare: cloudflared tunnel connectors
                                                     |-- platform-system: ESO/FluxCD/policy
                                                     |-- sagelms-data: CloudNativePG/Redis
                                                     |-- harbor: registry integration
                                                     |-- monitoring: metrics/logs/traces

Google Secret Manager -> ESO -> Kubernetes Secrets -> workloads
Google Secret Manager -> ESO -> tunnel-token -> cloudflared
Kyverno -> admission policy for workloads
CloudNativePG -> GCS backup / WAL archive
```

### Thông điệp bảo vệ

Một shared cloud environment vẫn chứng minh được CI/CD, GitOps, secret management, database backup, policy enforcement, observability và public ingress qua Cloudflare Tunnel mà không cần tách nhiều môi trường cloud.

## 2. SageLMS Microservices Runtime

### Mục đích

Minh họa workload mà pipeline đang bảo vệ và triển khai. Không cần đi quá sâu vào business logic.

### Box chính

- Browser
- Cloudflare Edge / DNS / Tunnel
- `cloudflared` connectors
- Web Service / React SPA
- API Gateway / BFF
- Auth Service
- Course Service
- Content Service
- Progress Service
- Assessment Service
- AI Tutor Service
- Worker
- PostgreSQL 16 + pgvector
- Redis Queue / Cache

### Mermaid

```mermaid
flowchart TD
    Browser["Browser"] --> CFEdge["Cloudflare Edge / DNS / Tunnel"]
    CFEdge --> Cloudflared["cloudflared connectors\nnamespace cloudflare"]
    Cloudflared -->|"/"| Web["web service / React SPA"]
    Cloudflared -->|"/api"| Gateway["API Gateway / BFF"]
    Gateway --> Auth["auth-service"]
    Gateway --> Course["course-service"]
    Gateway --> Content["content-service"]
    Gateway --> Progress["progress-service"]
    Gateway --> Assessment["assessment-service"]
    Gateway --> AITutor["ai-tutor-service"]

    Auth --> DB["PostgreSQL 16 + pgvector"]
    Course --> DB
    Content --> DB
    Progress --> DB
    Assessment --> DB
    AITutor --> DB

    Content --> Redis["Redis Queue / Cache"]
    AITutor --> Redis
    Redis --> Worker["worker"]
    Worker --> DB
```

### Phác họa draw.io

```text
Browser
        |
        v
Cloudflare Edge / DNS / Tunnel
        |
        v
cloudflared connectors (namespace cloudflare)
        |-- /    -> web service / React SPA
        |
        |-- /api -> API Gateway / BFF
                     | Auth | Course | Content | Progress | Assessment | AI Tutor |
                            |              |              |              |
                            +--------------+--------------+--------------+
                                           v
PostgreSQL 16 + pgvector (schema per service)
                                           ^
                                           |
Worker <----------------------------- Redis Queue / Cache
```

GCE Ingress và ManagedCertificate có thể được vẽ như đường public ingress song song hoặc fallback nếu vẫn còn bật trong manifest môi trường DevSecOps.

### Thông điệp bảo vệ

SageLMS là microservices workload được expose qua Cloudflare Tunnel. Pipeline giúp từng service được kiểm thử, scan, build image và deploy có kiểm soát.

## 3. End-to-End CI/CD DevSecOps Pipeline with PR Gates

### Mục đích

Gom pipeline tổng thể và PR validation gates vào một sơ đồ. Đây là sơ đồ xương sống để thuyết trình luồng từ code change đến trusted deployment candidate.

### Box chính

- Code Change
- Pull Request
- Convention Gates
- Path Filter
- Source Gates
- Security Gates
- Optional Quality Gate
- CI Status
- Merge to `main`
- Build Image
- Trivy Image Scan
- Push Harbor
- Resolve Digest
- Generate SBOM
- Cosign Sign
- Update GitOps Manifest
- Manual Approval
- FluxCD Reconcile
- GKE Rollout
- Smoke Test / Observe

### Mermaid

```mermaid
flowchart LR
    Code["Code Change"] --> PR["Pull Request"]

    subgraph PRGates["PR Validation Gates"]
        Convention["Convention gates\nbranch / commit / PR title"]
        PathFilter["Path filter\nservice / frontend / infra / docker"]
        Source["Source gates\nlint / typecheck / tests / build"]
        Security["Security gates\nGitleaks / Trivy deps / Checkov"]
        Quality["Optional quality gate\nSonarQube / SonarCloud"]
        Status["CI Status"]

        Convention --> Status
        PathFilter --> Status
        Source --> Status
        Security --> Status
        Quality --> Status
    end

    PR --> Convention
    PR --> PathFilter
    PR --> Source
    PR --> Security
    PR --> Quality
    Status --> Review["Reviewer Approval"]
    Review --> Main["Merge main"]
    Main --> Build["Build Image"]
    Build --> ImageScan["Trivy Image Scan"]
    ImageScan --> Harbor["Push Harbor"]
    Harbor --> Digest["Resolve Digest"]
    Digest --> SBOM["Generate SBOM"]
    SBOM --> Sign["Cosign Sign"]
    Sign --> GitOpsUpdate["Update GitOps Manifest"]
    GitOpsUpdate --> Approval["Manual Approval"]
    Approval --> Flux["FluxCD Reconcile"]
    Flux --> Rollout["GKE Rollout"]
    Rollout --> Smoke["Smoke Test / Observe"]
```

### Phác họa draw.io

```text
Code Change
   |
   v
Pull Request
   |
   +-- Convention gates: branch / commit / PR title
   +-- Path filter: service / frontend / infra / docker
   +-- Source gates: lint / typecheck / tests / build smoke
   +-- Security gates: Gitleaks / Trivy dependency / Checkov
   +-- Optional quality gate: SonarQube
   |
   v
CI Status -> Reviewer Approval -> Merge main
   |
   v
Build Image -> Trivy Image Scan -> Push Harbor -> Resolve Digest
   |
   v
Generate SBOM -> Cosign Sign -> Update GitOps Manifest
   |
   v
Manual Approval -> FluxCD Reconcile -> GKE Rollout -> Smoke Test / Observe
```

### Thông điệp bảo vệ

PR validation chặn lỗi sớm mà không cần quyền deploy. Sau merge, pipeline tạo artifact đáng tin cậy và chuyển quyền triển khai sang GitOps.

## 4. Artifact Trust & Supply Chain Security

### Mục đích

Làm nổi bật phần supply chain security: image phải được scan, có digest, có SBOM và được ký trước khi deploy.

### Box chính

- Docker Build
- Trivy Image Scan
- Stop on Critical / High
- Harbor Tag `:git-sha`
- Resolve `sha256` Digest
- Trivy SBOM
- Cosign Signature
- Trusted Image Evidence
- Deploy by Digest Only

### Mermaid

```mermaid
flowchart TD
    Build["Docker Build"] --> Scan["Trivy Image Scan"]
    Scan -->|fail Critical/High| Stop["Stop"]
    Scan --> Harbor["Push Harbor tag :git-sha"]
    Harbor --> Digest["Resolve sha256 digest"]
    Digest --> SBOM["Trivy SBOM"]
    Digest --> Sign["Cosign Signature"]
    SBOM --> Evidence["Trusted image evidence"]
    Sign --> Evidence
    Evidence --> Deploy["Deploy by digest only"]
```

### Phác họa draw.io

```text
Docker Build
   |
   v
Trivy Image Scan ---- fail Critical/High ----> Stop
   |
   v
Push Harbor tag :git-sha
   |
   v
Resolve sha256 digest
   |                 |
   v                 v
Trivy SBOM      Cosign Signature
   |                 |
   +------ Trusted image evidence ------+
                       |
                       v
Deploy by digest only
```

### Thông điệp bảo vệ

Không deploy image theo `latest`. Runtime dùng digest đã scan, có SBOM và signature.

## 5. GitOps Deployment, Approval & Rollback

### Mục đích

Gom GitOps deployment, manual approval, rollout verification và rollback vào một sơ đồ. Sơ đồ này giải thích tại sao runtime state đi qua Git và FluxCD thay vì deploy thủ công từ CI.

### Box chính

- Trusted Image Digest
- GitOps Overlay Update / PR
- Manual Approval / Protected Environment
- Merge GitOps Change
- FluxCD Watches Git
- Kustomize Overlay
- Kubernetes Rollout
- Smoke Test / Health Check
- Deployment Complete
- Revert Git Commit
- FluxCD Rollback

### Mermaid

```mermaid
flowchart TD
    Digest["Trusted image digest"] --> Update["GitOps overlay update / PR"]
    Update --> Approval["Manual approval / protected environment"]
    Approval --> Merge["Merge GitOps change"]
    Merge --> Flux["FluxCD watches Git"]
    Flux --> Kustomize["Kustomize overlay"]
    Kustomize --> Rollout["Kubernetes rollout"]
    Rollout --> Smoke["Smoke test / health check"]
    Smoke -->|success| Done["Deployment complete"]
    Smoke -->|failure| Revert["Revert Git commit"]
    Revert --> Rollback["FluxCD rollback to previous digest"]
    Rollback --> Verify["Verify rollout and health"]
```

### Phác họa draw.io

```text
Trusted image digest
       |
       v
GitOps overlay update / PR
       |
       v
Manual approval / protected environment
       |
       v
Merge GitOps change
       |
       v
FluxCD watches Git
       |
       v
Kustomize overlay
       |
       v
Kubernetes rollout
       |
       v
Smoke test / health check
       |
       +-- success --> Deployment complete
       |
       +-- failure --> Revert Git commit --> FluxCD rollback --> Verify health
```

### Thông điệp bảo vệ

Deployment có audit trail, approval và rollback bằng Git revert.

## Sơ đồ phụ cho tài liệu repo

Các sơ đồ này không bắt buộc đưa hết vào slide, nhưng nên có trong tài liệu repo nếu muốn giải thích sâu hơn.

## A. OpenTofu / IaC Foundation Flow

```mermaid
flowchart TD
    InfraChange["Infra Change"] --> PR["Pull Request"]
    PR --> Validate["tofu fmt / validate"]
    PR --> Checkov["Checkov OpenTofu scan"]
    Validate --> Merge["Merge main"]
    Checkov --> Merge
    Merge --> Protected["Protected infra workflow"]
    Protected --> WIF["Workload Identity Federation"]
    WIF --> Plan["OpenTofu remote plan"]
    Plan --> Approval["Manual approval"]
    Approval --> Apply["OpenTofu apply"]
    Apply --> Foundation["GCP foundation / GKE / IAM / Network / Storage"]
```

```text
Infra Change -> Pull Request
   |-- tofu fmt / validate
   |-- Checkov OpenTofu scan
   v
Merge main -> Protected infra workflow -> WIF -> OpenTofu remote plan
   -> Manual approval -> OpenTofu apply -> GCP foundation / GKE / IAM / Network / Storage
```

## B. Runner and Permission Model

```mermaid
flowchart TD
    PR["Pull Request"] --> GHRunner["GitHub-hosted runner"]
    GHRunner --> PRChecks["PR validation without cloud deploy permission"]

    Main["Protected branch / environment"] --> ProtectedRunner["Self-hosted or protected runner"]
    ProtectedRunner --> Harbor["Harbor access"]
    ProtectedRunner --> Sonar["SonarQube access"]
    ProtectedRunner --> WIF["GKE / GCP access through WIF"]

    Env["GitHub Environments"] --> BuildEnv["devsecops-build"]
    Env --> GitOpsEnv["devsecops-gitops"]
    Env --> InfraEnv["devsecops-infra"]
    BuildEnv --> Reviewers["Required reviewers / scoped secrets"]
    GitOpsEnv --> Reviewers
    InfraEnv --> Reviewers
```

```text
GitHub-hosted runner
   |-- PR validation without cloud deploy permission

Self-hosted / protected runner
   |-- Harbor access
   |-- SonarQube access
   |-- GKE / GCP access through WIF

GitHub Environment
   |-- devsecops-build
   |-- devsecops-gitops
   |-- devsecops-infra
   |-- required reviewers / scoped secrets
```

## C. Secret Management Flow

```mermaid
flowchart LR
    GHSecrets["GitHub Environment Secrets / Variables"] --> ProtectedJobs["Protected GitHub Actions jobs"]
    GSM["Google Secret Manager"] --> ESO["External Secrets Operator"]
    ESO --> K8sSecret["Kubernetes Secret"]
    K8sSecret --> Workload["SageLMS workload env / mounted secret"]
    ESO --> TunnelSecret["tunnel-token secret"]
    TunnelSecret --> Cloudflared["cloudflared connectors"]
```

```text
GitHub Environment Secrets / Variables -> Protected GitHub Actions jobs

Google Secret Manager -> External Secrets Operator -> Kubernetes Secret
   -> SageLMS workload env / mounted secret

Google Secret Manager -> External Secrets Operator -> tunnel-token
   -> cloudflared connectors
```

## D. Kyverno Runtime Policy Model

```mermaid
flowchart TD
    Admission["Kubernetes Admission Request"] --> Kyverno["Kyverno Policy Check"]
    Kyverno --> NonLatest["Require non-latest image"]
    Kyverno --> Resources["Require resource requests/limits"]
    Kyverno --> Privileged["Restrict privileged containers"]
    Kyverno --> Labels["Validate labels/annotations"]
    NonLatest --> Decision["Policy Decision"]
    Resources --> Decision
    Privileged --> Decision
    Labels --> Decision
    Decision -->|pass| Allow["Allow workload"]
    Decision -->|violation| Deny["Deny / audit finding"]
```

```text
Kubernetes Admission Request -> Kyverno Policy Check
   |-- require non-latest image
   |-- require resource requests/limits
   |-- restrict privileged containers
   |-- validate labels/annotations
   |
   +-- pass --> Allow workload
   +-- violation --> Deny / audit finding
```

## E. Observability and Incident Response

```mermaid
flowchart TD
    Workload["SageLMS workload"] --> Metrics["Metrics"]
    Workload --> Logs["Logs"]
    Workload --> Traces["Traces"]
    Metrics --> Prom["Prometheus"]
    Logs --> Loki["Loki"]
    Traces --> Tempo["Tempo"]
    Prom --> Grafana["Grafana dashboard"]
    Loki --> Grafana
    Tempo --> Grafana
    Grafana --> Alert["Alert / Incident"]
    Alert --> Runbook["Runbook"]
    Runbook --> Action["Fix / rollback / restore"]
```

```text
SageLMS workload
   |-- metrics --> Prometheus --> Grafana dashboard
   |-- logs ----> Loki -------> Grafana logs
   |-- traces --> Tempo ------> request trace
   |
   v
Alert / Incident -> Runbook -> Fix / rollback / restore
```

## F. Rollback and Restore Drill

```mermaid
flowchart TD
    DeployFail["Deployment failure"] --> SmokeFail["Smoke test fails / rollout stuck"]
    SmokeFail --> Revert["Revert GitOps commit"]
    Revert --> FluxRollback["FluxCD reconciles previous digest"]
    FluxRollback --> VerifyRuntime["Verify rollout and health"]

    DBFail["Database failure"] --> Backup["CloudNativePG backup / WAL in GCS"]
    Backup --> Restore["Restore drill"]
    Restore --> VerifyDB["Verify data and service connectivity"]
```

```text
Deployment failure -> smoke test fails / rollout stuck
   -> revert GitOps commit -> FluxCD reconciles previous digest
   -> verify rollout and health

Database failure -> CloudNativePG backup / WAL in GCS
   -> restore drill -> verify data and service connectivity
```

## G. AI Tutor RAG Workflow

```mermaid
flowchart TD
    Upload["Instructor uploads course content"] --> ContentSvc["Content Service"]
    ContentSvc --> Job["Async job in Redis"]
    Job --> Ingestion["Worker / AI Tutor ingestion"]
    Ingestion --> Chunk["Chunking"]
    Chunk --> Embed["Embedding"]
    Embed --> Vector["pgvector"]
    Question["Student asks question"] --> Retrieve["Retrieve relevant chunks"]
    Vector --> Retrieve
    Retrieve --> LLM["LLM answer with citation"]
```

```text
Instructor uploads course content -> Content Service -> Async job in Redis
   -> Worker / AI Tutor ingestion -> Chunking -> Embedding -> pgvector

Student asks question -> Retrieve relevant chunks -> LLM answer with citation
```

## Thứ tự khuyến nghị trong slide

1. Overall DevSecOps Architecture
2. SageLMS Microservices Runtime
3. End-to-End CI/CD DevSecOps Pipeline with PR Gates
4. Artifact Trust & Supply Chain Security
5. GitOps Deployment, Approval & Rollback

Nếu thời lượng rất ngắn, có thể bỏ sơ đồ 2 khỏi phần thuyết trình chính và chỉ nhắc microservices bằng một hình nhỏ trong sơ đồ 1.
