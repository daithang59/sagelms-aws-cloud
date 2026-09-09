# Ke hoach template bao cao LaTeX cho do an SageLMS DevSecOps Pipeline

Tai lieu nay la khung lap bao cao mon hoc cho do an SageLMS, trong do trong tam la **pipeline DevSecOps cho web microservices**. Khung nay duoc tong hop tu repo hien tai, dac biet tu:

- `docs/sagelms-devsecops-pipeline-plan-shared-cloud-devsecops-final.md`
- `docs/phan-cong-nhom-2-2-devsecops-sagelms.md`
- `docs/project-brief.md`
- `docs/architecture/overview.md`
- `docs/cloud-foundation.md`
- `docs/ci-cd-quality-gates.md`
- `docs/deployment-approval-flow.md`
- `infra/opentofu/outputs.md`
- `.github/workflows/ci-pr.yml`
- `.github/workflows/cd-main.yml`
- `.github/workflows/infra-plan.yml`
- `.github/workflows/post-deploy-check.yml`
- `reports/deploy-summary-*.md`, `reports/image-digests-*.md`, `reports/sbom/**`, `reports/trivy/**`

## 1. Huong tiep can cua bao cao

Bao cao khong nen viet nhu mot tai lieu lap trinh web thong thuong. Cau chuyen chinh nen la:

> Nhom xay dung SageLMS theo kien truc microservices, sau do thiet ke va hien thuc mot pipeline DevSecOps production-oriented tren GCP/GKE de kiem soat chat luong, bao mat, supply chain, GitOps deployment va van hanh runtime trong pham vi mot moi truong Shared Cloud DevSecOps.

Ba truc noi dung can giu xuyen suot:

1. **Ung dung nen**: SageLMS la LMS microservices co frontend React, gateway, cac Spring Boot services, AI Tutor FastAPI, PostgreSQL/pgvector va Redis.
2. **Pipeline DevSecOps**: PR validation, quality gate, secret scan, dependency scan, IaC scan, Docker build, image scan, SBOM, signing, Harbor, GitOps PR, FluxCD, post-deploy smoke test.
3. **Cloud/runtime evidence**: OpenTofu dung GCP/GKE, CloudNativePG, Secret Manager, ESO, Harbor, FluxCD manifests, Kustomize overlay, backup/WAL, rollout/smoke evidence.

## 2. Cau truc thu muc LaTeX de xuat

Nen tach noi dung thanh nhieu file de de viet va de review:

```text
report/
├── main.tex
├── preamble.tex
├── metadata.tex
├── references.bib
├── acronyms.tex
├── chapters/
│   ├── 01-introduction.tex
│   ├── 02-background.tex
│   ├── 03-requirements-analysis.tex
│   ├── 04-system-architecture.tex
│   ├── 05-devsecops-pipeline-design.tex
│   ├── 06-implementation.tex
│   ├── 07-evaluation-evidence.tex
│   ├── 08-project-management.tex
│   ├── 09-discussion.tex
│   └── 10-conclusion.tex
├── appendices/
│   ├── appendix-a-demo-script.tex
│   ├── appendix-b-workflow-snippets.tex
│   ├── appendix-c-security-reports.tex
│   ├── appendix-d-cloud-outputs.tex
│   └── appendix-e-api-contracts.tex
├── figures/
│   ├── architecture/
│   ├── pipeline/
│   ├── cloud/
│   └── evidence/
├── tables/
└── listings/
```

## 3. Preamble LaTeX de xuat

Nen bien dich bang **XeLaTeX** de xu ly tieng Viet va font tot hon.

Goi y `main.tex`:

```tex
\documentclass[12pt,a4paper,oneside]{report}
\input{metadata}
\input{preamble}

\begin{document}
\pagenumbering{roman}
\input{frontmatter/title-page}
\input{frontmatter/abstract}
\tableofcontents
\listoffigures
\listoftables
\clearpage

\pagenumbering{arabic}
\input{chapters/01-introduction}
\input{chapters/02-background}
\input{chapters/03-requirements-analysis}
\input{chapters/04-system-architecture}
\input{chapters/05-devsecops-pipeline-design}
\input{chapters/06-implementation}
\input{chapters/07-evaluation-evidence}
\input{chapters/08-project-management}
\input{chapters/09-discussion}
\input{chapters/10-conclusion}

\appendix
\input{appendices/appendix-a-demo-script}
\input{appendices/appendix-b-workflow-snippets}
\input{appendices/appendix-c-security-reports}
\input{appendices/appendix-d-cloud-outputs}
\input{appendices/appendix-e-api-contracts}

\printbibliography
\end{document}
```

Goi y `preamble.tex`:

```tex
\usepackage[a4paper,left=3cm,right=2cm,top=2.5cm,bottom=2.5cm]{geometry}
\usepackage{fontspec}
\usepackage[vietnamese]{babel}
\setmainfont{Times New Roman}
\setsansfont{Arial}
\usepackage{graphicx}
\usepackage{booktabs}
\usepackage{longtable}
\usepackage{tabularx}
\usepackage{array}
\usepackage{multirow}
\usepackage{caption}
\usepackage{subcaption}
\usepackage{xcolor}
\usepackage{hyperref}
\usepackage{cleveref}
\usepackage{enumitem}
\usepackage{listings}
\usepackage{tcolorbox}
\usepackage{float}
\usepackage{pdflscape}
\usepackage{biblatex}
\addbibresource{references.bib}
```

Neu truong co mau rieng, giu lai class/preamble cua truong va chi dua cau truc chuong muc ben duoi vao.

## 4. Template noi dung chi tiet

### Chuong 1. Gioi thieu

Muc tieu: dat van de va giai thich vi sao do an khong chi la LMS, ma la LMS microservices co pipeline DevSecOps.

Nen co cac muc:

1. Boi canh
   - LMS can phat trien nhanh, nhieu module, nhieu service.
   - Microservices lam tang nhu cau CI/CD, security scanning, quan ly artifact va runtime policy.
2. Van de can giai quyet
   - Neu build/deploy thu cong: kho kiem soat chat luong, secret leak, image vulnerability, drift ha tang, rollback kho.
   - Can mot pipeline co gate ro rang tu code den runtime.
3. Muc tieu do an
   - Xay dung SageLMS MVP.
   - Thiet ke pipeline DevSecOps cho web microservices.
   - Trien khai Shared Cloud DevSecOps Environment tren GCP/GKE.
   - Chung minh bang evidence: workflow, scan report, SBOM, digest, deployment, cloud outputs.
4. Pham vi
   - Trong scope: frontend, gateway, core services, Kubernetes manifests, OpenTofu, CI/CD, Harbor, GitOps, security gates.
   - Ngoai scope hoac han che: production multi-environment day du, autoscaling nang cao, restore drill neu chua co evidence, AI Tutor runtime neu chua dua vao GKE demo chinh.
5. Dong gop chinh
   - Mono-repo microservices.
   - Pipeline PR validation.
   - Build/scan/push/sign/SBOM artifact flow.
   - GitOps deployment model.
   - Cloud foundation bang IaC.

### Chuong 2. Co so ly thuyet va cong nghe

Muc tieu: giai thich cac khai niem dung trong do an, khong viet qua dai nhu giao trinh.

Nen co cac muc:

1. Microservices va API Gateway
   - Gateway lam entry point, JWT/RBAC, correlation ID, routing.
   - Moi service so huu schema rieng trong PostgreSQL.
2. CI/CD va DevSecOps
   - CI: lint, test, typecheck, package, quality gate.
   - CD: artifact promotion, GitOps, rollout, smoke test.
   - DevSecOps: dua security check vao tung phase.
3. Container supply chain security
   - Docker image, immutable tag, digest.
   - Trivy image scan, SBOM, Cosign signing.
   - Harbor registry governance.
4. GitOps
   - Git la desired state.
   - FluxCD reconcile tu manifest Git vao GKE.
   - CI khong deploy truc tiep vao cluster.
5. IaC
   - OpenTofu quan ly GCP/GKE.
   - Remote state, plan/apply, Checkov scan.
6. Kubernetes runtime security
   - Namespace isolation, ServiceAccount, probes, resources, securityContext.
   - Kyverno admission policy.
   - External Secrets Operator va Google Secret Manager.
7. Observability va incident response
   - Logs, metrics, traces, dashboards, alerting, runbooks.

### Chuong 3. Phan tich yeu cau va pham vi he thong

Muc tieu: lien ket de bai goc, MVP web, va muc tieu DevSecOps.

Nen co cac muc:

1. Yeu cau chuc nang SageLMS
   - Auth/RBAC.
   - Course management.
   - Content delivery.
   - Progress tracking.
   - Assessment/challenge.
   - AI Tutor/RAG.
2. Yeu cau phi chuc nang
   - Bao mat: JWT, RBAC, secret khong hardcode.
   - Kha nang trien khai lap lai.
   - Quan sat duoc loi va rollout.
   - Demo on dinh.
3. Yeu cau DevSecOps
   - PR phai pass lint/test/typecheck/security scans.
   - Image phai scan truoc deploy.
   - Image dung digest, khong dung `latest`.
   - Co SBOM va signing metadata.
   - Infra thay doi qua OpenTofu plan/apply.
   - Secret di qua Secret Manager/ESO.
4. Rang buoc do an
   - Chi duy tri mot Shared Cloud DevSecOps Environment de tiet kiem chi phi.
   - Local chi dung debug source code.
   - Mot so policy/observability co the o muc audit/MVP neu thieu thoi gian.
5. Traceability matrix
   - Lap bang map "Yeu cau" -> "Thanh phan hien thuc" -> "Evidence".

Bang nen co:

| Yeu cau | Thanh phan | File/evidence |
| --- | --- | --- |
| PR validation | `ci-pr.yml` | GitHub Actions run, docs quality gates |
| Image scan | Trivy in `cd-main.yml` | `reports/trivy/*.txt` |
| SBOM | Trivy CycloneDX | `reports/sbom/**` |
| Digest | Harbor image digest | `reports/image-digests-*.md` |
| GitOps | FluxCD manifests | `infra/k8s/devsecops/fluxcd/**` |
| IaC | OpenTofu | `infra/opentofu/**`, `outputs.md` |

### Chuong 4. Kien truc he thong SageLMS

Muc tieu: trinh bay ung dung nen de nguoi doc hieu pipeline dang bao ve cai gi.

Nen co cac muc:

1. Tong quan kien truc
   - Frontend React/Vite.
   - API Gateway.
   - Backend microservices: gateway, auth, course, content, progress, assessment, challenge, ai-tutor.
   - PostgreSQL 16 + pgvector, Redis.
2. Component diagram
   - Lay tu `README.md` va `docs/architecture/overview.md`, ve lai sach hon bang draw.io/TikZ/PlantUML.
3. Request flow
   - Client -> Gateway -> service -> PostgreSQL/Redis.
   - JWT validation, RBAC, correlation ID.
4. Data architecture
   - Schema-per-service.
   - Migration bang Flyway/Alembic.
   - CloudNativePG runtime tren GKE.
5. API contracts
   - OpenAPI trong `contracts/openapi`.
6. Local development vs cloud runtime
   - Docker Compose local cho debug.
   - GKE Shared DevSecOps cho pipeline demo.

Hinh nen co:

- `fig:microservices-architecture`
- `fig:request-flow`
- `fig:data-and-service-boundary`

Bang nen co:

- Bang service/port/tech stack.
- Bang database schema owner theo service.

### Chuong 5. Thiet ke pipeline DevSecOps

Day la chuong trong tam nhat. Nen viet ky va dung nhieu bang/hinh.

Nen co cac muc:

1. Nguyen tac thiet ke
   - CI va CD tach biet.
   - GitOps la duong deploy chinh.
   - Artifact bat bien bang git SHA/digest.
   - Security shift-left.
   - Least privilege.
   - Mot tool chinh cho mot muc dich.
2. Stack pipeline duoc chon
   - GitHub Actions, SonarQube/SonarCloud, Gitleaks, Trivy, Checkov, OpenTofu, Harbor, Cosign, FluxCD, Helm/Kustomize, Kyverno, ESO/GSM, CloudNativePG, Prometheus/Grafana/Loki/Tempo.
3. Kien truc pipeline tong the
   - Code -> PR validation -> merge main -> build/scan/SBOM/sign/push -> deploy PR -> approval -> FluxCD reconcile -> post-deploy check.
4. Pull Request Pipeline
   - Branch/PR/commit convention.
   - Path filter.
   - Java tests, Python tests, frontend lint/typecheck/test/build.
   - Gitleaks, Trivy fs scan, Checkov, Hadolint, Docker build+Trivy image scan, SonarCloud.
5. Build & Publish Pipeline
   - Detect changed services.
   - Validate services.
   - Build images.
   - Trivy HIGH/CRITICAL gate.
   - Generate SBOM.
   - Push Harbor.
   - Resolve digest.
   - Cosign sign/attest.
   - Upload evidence.
6. GitOps Deployment
   - Deploy PR update Kustomize.
   - Manual review/approval.
   - FluxCD reconcile.
   - Post-deploy rollout and endpoint smoke test.
7. IaC Pipeline
   - OpenTofu fmt/validate.
   - Checkov scan.
   - Remote plan on manual workflow dispatch.
   - Apply co approval.
8. Secret management
   - GitHub Actions variables/secrets.
   - GCP Secret Manager.
   - External Secrets Operator.
   - Harbor push/pull robot accounts.
9. Runtime policy va hardening
   - Kyverno policies.
   - K8s probes/resources/securityContext.
   - Trusted registry, signed image, no plaintext secret.
10. Rollback strategy
   - Revert GitOps commit.
   - FluxCD reconcile digest cu.
   - DB rollback/restore guarded by backup and approval.
11. Runner strategy
   - GitHub-hosted hien tai.
   - Self-hosted runner neu can truy cap private Harbor/Sonar/cluster.

Hinh bat buoc nen co:

- `fig:pipeline-overall`
- `fig:pr-validation-flow`
- `fig:supply-chain-flow`
- `fig:gitops-cd-flow`
- `fig:secret-flow`
- `fig:iac-flow`

Bang bat buoc nen co:

- Bang tool -> muc dich -> ly do chon -> evidence.
- Bang security gate -> workflow job -> dieu kien fail.
- Bang artifact -> noi tao -> noi luu -> cach verify.

### Chuong 6. Hien thuc he thong va pipeline

Muc tieu: mo ta nhung gi da lam trong repo, gan voi file cu the.

Nen co cac muc:

1. Cau truc mono-repo
   - `apps/web`
   - `services/*`
   - `contracts/*`
   - `infra/docker`
   - `infra/k8s`
   - `infra/opentofu`
   - `.github/workflows`
   - `reports`
2. Hien thuc ung dung
   - Frontend React.
   - Gateway.
   - Auth/course/content/progress/assessment/challenge.
   - AI Tutor neu dua vao pham vi bao cao.
3. Docker hoa service
   - Dockerfile theo service.
   - Image naming convention.
   - Non-root runtime where possible.
4. GitHub Actions
   - `ci-pr.yml`: PR gate.
   - `cd-main.yml`: build-scan-push-deploy PR.
   - `infra-plan.yml`: OpenTofu plan.
   - `post-deploy-check.yml`: rollout/smoke.
5. OpenTofu cloud foundation
   - Remote state bucket.
   - GKE Standard regional cluster.
   - IAM/WIF.
   - Secret Manager metadata.
   - Redis.
   - GCS buckets.
   - CloudNativePG backup foundation.
6. Kubernetes manifests
   - Base workload manifests.
   - DevSecOps overlay.
   - Harbor.
   - FluxCD.
   - CloudNativePG.
   - Cloudflare tunnel neu dung public endpoint.
7. Harbor va supply chain
   - Project `sagelms-app`.
   - Robot account push/pull.
   - Image digest, SBOM, Cosign.
8. Database runtime
   - CloudNativePG cluster.
   - WAL archive/base backup.
   - PostgreSQL service endpoint.
9. Deployment runtime
   - Namespace `sagelms-devsecops`.
   - Ingress/static IP/domain.
   - ESO sync secret.

### Chuong 7. Danh gia, kiem thu va bang chung

Muc tieu: bien repo evidence thanh bang chung khoa hoc/kien truc, khong chi chup anh man hinh.

Nen co cac muc:

1. Phuong phap danh gia
   - Kiem thu source code.
   - Kiem thu CI/CD gates.
   - Kiem thu image/security artifact.
   - Kiem thu hạ tang cloud.
   - Kiem thu deployment runtime.
2. Ket qua PR validation
   - Gitleaks.
   - Unit tests Java/Python.
   - Frontend lint/typecheck/test/build.
   - Trivy fs scan.
   - Checkov infra/workflows/Dockerfiles.
   - OpenTofu validate.
   - SonarCloud neu bat.
3. Ket qua build/publish
   - Bang image cua gateway/auth/course/content/progress/assessment/challenge/web.
   - Trivy PASS.
   - SBOM file path.
   - Digest SHA256.
   - Cosign evidence neu da co.
4. Ket qua cloud foundation
   - `tofu validate` pass.
   - `tofu plan` no-op.
   - Checkov 109 passed, 0 failed, 18 skipped neu van dung evidence hien tai.
   - GKE 2 nodes Ready.
   - CloudNativePG Ready.
   - WAL archive success.
   - Manual backup completed.
   - Redis READY.
   - ESO/ClusterSecretStore Ready.
5. Ket qua deployment
   - FluxCD reconcile.
   - `kubectl rollout status`.
   - Pod/Ingress evidence.
   - Public endpoint smoke test.
6. Demo scenario
   - Login/register.
   - Course/content.
   - Assessment/challenge.
   - Admin/instructor flow.
   - Neu demo pipeline: tao PR -> fail/pass gate -> merge -> build -> deploy PR -> FluxCD -> smoke.
7. Doi chieu voi KPI/DoD
   - 100% image deploy co scan.
   - Co SBOM/digest.
   - Secret khong hardcode.
   - Infra quan ly bang OpenTofu.
   - Runtime dung GKE/Kustomize/GitOps.

Bang evidence nen co:

| Nhom evidence | Noi dung | File/anh dua vao bao cao |
| --- | --- | --- |
| CI PR | Job summary cua `ci-pr.yml` | Screenshot GitHub Actions |
| Image security | Trivy report | `reports/trivy/*.txt` |
| SBOM | CycloneDX JSON | `reports/sbom/<sha>/*-sbom.cdx.json` |
| Digest | Digest table | `reports/image-digests-*.md` |
| Deploy summary | Service/image/digest/pass | `reports/deploy-summary-*.md` |
| Cloud | GKE/CNPG/Redis/ESO status | `docs/evidence/devsecops-cloud-foundation-evidence.md` |
| Post deploy | Rollout/smoke report | GitHub Actions artifact |

### Chuong 8. Quan ly du an va phan cong

Muc tieu: cho thay nhom lam viec co to chuc, co RACI, co convention va tich hop.

Nen co cac muc:

1. Mo hinh phan cong
   - Nhom A Platform & Runtime.
   - Nhom B CI/CD & Supply Chain.
2. Vai tro
   - Thang: Cloud/IaC Owner.
   - Member 3: Runtime Platform Owner.
   - Member 1: CI/CD Automation Owner.
   - Member 2: Artifact & Supply Chain Owner.
3. Vertical slice auth-service
   - Ly do chon auth-service.
   - Luong tich hop tu build image den GKE.
4. Convention tich hop
   - Image naming.
   - Namespace.
   - Secret naming.
   - GitOps digest format.
5. Tien do theo phase/sprint
   - Foundation & CI baseline.
   - Harbor & supply chain.
   - GitOps CD.
   - Runtime hardening/observability.
6. Raci/review matrix
7. Rui ro va phuong an du phong
   - Chi phi cloud.
   - Harbor/GitOps/TLS.
   - Scan false positive.
   - CloudNativePG restore drill.
   - Pipeline build nhieu service lau.

### Chuong 9. Thao luan

Muc tieu: danh gia trung thuc, neu trade-off va huong mo rong.

Nen co cac muc:

1. Ket qua dat duoc
   - Web microservices MVP.
   - Pipeline DevSecOps end-to-end.
   - Cloud foundation production-oriented.
2. Diem manh
   - Tooling ro vai tro, khong chong cheo scanner.
   - GitOps deployment.
   - Evidence day du: SBOM, digest, scan, cloud outputs.
   - Mot Shared Cloud DevSecOps Environment tiet kiem chi phi nhung van demo du luong.
3. Han che
   - Chua tach dev/staging/prod that.
   - Mot so policy co the moi audit thay vi enforce.
   - Restore drill CNPG can hoan thanh neu chua co.
   - Observability co the chua day du dashboard/alert.
   - AI Tutor/runtime worker co the ngoai demo chinh neu chua deploy.
4. So sanh voi production thuc te
   - Can multi-env, HA database, full disaster recovery drill, SLO/SLA, canary/blue-green, central logging/alerting hoan chinh.
5. Huong phat trien
   - Kyverno verifyImages enforce.
   - Cosign keyless/OIDC standardization.
   - Restore drill tu dong.
   - Progressive delivery.
   - SLSA/provenance.
   - Full observability dashboards.

### Chuong 10. Ket luan

Nen tom tat ngan:

1. Do an da xay dung SageLMS microservices.
2. Pipeline DevSecOps da bao phu tu PR den runtime.
3. Cloud/GKE/IaC/GitOps/supply-chain evidence chung minh tinh kha thi.
4. Huong mo rong neu dua len production thuc te.

## 5. Phu luc can chuan bi

### Appendix A. Demo script

Nen viet theo hai luong:

1. Demo ung dung:
   - Login/register.
   - Admin/instructor/student.
   - Course/content.
   - Assessment/challenge.
2. Demo pipeline:
   - Tao branch/PR.
   - PR validation pass/fail.
   - Merge main.
   - CD build/scan/push/SBOM/digest/sign.
   - Deploy PR.
   - FluxCD reconcile.
   - Post-deploy smoke test.

### Appendix B. Workflow snippets

Chi trich cac doan quan trong, khong paste toan bo YAML:

- Gitleaks job.
- Trivy filesystem/image scan.
- Checkov infra/workflow/Dockerfile.
- OpenTofu validate/plan.
- Build/push Harbor.
- Generate SBOM.
- Cosign sign/attest.
- Deploy PR update Kustomize.
- Post-deploy rollout/smoke.

### Appendix C. Security reports

Nen dua:

- Trivy report summary.
- SBOM metadata mau.
- Digest table.
- Cosign output neu da co.
- Checkov summary.
- SonarCloud screenshot neu co.

### Appendix D. Cloud outputs

Nen dua:

- GKE cluster name/region/node status.
- Namespace list.
- CNPG cluster Ready.
- WAL archive + manual backup.
- Redis endpoint/status.
- ESO ClusterSecretStore Ready.
- Harbor endpoint/project.

### Appendix E. API contracts

Nen dua link/list cac OpenAPI:

- `contracts/openapi/auth.yaml`
- `contracts/openapi/gateway.yaml`
- `contracts/openapi/course.yaml`
- `contracts/openapi/content.yaml`
- `contracts/openapi/progress.yaml`
- `contracts/openapi/assessment.yaml`
- `contracts/openapi/ai-tutor.yaml`

## 6. Danh sach hinh can ve

1. Component diagram SageLMS microservices.
2. Request flow qua Gateway.
3. Pipeline tong the: PR -> Build -> Harbor -> GitOps -> GKE.
4. PR validation flow.
5. Supply chain security flow: build -> scan -> push -> digest -> SBOM -> sign.
6. GitOps deployment flow: deploy PR -> approval -> FluxCD -> rollout.
7. GCP/GKE topology: VPC, GKE, Harbor, CNPG, Redis, GCS, Secret Manager.
8. Secret flow: GitHub/GSM -> ESO -> Kubernetes Secret -> Pod.
9. CloudNativePG backup/WAL flow.
10. RACI/phase timeline.

## 7. Danh sach bang can co

1. Bang service/port/tech stack.
2. Bang module chuc nang SageLMS.
3. Bang tool DevSecOps va vai tro.
4. Bang security gates.
5. Bang GitHub Actions workflow/job.
6. Bang artifact evidence.
7. Bang namespaces va muc dich.
8. Bang OpenTofu modules.
9. Bang KPI/Definition of Done.
10. Bang RACI.
11. Bang rui ro va mitigation.
12. Bang limitations/future work.

## 8. Thu tu viet bao cao de khong bi roi

1. **Chot narrative 1 trang**: SageLMS microservices + DevSecOps pipeline + Shared Cloud DevSecOps Environment.
2. **Lap bang evidence matrix** truoc khi viet chuong 7.
3. **Ve hinh truoc**: architecture, pipeline, cloud topology, secret flow.
4. **Viet chuong 4 va 5 truoc** vi day la xương song cua bao cao.
5. **Viet chuong 6 tu repo**: moi muc gan voi file/folder/workflow that.
6. **Viet chuong 7 tu evidence**: dung screenshot + report path + ket qua.
7. **Viet chuong 1-3 sau** de gioi thieu khop voi ket qua thuc te.
8. **Viet chuong 8-10 cuoi cung** de tong ket phan cong, han che, ket luan.
9. **Chuyen sang LaTeX polish**: caption, cross-reference, danh muc viet tat, tai lieu tham khao.
10. **Review lan cuoi**: moi claim lon phai co hinh, bang, file, screenshot hoac log evidence.

## 9. Checklist truoc khi nop bao cao

- [ ] Bao cao noi ro trong tam la pipeline DevSecOps, khong chi la web LMS.
- [ ] Co mot chuong rieng cho kien truc pipeline.
- [ ] Co bang mapping tool -> muc dich -> evidence.
- [ ] Co hinh tong the pipeline va GitOps flow.
- [ ] Co evidence image digest/SBOM/Trivy.
- [ ] Co evidence GKE/CNPG/Redis/ESO/Harbor.
- [ ] Co workflow screenshots hoac log GitHub Actions.
- [ ] Co noi ro vi sao chi dung mot Shared Cloud DevSecOps Environment.
- [ ] Co phan han che va huong phat trien trung thuc.
- [ ] Phu luc co demo script va command/evidence quan trong.
- [ ] Tat ca hinh/bang co caption va duoc refer trong text.
- [ ] Tat ca thuat ngu viet tat co giai thich lan dau: CI/CD, DevSecOps, IaC, SBOM, SAST, GitOps, WIF, ESO, CNPG.

## 10. Goi y title

Co the chon mot trong cac tieu de:

1. **Thiet ke va trien khai pipeline DevSecOps cho he thong web microservices SageLMS tren GCP/GKE**
2. **Xay dung SageLMS va pipeline CI/CD DevSecOps production-oriented cho kien truc microservices**
3. **Ung dung DevSecOps, GitOps va Infrastructure as Code trong trien khai SageLMS tren Kubernetes**

Tieu de 1 phu hop nhat voi noi dung repo hien tai.
