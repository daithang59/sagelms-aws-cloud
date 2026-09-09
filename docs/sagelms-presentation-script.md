# Script thuyết trình đồ án SageLMS DevSecOps

Script này dùng theo 4 slide đã chuẩn bị. Mục tiêu là nói rõ ý, dễ hiểu, không cần đọc lại nguyên văn trên slide.

Thời lượng đề xuất: 5 đến 7 phút. Phần cần nói kỹ nhất là Slide 4 - kiến trúc tổng thể.

## Slide 1 - Giới thiệu đề tài

Kính chào thầy và các bạn. Nhóm em là Nhóm 7, thực hiện đồ án môn Công nghệ DevOps và Ứng dụng.

Đề tài của nhóm là **Thiết kế Pipeline DevSecOps cho hệ thống LMS Microservices**. Hệ thống được đặt tên là **SageLMS**, một nền tảng quản lý học tập gồm frontend, API Gateway và nhiều backend service.

Điểm chính của đồ án không chỉ là xây dựng một web LMS, mà là thiết kế quy trình DevSecOps cho toàn bộ vòng đời ứng dụng: từ lúc developer viết code, tạo pull request, build container image, kiểm tra bảo mật, ký số artifact, cho đến triển khai lên Google Kubernetes Engine bằng GitOps.

Trong phần trình bày, nhóm em sẽ đi qua 3 nội dung chính: mục tiêu đề tài, công nghệ sử dụng và kiến trúc tổng thể của hệ thống.

**Chuyển slide:** Trước tiên, em xin trình bày mục tiêu của đề tài.

## Slide 2 - Mục tiêu đề tài

Mục tiêu của đồ án là xây dựng SageLMS theo kiến trúc microservices và thiết kế pipeline DevSecOps để kiểm soát quá trình phát triển, đóng gói và triển khai hệ thống.

Về ứng dụng, SageLMS gồm frontend, API Gateway và các backend service như authentication, course, content, progress, assessment và challenge. Frontend phục vụ giao diện người dùng. Gateway là điểm vào chung cho API, chịu trách nhiệm xác thực JWT, phân quyền RBAC và chuyển request đến đúng service.

Về pipeline, nhóm muốn mọi thay đổi đều được kiểm tra tự động. Khi có pull request, hệ thống chạy test, lint, quét secret, quét dependency và kiểm tra cấu hình hạ tầng. Khi build image, pipeline tiếp tục quét lỗ hổng bằng Trivy, tạo SBOM, push image lên Harbor, ký số bằng Cosign và verify lại trước khi triển khai.

Về hạ tầng, nhóm dùng OpenTofu để quản lý tài nguyên trên GCP như GKE, GCS bucket, IAM, Secret Manager, storage cho Harbor và backup cho CloudNativePG.

Điểm quan trọng là CI không deploy trực tiếp vào cluster. Việc triển khai đi qua GitOps với FluxCD, nên trạng thái runtime được lưu trong Git, có review, có lịch sử thay đổi và có thể rollback.

**Ý cần nhấn mạnh:** Đồ án tập trung vào một chuỗi DevSecOps end-to-end: kiểm tra sớm, chuẩn hóa image, bảo vệ secret, deploy bằng GitOps và có evidence cho từng bước.

**Chuyển slide:** Tiếp theo là các nhóm công nghệ mà nhóm sử dụng để hiện thực hệ thống.

## Slide 3 - SageLMS Tech Stack

Tech stack của SageLMS được chia thành 4 nhóm chính.

Nhóm thứ nhất là **Application**. Frontend dùng React, Vite, TypeScript và TailwindCSS. Backend chính dùng Spring Boot, Spring Cloud Gateway và Java 17. PostgreSQL là database chính, Redis dùng cho cache hoặc queue. AI Tutor có source/prototype bằng FastAPI và Python, nhưng chưa nằm trong runtime GKE chính của bản demo.

Nhóm thứ hai là **CI/CD và Supply Chain**. GitHub Actions chạy pipeline. Docker và BuildKit build image. Trivy quét lỗ hổng và tạo SBOM. Harbor lưu container image. Cosign ký image, attest SBOM và verify artifact.

Nhóm thứ ba là **Cloud và Kubernetes**. Hệ thống chạy trên Google Cloud Platform, cụ thể là GKE. OpenTofu quản lý hạ tầng bằng code. CloudNativePG chạy PostgreSQL trên Kubernetes. Secret được lưu trong Google Secret Manager và đồng bộ vào cluster bằng External Secrets Operator.

Nhóm thứ tư là **GitOps và Runtime Security**. FluxCD đồng bộ manifest từ Git vào cluster. Kustomize giúp tách base và overlay theo môi trường. Kyverno đóng vai trò admission policy, giúp kiểm tra hoặc chặn các manifest/workload không đạt yêu cầu bảo mật trước khi chạy trong cluster. ingress-nginx và Cloudflare Tunnel đưa traffic public vào hệ thống. Prometheus và Grafana hỗ trợ quan sát hệ thống.

Tóm lại, các công nghệ này nối với nhau thành một luồng: code đi vào CI/CD, tạo ra image tin cậy, cập nhật GitOps manifest, rồi FluxCD triển khai lên GKE.

**Chuyển slide:** Sau đây là phần quan trọng nhất: kiến trúc tổng thể của hệ thống SageLMS.

## Slide 4 - Kiến trúc tổng thể hệ thống

Slide này mô tả toàn bộ hệ thống SageLMS trên GKE. Để dễ hiểu, em sẽ trình bày theo 5 luồng chính.

### 1. Luồng từ developer đến CI/CD

Developer push code hoặc tạo pull request lên GitHub. Repository chứa source code, Dockerfile, Kubernetes manifest, OpenTofu code và GitHub Actions workflow.

Khi có pull request, GitHub Actions chạy build, test, lint, quét secret, quét dependency và kiểm tra hạ tầng. Mục tiêu là phát hiện lỗi sớm trước khi code được merge.

Khi chạy CD, workflow build Docker image cho service, quét image bằng Trivy, tạo SBOM, rồi push image lên Harbor Registry. Image được tag theo Git SHA để biết chính xác image được tạo từ commit nào.

### 2. Luồng bảo vệ artifact

Sau khi image được push lên Harbor, pipeline lấy image digest dạng `sha256`. Digest là định danh bất biến của image, nên khi deploy sẽ tránh rủi ro tag bị ghi đè.

Tiếp theo, pipeline dùng Cosign để ký image và attest SBOM. Sau đó chạy `cosign verify` và `cosign verify-attestation`. Chỉ khi chữ ký image và SBOM attestation đều verify thành công, pipeline mới mở deploy pull request.

Luồng đúng của nhóm là:

```text
Build -> Trivy scan -> Generate SBOM -> Push image
-> Resolve digest -> Sign -> Attest -> Verify -> Open deploy PR
```

### 3. Luồng GitOps với FluxCD

Pipeline không apply trực tiếp vào Kubernetes. Thay vào đó, pipeline cập nhật image digest trong GitOps manifest.

FluxCD chạy trong cluster sẽ theo dõi repository. Khi thấy manifest thay đổi, FluxCD so sánh trạng thái mong muốn trong Git với trạng thái thật trong cluster, rồi tự động đồng bộ.

Cách này giúp deployment có kiểm soát hơn: mọi thay đổi đều nằm trong Git, có pull request, có lịch sử và có thể rollback bằng cách revert commit.

### 4. Runtime trên GKE

Ở trung tâm kiến trúc là GKE cluster. Trong cluster có namespace ứng dụng `sagelms-devsecops`, chứa web frontend, gateway và các backend service như auth, course, content, progress, assessment và challenge.

Web frontend phục vụ giao diện người dùng. API Gateway là cửa vào của backend API. Gateway kiểm tra JWT, phân quyền RBAC, gắn correlation ID và chuyển request đến service phù hợp.

Các backend service xử lý nghiệp vụ riêng. Ví dụ auth-service xử lý đăng nhập và token, course-service xử lý khóa học, content-service xử lý nội dung, progress-service theo dõi tiến độ, assessment-service xử lý bài kiểm tra và challenge-service xử lý thử thách.

Về dữ liệu, hệ thống dùng PostgreSQL thông qua CloudNativePG. Mỗi service có schema riêng để tách ranh giới dữ liệu. CloudNativePG có backup và WAL archive ra GCS. Redis được dùng cho cache hoặc queue khi cần.

Harbor Registry lưu container image. Phần storage của Harbor được thiết kế dùng GCS bucket để phù hợp hơn với cloud runtime.

### 5. Public traffic, policy, secret và monitoring

Người dùng truy cập domain public qua Cloudflare. Traffic đi qua Cloudflare Tunnel vào cluster, sau đó tới ingress-nginx.

Ingress rule chia traffic thành 2 hướng:

```text
/api/v1 -> gateway:8080
/       -> web:80
```

Điểm này rất quan trọng. API request phải đi qua Gateway để kiểm tra JWT và RBAC. Nếu route sai, ví dụ `/api/v1` đi vào web nginx, thì API sẽ không được xử lý đúng.

Về policy runtime, Kyverno được đặt ở lớp admission control. Nói đơn giản, trước khi một workload được nhận vào cluster, Kyverno có thể kiểm tra các rule như không chạy privileged container, không thiếu securityContext, không dùng image sai chuẩn hoặc không đáp ứng policy của nhóm. Trong đồ án, Kyverno giúp thể hiện lớp kiểm soát bảo mật ở runtime, bổ sung cho các bước scan ở CI/CD.

Về secret, nhóm không hardcode secret trong source code hoặc manifest. Secret được lưu trong Google Secret Manager, sau đó External Secrets Operator đồng bộ thành Kubernetes Secret. Các secret này dùng cho Cloudflare Tunnel, Harbor pull secret, database và các cấu hình nhạy cảm khác.

Về monitoring, Prometheus thu thập metrics từ cluster và workload. Grafana dùng để hiển thị dashboard, hỗ trợ quan sát và debug sau khi triển khai.

### Kết luận cho slide kiến trúc

Tóm lại, kiến trúc SageLMS có 3 điểm chính.

Thứ nhất, artifact được kiểm soát bằng Git SHA, digest, Trivy scan, SBOM và Cosign.

Thứ hai, deployment đi qua GitOps với FluxCD, không deploy trực tiếp từ CI.

Thứ ba, runtime trên GKE có đủ các lớp cần thiết: Cloudflare Tunnel, ingress-nginx, API Gateway, microservices, Kyverno policy, database, secret management, registry và monitoring.

Vì vậy, SageLMS không chỉ là một web LMS chạy trên Kubernetes, mà là một mô hình DevSecOps end-to-end cho hệ thống web microservices.

## Bản rút gọn nếu thiếu thời gian

Nếu thời gian bị giới hạn, có thể nói ngắn như sau:

SageLMS là hệ thống LMS microservices gồm frontend, gateway và nhiều backend service. Nhóm thiết kế pipeline DevSecOps để kiểm soát từ code đến runtime. Pull request được test và scan. Image được build, quét bằng Trivy, tạo SBOM, push lên Harbor, ký và verify bằng Cosign. Deployment không apply trực tiếp mà đi qua GitOps với FluxCD. Runtime chạy trên GKE, traffic public đi qua Cloudflare Tunnel và ingress-nginx, API đi vào Gateway, Kyverno kiểm soát policy ở admission layer, dữ liệu dùng CloudNativePG/PostgreSQL, secret lấy từ Google Secret Manager qua External Secrets Operator. Điểm chính của đồ án là tạo được chuỗi kiểm soát end-to-end cho microservices.
