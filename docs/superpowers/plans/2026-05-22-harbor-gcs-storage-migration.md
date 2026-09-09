# Harbor GCS Storage Migration Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Move Harbor registry image blob storage from the current GKE PVC/GCE Persistent Disk to GCS without losing existing Harbor artifacts.

**Architecture:** Provision a dedicated GCS bucket and Google Service Account through OpenTofu, map `harbor/harbor-registry` to that GSA with GKE Workload Identity, copy the existing `/storage` registry tree to the bucket, then switch the Harbor Helm release to `persistence.imageChartStorage.type=gcs` with `--reuse-values`.

**Tech Stack:** OpenTofu, Google Cloud Storage, GKE Workload Identity, Kubernetes ServiceAccount, Harbor Helm chart `1.19.0`, Harbor `2.15.0`.

---

### Task 1: Add Harbor GCS Foundation IaC

**Files:**
- Create: `infra/opentofu/modules/harbor-registry-storage/main.tf`
- Create: `infra/opentofu/modules/harbor-registry-storage/variables.tf`
- Create: `infra/opentofu/modules/harbor-registry-storage/outputs.tf`
- Create: `infra/opentofu/modules/harbor-registry-storage/README.md`
- Modify: `infra/opentofu/envs/devsecops/main.tf`
- Modify: `infra/opentofu/envs/devsecops/variables.tf`
- Modify: `infra/opentofu/envs/devsecops/outputs.tf`
- Modify: `infra/opentofu/modules/README.md`

- [ ] **Step 1: Create module resources**

Add a bucket with `force_destroy = false`, uniform bucket-level access, public access prevention, object versioning, a Harbor registry GSA, bucket IAM, and Workload Identity binding for `harbor/harbor-registry`.

- [ ] **Step 2: Wire module into devsecops env**

Set defaults:

```hcl
harbor_registry_bucket_name        = "sagelms-devsecops-harbor-registry"
harbor_registry_service_account_id = "sagelms-devsecops-harbor-gcs"
harbor_registry_ksa_namespace      = "harbor"
harbor_registry_ksa_name           = "harbor-registry"
```

- [ ] **Step 3: Verify OpenTofu syntax**

Run:

```powershell
cd C:\NT548_Project\SageLMS\sagelms\infra\opentofu\envs\devsecops
tofu init
tofu fmt -recursive ..\..
tofu validate
```

Expected: formatting succeeds and validation returns success.

### Task 2: Add Kubernetes And Helm Migration Artifacts

**Files:**
- Modify: `infra/k8s/devsecops/kustomization.yaml`
- Modify: `infra/k8s/devsecops/namespaces.yaml`
- Create: `infra/k8s/devsecops/harbor-registry-foundation.yaml`
- Create: `infra/k8s/devsecops/harbor/values-gcs.yaml`
- Create: `infra/k8s/devsecops/harbor/registry-pvc-to-gcs-job.yaml`

- [ ] **Step 1: Add Harbor namespace and registry KSA**

Create `harbor/harbor-registry` with annotation:

```yaml
iam.gke.io/gcp-service-account: sagelms-devsecops-harbor-gcs@sagelms.iam.gserviceaccount.com
```

- [ ] **Step 2: Add Helm GCS values overlay**

Set:

```yaml
registry:
  serviceAccountName: harbor-registry
  automountServiceAccountToken: true
persistence:
  imageChartStorage:
    type: gcs
    gcs:
      bucket: sagelms-devsecops-harbor-registry
      useWorkloadIdentity: true
```

- [ ] **Step 3: Add manual migration Job**

Use `gcr.io/google.com/cloudsdktool/google-cloud-cli:slim` to run:

```sh
gcloud storage rsync -r /storage gs://sagelms-devsecops-harbor-registry
```

Do not include this Job in kustomization.

### Task 3: Document Safe Operational Runbook

**Files:**
- Create: `docs/thang-cloud-devsecops/runbooks/harbor-gcs-storage-migration.md`
- Modify: `docs/thang-cloud-devsecops/README.md`

- [ ] **Step 1: Document pre-checks**

Include current release, namespace, PVC, bucket, KSA and GSA names.

- [ ] **Step 2: Document migration sequence**

Order must be: apply IaC, apply KSA, inspect PVC, stop Harbor writes, copy blobs, Helm upgrade, verify pulls.

- [ ] **Step 3: Document rollback**

Rollback must switch `persistence.imageChartStorage.type=filesystem` and restore registry `serviceAccountName`/token settings while reusing existing Helm values.

### Task 4: Execute Runtime Migration

**Files:**
- No repo changes expected.

- [ ] **Step 1: Apply OpenTofu**

Run:

```powershell
cd C:\NT548_Project\SageLMS\sagelms\infra\opentofu\envs\devsecops
tofu init
tofu plan -out harbor-gcs-storage.tfplan
tofu apply harbor-gcs-storage.tfplan
```

- [ ] **Step 2: Apply KSA**

Run:

```powershell
cd C:\NT548_Project\SageLMS\sagelms
kubectl apply -f infra\k8s\devsecops\namespaces.yaml
kubectl apply -f infra\k8s\devsecops\harbor-registry-foundation.yaml
```

- [ ] **Step 3: Migrate data**

Run the copy job from `infra/k8s/devsecops/harbor/registry-pvc-to-gcs-job.yaml` after scaling Harbor registry to 0.

- [ ] **Step 4: Switch Harbor to GCS**

Run:

```powershell
helm upgrade harbor harbor/harbor -n harbor --version 1.19.0 --reuse-values -f infra\k8s\devsecops\harbor\values-gcs.yaml
```

- [ ] **Step 5: Verify**

Run:

```powershell
kubectl -n harbor rollout status deploy/harbor-registry --timeout=5m
curl.exe -I https://harbor.sagelms.id.vn/v2/
docker pull harbor.sagelms.id.vn/sagelms-app/web:dev
```

Expected: rollout succeeds, `/v2/` responds, and at least one existing image pulls successfully.
