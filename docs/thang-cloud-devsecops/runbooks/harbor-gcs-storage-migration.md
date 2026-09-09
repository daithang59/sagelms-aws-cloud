# Harbor GCS Storage Migration Runbook

Runbook này chuyển Harbor registry từ PVC/GCE Persistent Disk sang GCS. Mục tiêu là giữ metadata Harbor hiện tại, copy image blobs từ PVC sang bucket, rồi đổi registry backend sang GCS bằng Helm.

## Trạng Thái Hiện Tại

- Harbor namespace: `harbor`
- Helm release: `harbor`
- Chart: `harbor/harbor` version `1.19.0`
- Harbor app: `2.15.0`
- Domain: `harbor.sagelms.id.vn`
- Registry PVC hiện tại: `harbor/harbor-registry`
- Registry storage hiện tại: filesystem tại `/storage`
- GCS bucket đích: `gs://sagelms-devsecops-harbor-registry`
- Registry KSA mới: `harbor/harbor-registry`
- Registry GSA mới: `sagelms-devsecops-harbor-gcs@sagelms.iam.gserviceaccount.com`

Không chạy `helm upgrade` sang GCS trước khi copy blobs hoặc rebuild/repush toàn bộ image. Nếu đổi backend sang bucket rỗng, database Harbor vẫn còn metadata nhưng pulls có thể lỗi vì thiếu layers/manifests.

## Bước 1: Tạo GCS Bucket Và Workload Identity

```powershell
cd C:\NT548_Project\SageLMS\sagelms\infra\opentofu\envs\devsecops
tofu init
tofu fmt -recursive ..\..
tofu validate
tofu plan -out harbor-gcs-storage.tfplan
tofu apply harbor-gcs-storage.tfplan
tofu output harbor_registry_storage
```

Kết quả cần thấy:

```text
bucket_url = "gs://sagelms-devsecops-harbor-registry"
service_account_email = "sagelms-devsecops-harbor-gcs@sagelms.iam.gserviceaccount.com"
ksa_namespace = "harbor"
ksa_name = "harbor-registry"
```

## Bước 2: Tạo Kubernetes ServiceAccount Cho Registry

```powershell
cd C:\NT548_Project\SageLMS\sagelms
kubectl apply -f infra\k8s\devsecops\harbor\namespace.yaml
kubectl apply -f infra\k8s\devsecops\harbor\harbor-foundation.yaml
kubectl -n harbor get sa harbor-registry -o jsonpath='{.metadata.annotations.iam\.gke\.io/gcp-service-account}'
```

Giá trị trả về phải là:

```text
sagelms-devsecops-harbor-gcs@sagelms.iam.gserviceaccount.com
```

## Bước 3: Kiểm Tra Dung Lượng PVC Trước Migration

```powershell
kubectl -n harbor exec deploy/harbor-registry -c registry -- sh -c "du -sh /storage && find /storage/docker/registry/v2 -maxdepth 3 -type d | head"
kubectl -n harbor get pvc harbor-registry
```

Nếu `/storage/docker/registry/v2` không tồn tại hoặc dung lượng gần như rỗng, có thể cân nhắc bỏ copy và rebuild/repush image sau khi đổi sang GCS. Với trạng thái đã push image vào Harbor, nên copy.

## Bước 4: Dừng Writes Trong Maintenance Window

```powershell
kubectl -n harbor scale deploy harbor-core --replicas=0
kubectl -n harbor scale deploy harbor-jobservice --replicas=0
kubectl -n harbor scale deploy harbor-registry --replicas=0
kubectl -n harbor wait --for=delete pod -l app=harbor,component=core --timeout=120s
kubectl -n harbor wait --for=delete pod -l app=harbor,component=jobservice --timeout=120s
kubectl -n harbor wait --for=delete pod -l app=harbor,component=registry --timeout=120s
```

Điều cần kiểm tra là không còn pod registry/core/jobservice đang Running:

```powershell
kubectl -n harbor get pod -l app=harbor,component=registry
kubectl -n harbor get pod -l app=harbor,component=core
kubectl -n harbor get pod -l app=harbor,component=jobservice
```

## Bước 5: Copy Blobs Từ PVC Sang GCS

```powershell
kubectl apply -f infra\k8s\devsecops\harbor\registry-pvc-to-gcs-job.yaml
kubectl -n harbor wait --for=condition=complete job/harbor-registry-pvc-to-gcs --timeout=30m
kubectl -n harbor logs job/harbor-registry-pvc-to-gcs
```

Kiểm tra objects trong bucket:

```powershell
gcloud storage ls "gs://sagelms-devsecops-harbor-registry/docker/registry/v2/"
gcloud storage du -s "gs://sagelms-devsecops-harbor-registry"
kubectl -n harbor delete job harbor-registry-pvc-to-gcs --ignore-not-found
```

Nếu job fail vì thiếu quyền GCS, kiểm tra lại:

```powershell
kubectl -n harbor describe sa harbor-registry
gcloud storage buckets get-iam-policy gs://sagelms-devsecops-harbor-registry
```

## Bước 6: Đổi Harbor Registry Backend Sang GCS

Luôn dùng `--reuse-values` để giữ domain, TLS và secrets hiện tại của release.

```powershell
helm repo update
helm upgrade harbor harbor/harbor `
  -n harbor `
  --version 1.19.0 `
  --reuse-values `
  -f infra\k8s\devsecops\harbor\values-gcs.yaml
```

Chờ rollout:

```powershell
kubectl -n harbor rollout status deploy/harbor-registry --timeout=5m
kubectl -n harbor rollout status deploy/harbor-core --timeout=5m
kubectl -n harbor rollout status deploy/harbor-jobservice --timeout=5m
```

## Bước 7: Verify Sau Migration

```powershell
kubectl -n harbor get deploy harbor-registry -o jsonpath='{.spec.template.spec.serviceAccountName}'
kubectl -n harbor get deploy harbor-registry -o jsonpath='{.spec.template.spec.automountServiceAccountToken}'
kubectl -n harbor get cm harbor-registry -o yaml | Select-String -Pattern "gcs|bucket|sagelms-devsecops-harbor-registry"
curl.exe -I https://harbor.sagelms.id.vn/v2/
```

Kết quả mong muốn:

- ServiceAccount là `harbor-registry`.
- `automountServiceAccountToken` là `true`.
- ConfigMap registry có `storage.gcs.bucket: sagelms-devsecops-harbor-registry`.
- `/v2/` trả `401 Unauthorized` hoặc `200` tùy auth context, nhưng không timeout.

Test image thật:

```powershell
docker login harbor.sagelms.id.vn
docker pull harbor.sagelms.id.vn/sagelms-app/web:dev
docker pull harbor.sagelms.id.vn/sagelms-app/gateway:dev
```

Nếu image cũ không pull được nhưng Harbor UI vẫn lên, kiểm tra bucket path trước. Dữ liệu registry phải nằm dưới:

```text
gs://sagelms-devsecops-harbor-registry/docker/registry/v2/
```

## Rollback

Nếu Harbor lỗi sau khi đổi backend:

```powershell
helm upgrade harbor harbor/harbor `
  -n harbor `
  --version 1.19.0 `
  --reuse-values `
  --set persistence.imageChartStorage.type=filesystem `
  --set registry.serviceAccountName="" `
  --set registry.automountServiceAccountToken=false

kubectl -n harbor rollout status deploy/harbor-registry --timeout=5m
curl.exe -I https://harbor.sagelms.id.vn/v2/
```

PVC `harbor-registry` đang có `helm.sh/resource-policy: keep`, nên rollback filesystem vẫn còn dữ liệu cũ nếu chưa xóa PVC/PV.

## Checklist Bàn Giao

```text
[ ] OpenTofu plan/apply tạo bucket, GSA, bucket IAM và Workload Identity binding.
[ ] KSA harbor/harbor-registry đã annotate đúng GSA.
[ ] Đã copy /storage sang gs://sagelms-devsecops-harbor-registry.
[ ] Helm release Harbor dùng GCS backend.
[ ] Harbor UI truy cập được qua https://harbor.sagelms.id.vn.
[ ] docker pull một image đã tồn tại thành công.
[ ] CI/GitHub REGISTRY_HOST vẫn là harbor.sagelms.id.vn.
[ ] Không có JSON service account key trong repo hoặc Secret Manager cho registry.
```
