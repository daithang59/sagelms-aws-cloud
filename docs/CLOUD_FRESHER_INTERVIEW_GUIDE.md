# SageLMS — Cẩm nang phỏng vấn Cloud/DevOps

Dành cho Cloud/DevOps Fresher–Junior. Mốc mã nguồn AWS là `1670e0a`. Số liệu cấu hình lấy từ IaC. Phần lịch sử dựa trên Git và nhật ký dự án. Trạng thái AWS hiện tại và phần đóng góp cá nhân cần bằng chứng riêng.

**Cách học.** Nhìn [hình đường đi request](#hinh-request), kể lại bằng lời của ní, rồi thử trả lời [một ca sự cố](#chontinhhuong) trước khi mở đáp án. Mỗi ca đều có câu hỏi để luyện nói thành tiếng.

## Mục lục

- [1. Giới thiệu dự án và ôn nhanh](#cv)
- [2. Kiến trúc và triển khai qua ba sơ đồ](#so-do-phong-van)
- [3. Tám bài mock xử lý sự cố](#mock-troubleshoot)
- [4. Ba câu chuyện STAR từ lịch sử dự án](#star)
- [5. Hai mươi lăm câu ưu tiên và hai buổi phỏng vấn thử](#cau-uu-tien)
- [Phụ lục A. Bộ 130 câu hỏi](#cau-hoi)
- [Phụ lục B. Kiến trúc chi tiết, bằng chứng và thuật ngữ](#phu-luc-ky-thuat)
  - [Ba sơ đồ Mermaid đã render](#so-do-chi-tiet)
- [Phụ lục C. Bài thực hành và lệnh chẩn đoán](#on-tap)

<a id="cv"></a>
## 1. Giới thiệu dự án và ôn nhanh

### Ôn trong 30 phút

| Thời gian | Bài luyện | Đầu ra |
| --- | --- | --- |
| 5 phút | Đọc pitch và điền [phần việc cá nhân](#phan-viec) | Nói 60–90 giây, chỉ ra một file hoặc commit liên quan đến phần mình làm |
| 7 phút | Vẽ [ba luồng](#so-do-phong-van) | Chỉ được ai gọi ai, đi qua mạng nào và dùng role nào |
| 12 phút | Chọn hai [mock sự cố](#mock-troubleshoot) | Nói tín hiệu kiểm tra đầu tiên, một nhánh chẩn đoán khác và một phép thử phục hồi |
| 6 phút | Chọn một [case STAR](#star) và ba [câu ưu tiên](#cau-uu-tien) | Kể một việc bản thân xác nhận được và trả lời ba câu ngắn |

### Pitch 60–90 giây

> “SageLMS là nền tảng học tập. Học viên mở khóa học, xem tài liệu, làm bài và hỏi AI Tutor.
>
> Ví dụ khi học viên mở danh sách khóa học, ALB chuyển request API tới Gateway. Gateway kiểm tra quyền rồi gọi Course Service trên ECS Fargate. Course đọc dữ liệu ở PostgreSQL. Hạ tầng dev được khai báo bằng OpenTofu. Khi có bản phát hành, GitHub Actions đẩy image lên ECR rồi yêu cầu ECS triển khai.
>
> Phần em phụ trách là **[phần việc thật]**. Em đã **[thay đổi gì và vì sao]**. Em dùng **[log, test hoặc kết quả thật]** để kiểm tra thay đổi.”

<a id="phan-viec"></a>
### Phần việc cá nhân

Điền bốn ý trước buổi phỏng vấn. **Phạm vi mình phụ trách → thay đổi đã thực hiện → bằng chứng đã xem hoặc tạo → kết quả có thể xác nhận.** Bằng chứng có thể là commit, PR, log đã che dữ liệu, kết quả kiểm thử local hoặc một tài liệu có ghi phạm vi đóng góp. Khi nói về phần của nhóm, nêu rõ vai trò phối hợp hoặc phần mình đã khảo sát.

### Mẫu nội dung CV có điều kiện

Chỉ dùng bullet tương ứng nếu bạn thực sự làm và có thể giải thích/demo:

- “Đóng gói ứng dụng React/Spring Boot/FastAPI bằng Docker, tìm hiểu triển khai các thành phần trên ECS Fargate qua ALB và private subnets.”
- “Xây dựng hoặc điều chỉnh module OpenTofu cho [module thực sự phụ trách], quản lý thay đổi hạ tầng bằng plan/review và remote state.”
- “Thiết lập hoặc cải tiến pipeline GitHub Actions cho [luồng thực sự làm], tích hợp ECR/ECS và xác thực AWS qua OIDC.”
- “Phân tích CloudWatch logs, health checks và quyền IAM để chẩn đoán [sự cố thật], xác minh bằng [bằng chứng thật].”

Nếu chưa tự triển khai AWS, viết “phân tích kiến trúc/IaC, thực hành container hóa và kiểm thử local” thay vì “vận hành production”. Không thêm tỷ lệ tiết kiệm, uptime hoặc lượng người dùng chỉ để CV ấn tượng.

<a id="so-do-phong-van"></a>
## 2. Kiến trúc và triển khai qua ba sơ đồ

Ghi nhớ bốn tên theo việc chúng làm. **ALB** nhận request và chọn đường đi. **ECS/Fargate** chạy container. **ECR** lưu image, tức bản đóng gói dùng để tạo container. **IAM role** quy định ai có quyền gọi AWS và gọi được API nào.

<a id="hinh-request"></a>
### 2.1. Request từ trình duyệt tới dữ liệu

![Đường request SageLMS. ALB tách nhánh web Nginx và API Gateway. Gateway gọi Course qua Service Connect, kiểm tra rate limit bằng Redis, còn Course đọc RDS.](../images/interview-guide/request-flow.png)

1. **Mở trang.** Trình duyệt tải giao diện React từ Web Nginx qua ALB.
2. **Lấy danh sách khóa học.** Trình duyệt gọi `GET /api/v1/courses`. Rule `/api/*` của ALB chuyển request đến Gateway. Gateway dùng JWT để nhận diện, áp quy tắc truy cập và gọi Course qua Service Connect.
3. **Đọc dữ liệu.** Course truy vấn PostgreSQL trong private data subnets. Redis phục vụ một việc khác trong luồng này. Gateway dùng Redis để giới hạn số request.

**Tự kiểm tra.** Trang mở được nhưng danh sách khóa học trống hoặc lỗi. Trên hình, hãy chỉ nhánh cần xem và hai thành phần có thể kiểm tra đầu tiên. [Luyện với Mock 1](#mock-deploy)

**Mở rộng.** [Xem hình các backend và đường dữ liệu](#mermaid-request).

<a id="hinh-iam"></a>
### 2.2. Phân biệt ba vai trò IAM

![Ba vai trò IAM. GitHub Actions dùng deploy role, ECS dùng execution role khi chuẩn bị task và Content Service dùng task role để gọi S3 và KMS.](../images/interview-guide/iam-roles.png)

Câu hỏi để chọn đúng role là **“Ai đang gọi AWS, và gọi để làm gì?”** Khi ECS báo lỗi lấy secret lúc khởi tạo, bắt đầu từ **execution role** và secret reference. Khi app Content đã nhận request nhưng SDK báo `AccessDenied`, kiểm tra **task role**, bucket và KMS key. [Mock task startup](#mock-ecs-startup) · [Mock upload S3](#mock-s3)

**Mở rộng.** [Xem hình task lấy image và secret, AI gọi Gemini](#mermaid-egress).

<a id="hinh-cd"></a>
### 2.3. Từ PR đến ECS và kiểm tra sau triển khai

![Sáu bước phát hành. Mở PR, merge main, build và scan, push ECR, rollout ECS, rồi xác minh digest, target health và API nghiệp vụ.](../images/interview-guide/release-flow.png)

Sau deploy, trả lời ba câu theo thứ tự:

1. **Bản nào đang chạy?** Đối chiếu image digest, mã định danh nội dung của image trên task đang chạy.
2. **ALB gửi được traffic tới task không?** Xem target health của đúng nhóm web hoặc Gateway.
3. **User đã dùng được tính năng chưa?** Gọi lại đúng API nghiệp vụ, chẳng hạn tải danh sách khóa học với tài khoản thử nghiệm.

**Tự kiểm tra.** ECS đã báo ổn định. Ní cần thêm tín hiệu nào trước khi báo với PM rằng người dùng đã mở được khóa học? [Luyện với Mock 1](#mock-deploy)

**Mở rộng.** [Xem hình kích hoạt CD, OIDC và hậu kiểm](#mermaid-cd).

Nếu được hỏi thêm về GCP hoặc Kubernetes, dùng tài liệu cloud foundation làm ví dụ lịch sử. Runtime AWS của nhánh hiện tại được mô tả bằng ECS/Fargate. [Bằng chứng GCP/GKE](evidence/devsecops-cloud-foundation-evidence.md#L20) · [Kế hoạch chuyển AWS](plans/README_AWS_MIGRATION_PLAN.md)

<a id="mock-troubleshoot"></a>
## 3. Tám bài mock xử lý sự cố

Các đề và dữ kiện là giả lập từ source SageLMS. Đọc đề, nói thử trong 60–90 giây rồi mở đáp án. Nếu luyện theo cặp, nhờ người hỏi giữ phần dữ kiện cho đến khi ní yêu cầu đúng log hoặc metric.

**Khung trả lời.** “Em xác định ai hoặc chức năng nào bị ảnh hưởng. Em xem **[tín hiệu]** trước. Nếu thấy **[kết quả A]**, em kiểm tra **[lớp A]**. Nếu thấy **[kết quả B]**, em chuyển sang **[lớp B]**. Sau khi xử lý, em kiểm tra phục hồi bằng **[request cụ thể]**.” Dùng [lệnh chẩn đoán ở mục C.3](#lenh-chan-doan-aws) hoặc console tương ứng khi cần mô tả thao tác.

<a id="chontinhhuong"></a>
### Chọn bài theo triệu chứng

| Triệu chứng | Nơi xem trước |
| --- | --- |
| [Web lên, API trả 503 sau deploy](#mock-deploy) | Gateway target group và ECS events |
| [Task dừng trước khi ghi log app](#mock-ecs-startup) | ECS stopped reason và container reason |
| [Login được, trang hồ sơ trả 403](#mock-auth-403) | Gateway hay Auth là lớp trả `403` |
| [Tải PDF cũ được, upload mới bị từ chối](#mock-s3) | Log SDK của Content Service |
| [Course timeout khi nối RDS](#mock-rds) | Kết nối TCP từ mạng của đúng task |
| [Có 5xx nhưng không có email cảnh báo](#mock-cloudwatch) | Metric và datapoint trong đúng thời điểm |
| [Redis PONG nhưng API trên Compose lỗi](#mock-redis) | Địa chỉ Redis trong log phía Gateway |
| [Chỉ AI Tutor trả 502](#mock-ai) | Mã lỗi ngữ cảnh nội bộ hoặc Gemini |

<a id="mock-deploy"></a>
### Mock 1. Pipeline xanh nhưng trang khóa học trả 503 sau deploy

**Người phỏng vấn hỏi.** Trang chủ và `/healthz` trả `200`. Sau release, người dùng mở danh sách khóa học thì nhận `503`. Em kiểm tra gì trong năm phút đầu? Nếu cần rollback thì em tìm lại bản chạy tốt bằng cách nào?

<details>
<summary>Dữ kiện và cách trả lời</summary>

**Dữ kiện được cung cấp.** ALB access log có `elb_status_code=503`, `target_status_code=-`. Target group Gateway hiện không có target đăng ký, còn target group web healthy. Workflow đã chạy xong bước `services-stable` trước khi user báo lỗi. Chưa có kết quả smoke cho API khóa học.

![Cây chẩn đoán API 503. Nếu log ALB chưa có phản hồi của target, xem target group và ECS events. Nếu target đã trả lỗi, xem log Gateway, route và backend. Cuối cùng xác nhận bằng digest, target health và API khóa học.](../images/interview-guide/troubleshoot-503.png)

**Cách đọc hình.** Nếu access log ALB được bật, so `elb_status_code` và `target_status_code`. Với dữ kiện trên, bắt đầu ở nhánh trái. Xem vì sao ECS chưa đăng ký target bằng service events, port đăng ký và stopped reason. Nếu target đã trả lỗi, đi nhánh phải và lần qua Gateway tới Course. Khi access log chưa có, bắt đầu bằng target health, ECS events và log Gateway trong cùng thời điểm.

**Trả lời mẫu.** “Em tách web và API vì ALB dùng hai target group. Với `503` từ ALB và chưa có target Gateway đăng ký, em xem deployment events và stopped reason để xác định vì sao task chưa sẵn sàng. Nếu cần rollback, em lấy digest của bản đã chạy tốt và kiểm tra tương thích migration trước. Khi task mới đã healthy, em đối chiếu digest và gọi lại API khóa học từ đường user đi.”

**Hỏi tiếp.** Quay về task definition cũ có chắc quay về image cũ? Cả revision cũ và mới có thể dùng `:latest`. Xác minh digest đã biết tốt và artifact còn trong ECR. `force-new-deployment` có thể lấy bản hiện tại của cùng tag. Lấy `imageDigest` trên task chạy để đối chiếu. Một smoke test phù hợp sẽ báo lỗi khi API nghiệp vụ thất bại, kể cả web còn khỏe.

[ALB][R13] · [CD][R24] · [Hậu kiểm][R28] · [AWS ALB access logs](https://docs.aws.amazon.com/elasticloadbalancing/latest/application/load-balancer-access-logs.html) · [AWS ECS UpdateService](https://docs.aws.amazon.com/AmazonECS/latest/APIReference/API_UpdateService.html) · [AWS CLI describe-tasks](https://docs.aws.amazon.com/cli/latest/reference/ecs/describe-tasks.html)

</details>

<a id="mock-ecs-startup"></a>
### Mock 2. ECS task dừng trước khi có log ứng dụng

**Người phỏng vấn hỏi.** ECS tạo task mới liên tục nhưng task dừng sau vài giây. CloudWatch chưa có log của app. Em phân biệt lỗi IAM, network và code bằng tín hiệu nào?

<details>
<summary>Dữ kiện và cách trả lời</summary>

**Dữ kiện được cung cấp.** ECS báo `ResourceInitializationError` kèm `AccessDeniedException` khi lấy Secrets Manager secret. Lỗi xuất hiện ở task definition mới.

**Trả lời mẫu.** “Em xem ECS service events và task đã dừng để lấy stopped reason, container reason và revision. Với `AccessDenied` khi lấy secret lúc khởi động, em kiểm tra execution role của revision mới, secret ARN/key được tham chiếu, quyền đọc, và quyền KMS nếu dùng key riêng. Nếu lỗi lại là timeout khi lấy secret hay kéo image, em kiểm tra DNS/private DNS, SG endpoint và đường đi phù hợp. Với lỗi pull image, em kiểm tra ECR repository, tag/digest, execution role và đường ECR/S3. Nếu container đã start rồi exit, em chuyển sang log ứng dụng, exit code và migration. Sau thay đổi, em xem task mới có chạy ổn định, ghi log và phục vụ request hay chưa.”

**Hỏi tiếp.** Vì sao quyền GitHub Actions deploy thành công vẫn có thể gặp lỗi này? GitHub assume role để thao tác triển khai. ECS dùng execution role để chuẩn bị task. SDK trong ứng dụng dùng task role cho các cuộc gọi AWS khi app đã chạy.

[ECS module][R14] · [IAM][R12] · [VPC endpoints][R11c] · [AWS ECS IAM roles](https://docs.aws.amazon.com/AmazonECS/latest/developerguide/ecs-iam-role-overview.html)

</details>

<a id="mock-auth-403"></a>
### Mock 3. Login thành công nhưng `/api/v1/auth/me` trả 403

**Người phỏng vấn hỏi.** Login trả token. Dùng cùng token, danh sách khóa học gọi được nhưng trang hồ sơ lỗi `403`. Em phân biệt role người dùng, lỗi JWT và cấu hình giữa các service như thế nào?

<details>
<summary>Dữ kiện và cách trả lời</summary>

**Dữ kiện được cung cấp.** Request vào đúng route Auth. Log cho thấy Auth từ chối ở `GatewayOnlyFilter`. IaC khai báo `GATEWAY_SHARED_SECRET` cho Gateway, còn task Auth ở `1670e0a` khai báo DB credentials và `JWT_SECRET` trong khối `secrets`.

**Trả lời mẫu.** “Em so một request thành công và một request lỗi với cùng account test. Dùng thời điểm hoặc correlation ID nếu log có ghi để xác định lớp trả `403`. Với tín hiệu lỗi ở Auth filter, em so secret reference và tên property giữa Gateway và Auth, đồng thời xem revision đang chạy sau deploy hoặc rotation. Em đề xuất đồng bộ cấu hình của hai bên qua IaC. Em chạy lại login và `/auth/me` với account hợp lệ, rồi thử một request thiếu xác thực và một thao tác cần quyền cao hơn để xác nhận các ranh giới vẫn hoạt động.”

**Hỏi tiếp.** Nếu chỉ một khóa học trả `403` thì sao? Đối chiếu ownership hoặc enrollment ở service nghiệp vụ. Một token hợp lệ có thể được cấp cho người không có quyền trên tài nguyên đó.

[Gateway routes][R02] · [Auth filter](../services/auth-service/src/main/java/dev/sagelms/auth/config/GatewayOnlyFilter.java) · [AWS dev][R10]

</details>

<a id="mock-s3"></a>
### Mock 4. Xem PDF cũ được nhưng upload PDF mới báo AccessDenied

**Người phỏng vấn hỏi.** Giảng viên vẫn tải được PDF cũ. `POST /api/v1/content/files` lỗi sau khi đổi cấu hình lưu trữ. Em tìm action và role bị từ chối ở đâu?

<details>
<summary>Dữ kiện và cách trả lời</summary>

**Dữ kiện được cung cấp.** Content Service đã nhận request, log SDK ghi lỗi khi gọi `PutObject`. Storage provider là S3 và upload dùng SSE-KMS. API có thể trả lỗi chung vì adapter bọc exception của SDK.

**Trả lời mẫu.** “Em dùng log Content Service và request ID AWS nếu có để xác định thao tác thất bại. Em đối chiếu task role của Content, object ARN theo bucket/prefix, quyền `s3:PutObject`, rồi kiểm tra KMS key thực sự dùng và quyền `kms:GenerateDataKey` cho upload SSE-KMS. Em so IAM policy với bucket policy và key policy để tìm lớp deny. Tải file cũ chỉ xác nhận đường đọc file đó. Sau thay đổi đúng phạm vi, em upload một PDF thử được phép, mở lại qua endpoint tải file và kiểm tra metadata encryption trong môi trường kiểm thử.”

**Hỏi tiếp.** Vì sao thêm quyền vào execution role không giúp? Lệnh SDK gọi S3 chạy trong process Content, dùng task role. Nếu request chưa đến service thì quay lại role người dùng, route, kích thước file hoặc gateway logs trước khi phân tích IAM.

[Content file API](../services/content-service/src/main/java/dev/sagelms/content/api/ContentFileController.java) · [S3 adapter](../services/content-service/src/main/java/dev/sagelms/content/service/S3FileStorageService.java) · [Content IAM][R12]

</details>

<a id="mock-rds"></a>
### Mock 5. Course timeout khi kết nối RDS sau thay đổi hạ tầng

**Người phỏng vấn hỏi.** Course lỗi `connect timed out` sau một lần cập nhật IaC. RDS hiển thị `available`. Auth vẫn login được. Em sẽ xác nhận vấn đề nằm ở đâu?

<details>
<summary>Dữ kiện và cách trả lời</summary>

**Dữ kiện được cung cấp.** Task Course mới có SG khác task Auth đang chạy. Endpoint cấu hình resolve được từ mạng ứng dụng, nhưng TCP `5432` từ task Course timeout. RDS chỉ cho phép ingress từ SG ứng dụng được chỉ định.

**Trả lời mẫu.** “Em xác minh `DB_HOST` và `DB_PORT`, source SG thực tế của task bị lỗi, rồi đối chiếu rule ingress RDS và egress task. Em thử kết nối từ đúng network context của workload bằng công cụ môi trường cho phép. Auth vẫn login giúp thu hẹp phạm vi, còn `available` chỉ là trạng thái DB. Nếu TCP kết nối được nhưng PostgreSQL trả `password authentication failed`, em chuyển sang DB user/secret reference/TLS. Nếu DB báo `relation does not exist` hoặc Flyway fail, em xem schema, migration history và startup log. Sau khi sửa đúng lớp, em xác nhận Course phục vụ một request đọc DB và kiểm tra lỗi connection qua một khoảng quan sát.”

**Hỏi tiếp.** Nếu lỗi chỉ xuất hiện khi tải cao thì sao? So latency truy vấn, số kết nối DB, thời gian chờ pool và tài nguyên RDS trước khi tăng replica. Tăng replica có thể tăng tổng số kết nối tới DB.

[SG][R11b] · [RDS][R19] · [Course][R07]

</details>

<a id="mock-cloudwatch"></a>
### Mock 6. Người dùng thấy 5xx nhưng CloudWatch không gửi mail

**Người phỏng vấn hỏi.** Người dùng báo nhiều lỗi `5xx`. Dashboard có request nhưng alarm vẫn `OK` và không có email SNS. Em kiểm tra theo thứ tự nào?

<details>
<summary>Dữ kiện và cách trả lời</summary>

**Dữ kiện được cung cấp.** Alarm target 5xx thiếu datapoint. Dimension `LoadBalancer` trong alarm dùng full ARN. Alarm có `treat_missing_data = "notBreaching"`.

**Trả lời mẫu.** “Em xác định 5xx do ALB hay target tạo ra rồi tìm đúng metric `HTTPCode_ELB_5XX_Count` hoặc `HTTPCode_Target_5XX_Count`. Em kiểm tra namespace, dimension và dữ liệu theo đúng thời điểm. Với ALB, dimension dùng phần `app/...` của ARN. Với target group, dùng phần `targetgroup/...` khi metric cần dimension đó. Trong IaC SageLMS có chỗ truyền full ARN vào đầu vào mang tên suffix. Em xác minh alarm có datapoint trước khi đọc ngưỡng, period, evaluation và missing data. Khi alarm đã chuyển trạng thái mà email vẫn mất, em kiểm tra alarm history, SNS action và trạng thái xác nhận subscription.”

**Hỏi tiếp.** Em chứng minh phần cảnh báo đã hoạt động ra sao? Kiểm chứng riêng việc metric có datapoint và alarm đổi trạng thái, sau đó xác nhận người nhận nhận được thông báo qua phép thử được phép. Xác nhận API phục hồi qua request nghiệp vụ và số liệu lỗi. Alarm `OK` với dữ liệu thiếu chưa đủ cho kết luận phục hồi.

[AWS dev][R10] · [CloudWatch/SNS module][R26] · [AWS ALB CloudWatch metrics](https://docs.aws.amazon.com/elasticloadbalancing/latest/application/load-balancer-cloudwatch-metrics.html)

</details>

<a id="mock-redis"></a>
### Mock 7. Redis trả PONG nhưng API trên Docker Compose vẫn lỗi

**Người phỏng vấn hỏi.** Login và trang web vẫn lên. Redis container healthy. Khi gọi API khóa học với token thì nhận `500`. Em kiểm tra Redis từ đâu?

<details>
<summary>Dữ kiện và cách trả lời</summary>

**Dữ kiện được cung cấp.** `redis-cli ping` chạy trong chính container Redis trả `PONG`. Log Gateway ghi lỗi kết nối tới `localhost:6379`. Compose khai báo service `redis` nhưng chưa truyền `REDIS_HOST` vào Gateway/Auth.

**Trả lời mẫu.** “Em kiểm tra từ phía Gateway, vì Redis tự ping chỉ kiểm tra được tiến trình Redis. `localhost` trong Gateway trỏ về Gateway. Trong cùng Compose network, cấu hình client nên trỏ theo tên service `redis`. Login được vì route login được miễn rate limit, còn các route khác có thể cần Redis. Em đối chiếu env của đúng service, DNS tên `redis` và kết nối TCP từ cùng network. Em xác nhận bằng một request khóa học có token và dùng tài khoản test để kiểm tra `429` khi vượt ngưỡng trong lab. Trên ECS em kiểm tra ElastiCache endpoint và SG của task thực tế.”

**Hỏi tiếp.** Có chứng minh logout đã thu hồi JWT không? Bài test rate limit kiểm tra đường đọc/ghi counter. Luồng logout cần xác nhận UI có gọi backend, Auth ghi dấu thu hồi và Gateway từ chối token cũ sau logout.

**Lệnh để luyện trên Compose đang chạy.** Xem `PONG` trong Redis, rồi tìm địa chỉ lỗi trong log Gateway.

```powershell
docker compose -f infra/docker/docker-compose.yml exec redis redis-cli ping
docker compose -f infra/docker/docker-compose.yml --profile app logs --tail 100 gateway
```

[Docker Compose](../infra/docker/docker-compose.yml#L70) · [Gateway config][R02] · [Rate limit filter](../services/gateway/src/main/java/dev/sagelms/gateway/filters/RateLimitFilter.java) · [AWS dev][R10]

</details>

<a id="mock-ai"></a>
### Mock 8. Chỉ AI Tutor trả 502, các chức năng LMS vẫn dùng được

**Người phỏng vấn hỏi.** Health check chạy, người dùng vẫn xem khóa học và mở lịch sử chat, nhưng gửi câu hỏi có ngữ cảnh khóa học thì nhận `502`. Em phân biệt lỗi Service Connect và lỗi gọi Gemini như thế nào?

<details>
<summary>Dữ kiện và cách trả lời</summary>

**Dữ kiện được cung cấp.** Response hoặc log AI có mã `LEARNING_CONTEXT_REQUEST_FAILED`. Chat không gắn khóa học vẫn chạy.

**Trả lời mẫu.** “Em dùng lỗi chi tiết và hai request để thu hẹp phạm vi. Với `LEARNING_CONTEXT_REQUEST_FAILED`, em xem service nào AI gọi lấy ngữ cảnh, Service Connect alias/port, timeout và log phía service đó. Nếu response là `LEARNING_CONTEXT_FORBIDDEN`, em kiểm tra quyền dữ liệu và internal secret reference. Nếu mã là `GEMINI_REQUEST_FAILED`, em kiểm tra API key reference, DNS/HTTPS egress qua NAT và phản hồi/quota của nhà cung cấp. Em kiểm tra lại chat có ngữ cảnh và mở lịch sử để xác nhận câu trả lời thực sự được lưu.”

**Hỏi tiếp.** `/health` trả `200` nói được gì? Endpoint xác nhận FastAPI đáp ứng request đó. Kiểm thử chat có ngữ cảnh mới đi qua đủ HTTP nội bộ, Gemini và lưu hội thoại.

[AI handler][R17] · [Learning context][R17c] · [Service Connect][R30] · [VPC routes][R11a]

</details>

<a id="star"></a>
## 4. Ba câu chuyện STAR từ lịch sử dự án

Chọn câu chuyện có phần việc cá nhân xác nhận được. Dùng **Situation** để nêu triệu chứng, **Task** để nêu trách nhiệm của mình, **Action** để kể quyết định và bước kiểm tra, **Result** để đưa bằng chứng. Nếu chỉ đọc nhật ký, mở đầu bằng “Nhật ký dự án ghi nhận…” và mô tả cách bạn sẽ xử lý.

### 4.1. Web chạy nhưng target unhealthy vì lệch cổng

- **Situation.** Nhật ký AWS ghi web task ở trạng thái `RUNNING` trong khi ALB báo target unhealthy và người dùng nhận lỗi `502`.
- **Task.** Khoanh vùng đường ALB → ECS web. Điền việc mình thực sự phụ trách như kiểm tra health, đối chiếu cấu hình hoặc cập nhật IaC.
- **Action.** Đối chiếu `listen 8080` trong Nginx, `container_port` ở ECS và **port của target được đăng ký**. Commit `56a6c15` đổi cổng ECS web từ 80 sang 8080. Health check web dùng `/healthz` trên `traffic-port`.
- **Result.** Nhật ký ghi target trở lại healthy. Khi kể kết quả cá nhân, dùng lần kiểm tra và bằng chứng mình có, chẳng hạn target health kèm một request tải trang thành công.

**Hỏi xoáy.** “Nếu target group mặc định hiện cổng 80 thì sao?” Xem `Target.Port` trong target health để biết đích được đăng ký, rồi đối chiếu trực tiếp với process lắng nghe. [Nginx](../apps/web/nginx.conf#L2) · [ECS module][R14] · [ALB][R13] · [AWS dev][R10]

### 4.2. Gateway khởi động được nhưng health check nhận 401

- **Situation.** Nhật ký ghi app đã khởi động, còn ALB nhận `401` ở `/api/v1/actuator/health`.
- **Task.** Khôi phục health check nội bộ của Gateway. Điền phần mình thực sự đã kiểm tra hoặc thay đổi.
- **Action.** So health-check path với Spring Security allowlist và matcher. Commit `56a6c15` đổi path tới `/actuator/health`, là endpoint được cho phép trong Gateway. Sau đó kiểm tra riêng API nghiệp vụ theo đường public.
- **Result.** Nhật ký ghi target chuyển healthy. Để chứng minh tác động đến user, cần thêm request xác thực đi qua ALB tới một backend và kết quả dự kiến cho request thiếu token.

**Hỏi xoáy.** “Vì sao không cho matcher chấp nhận 401?” `401` thể hiện probe chưa đi được đến endpoint sức khỏe cần kiểm tra. Sửa path hoặc quyền truy cập đúng endpoint để ALB nhận `200` khi health check đạt. [ALB][R13] · [Gateway security][R32] · [Hậu kiểm][R28]

### 4.3. Seeder kết nối được RDS nhưng lỗi `gen_salt`

- **Situation.** Nhật ký ghi tác vụ Fargate chạy seed một lần trong mạng ứng dụng, kết nối được RDS private rồi dừng với lỗi PostgreSQL không tìm thấy `gen_salt`.
- **Task.** Nạp dữ liệu demo qua đường kết nối nội bộ và xác định lỗi SQL. Điền phần mình thực sự tham gia như đọc log, sửa seed hoặc chạy verify.
- **Action.** Dùng lỗi hàm để khoanh vùng extension/schema. Kiểm tra `pgcrypto` nằm ở schema nào và `search_path` của session. Commit `5fe88fe` điều chỉnh vị trí extension và `search_path` của script seed/verify.
- **Result.** Nhật ký ghi lần chạy lại thành công. Dùng exit code của seeder, kết quả verify SQL và thử truy cập dữ liệu theo vai trò nếu có bằng chứng từ lần mình thực hiện.

**Hỏi xoáy.** “Vì sao ưu tiên kiểm tra schema trước security group?” PostgreSQL đã trả lỗi về hàm trong SQL. Tín hiệu đó cho biết phiên đã tới được DB, nên bước tiếp theo là xem extension và schema. [Seed](../infra/database/seed-core-dev.sql) · [Verify](../infra/database/verify-core-dev.sql) · [RDS][R19]

Nguồn lịch sử có thể mở bằng Git từ root repo.

```powershell
git show 'aa0678d:docs/aws/ENGINEERING_CHRONICLE_LESSONS_LEARNED.md'
git show 'aa0678d:docs/aws/DATABASE_SEED_CHRONICLE_AND_GUIDE.md'
git show --stat 56a6c15
git show --stat 5fe88fe
```

<a id="cau-uu-tien"></a>
## 5. Hai mươi lăm câu ưu tiên và hai buổi phỏng vấn thử

Dùng câu trả lời ngắn để mở đầu. Tập trả lời thêm câu đào sâu bằng một tín hiệu, file hoặc quyết định cụ thể. Liên kết ở số câu dẫn tới phiên bản chi tiết trong phụ lục.

### Kiến trúc ứng dụng

- **Em giới thiệu SageLMS thế nào?** Nói bài toán học tập, đường request từ ALB tới backend và một quyết định Cloud/DevOps có bằng chứng từ phần mình làm. Kết thúc bằng cách đã kiểm tra thay đổi đó.
  **Hỏi sâu.** Phần nào của dự án do em trực tiếp phụ trách? [Câu 01](#cau-01) · [Pitch](#cv)
- **Vì sao có chín đơn vị triển khai?** IaC có web, Gateway và bảy backend. Progress có task definition và schema, còn route nghiệp vụ đang được comment. Khi mô tả hệ thống, em phân biệt đơn vị triển khai với API đang được nối route.
  **Hỏi sâu.** Web và Gateway cùng cổng 8080 có xung đột không? [Câu 03](#cau-03) · [AWS dev][R10]
- **ALB và Gateway có vai trò gì?** ALB nhận traffic và chọn target group dựa trên path. Gateway xác thực JWT, áp quy tắc theo route và gọi backend qua Service Connect.
  **Hỏi sâu.** Web tải được nhưng API lỗi thì xem target group nào? [Câu 06](#cau-06) · [ALB][R13] · [Gateway][R02]
- **Phạm vi AI Tutor và Progress đến đâu?** AI Tutor gọi các API nội bộ để lấy ngữ cảnh và gửi prompt tới Gemini. Progress hiện có khung và migration. Em mô tả tình trạng tính năng theo code, route và kết quả kiểm thử của từng luồng.
  **Hỏi sâu.** Có bằng chứng vector retrieval hoặc worker đang chạy ở đâu? [Câu 08](#cau-08) · [AI][R17] · [Gateway routes][R02]

### AWS, mạng và IAM

- **Public, private app và private data subnet khác nhau ra sao?** ALB nằm public. ECS task không có public IP và dùng đường ra AWS endpoints hoặc NAT theo đích. RDS và Redis nằm ở data subnets, với ingress được kiểm soát bằng SG.
  **Hỏi sâu.** Một task private lấy image từ ECR bằng đường nào? [Câu 23](#cau-23) · [VPC][R11a] · [ECS][R14]
- **Vì sao có VPC endpoints mà vẫn dùng NAT?** Endpoints phục vụ các AWS service đã cấu hình, như ECR, Secrets Manager và S3. Gemini là endpoint bên ngoài VPC nên dùng đường ra NAT trong thiết kế này.
  **Hỏi sâu.** Nếu bỏ NAT, chức năng nào có thể bị ảnh hưởng? [Câu 35](#cau-35) · [Endpoints][R11c] · [VPC][R11a]
- **Security group nối ALB, ECS và RDS thế nào?** ALB chuyển traffic đến web/Gateway, ECS nhận từ SG của ALB. RDS chỉ cho phép nguồn SG ứng dụng tới 5432 theo cấu hình. Khi timeout, em xem SG thực sự gắn vào task rồi so ingress và egress.
  **Hỏi sâu.** RDS available nhưng chỉ Course timeout thì kiểm tra gì? [Câu 27](#cau-27) · [Security groups][R11b] · [Mock RDS](#mock-rds)
- **GitHub role, execution role và task role khác nhau thế nào?** GitHub dùng OIDC để nhận quyền deploy. ECS dùng execution role để kéo image, ghi log và inject secret lúc khởi tạo. Code Content dùng task role để gọi S3 và KMS.
  **Hỏi sâu.** Lỗi lấy secret lúc task start thuộc role nào? [Câu 39](#cau-39) · [IAM][R12] · [Mock task startup](#mock-ecs-startup)
- **Đổi secret rồi task có tự nhận giá trị mới không?** Với secret inject vào biến môi trường lúc start, task đã chạy giữ giá trị được nạp lúc khởi tạo. Em phối hợp rollout các bên cần cùng giá trị, rồi kiểm thử lại caller/callee bằng một request hợp lệ.
  **Hỏi sâu.** Kiểm tra secret reference và revision mà giữ kín giá trị bằng cách nào? [Câu 42](#cau-42) · [ECS][R14] · [Secrets Manager][R22]
- **VPC hai AZ đã đủ HA chưa?** RDS dev đang Single-AZ, NAT có một và đa số service bắt đầu với một task. Em đánh giá theo đường request, egress và dữ liệu, sau đó chọn thay đổi dựa vào mục tiêu chịu lỗi và thời gian khôi phục.
  **Hỏi sâu.** Multi-AZ khác read replica ở mục tiêu nào? [Câu 69](#cau-69) · [AWS dev][R10] · [RDS][R19]

### Docker, OpenTofu và CI/CD

- **Multi-stage Docker build giúp gì?** Build stage chứa toolchain để tạo bundle hoặc JAR. Runtime stage chỉ mang artifact và runtime cần thiết. CD build artifact rồi push lên ECR để task chạy.
  **Hỏi sâu.** Nếu đổi biến Vite sau lúc build thì bundle có tự đổi không? [Câu 49](#cau-49) · [Web Dockerfile](../apps/web/Dockerfile) · [Gateway Dockerfile](../services/gateway/Dockerfile)
- **Dockerfile EXPOSE có mở cổng cho user không?** EXPOSE mô tả cổng dự kiến. Em cần kiểm tra cổng Nginx thực sự listen, port mapping của task, target đã đăng ký và rule SG để biết request có đi tới được hay không.
  **Hỏi sâu.** Target group hiển thị port mặc định 80 thì xem actual port ở đâu? [Câu 51](#cau-51) · [STAR lệch cổng](#star) · [ECS module][R14]
- **OpenTofu state, locking và drift là gì?** State ánh xạ tài nguyên khai báo với tài nguyên thật. Repo dùng S3 remote state và DynamoDB lock để phối hợp thao tác state. Drift xảy ra khi tài nguyên đổi ngoài IaC. Em xem diff trong plan trước khi quyết định cập nhật code hoặc khôi phục cấu hình.
  **Hỏi sâu.** Nếu ai đó đổi desired count thủ công thì IaC hiện xử lý thế nào? [Câu 80](#cau-80) · [Backend](../infra/aws/opentofu/envs/dev/backend.tf) · [ECS lifecycle][R14]
- **PR SageLMS kiểm tra gì và bước nào chặn merge?** PR workflow chọn job theo path, chạy test/lint/build và các scan khai báo. Em xem điều kiện, kết quả job tổng hợp và cấu hình branch protection để biết bước nào thực sự là required check. Trivy trong AWS CD có cấu hình advisory.
  **Hỏi sâu.** Cùng là Trivy, vì sao PR và CD có thể cho kết quả gate khác nhau? [Câu 84](#cau-84) · [PR CI][R23] · [AWS CD][R24]
- **Từ merge main đến ECS diễn ra thế nào?** Workflow chọn service thay đổi. Khi có role, job dùng OIDC, build image, push tag SHA và latest vào ECR rồi force deploy và đợi ECS ổn định. Để xác minh release, em đối chiếu digest đang chạy và gọi API nghiệp vụ.
  **Hỏi sâu.** Nếu thiếu cấu hình deploy role thì phải xem bước nào có thực sự chạy? [Câu 86](#cau-86) · [AWS CD][R24] · [Sơ đồ CD](#so-do-phong-van)
- **Rollback bản lỗi thế nào khi dùng latest?** Em lấy digest của artifact đã biết tốt và kiểm tra tương thích migration/config. Dùng quy trình phục hồi của đội rồi xác minh digest trên task, target health và luồng lỗi ban đầu. Task revision cũ vẫn có thể trỏ cùng tag latest.
  **Hỏi sâu.** Schema đã thay đổi thì khi nào rollback app có rủi ro? [Câu 88](#cau-88) · [AWS CD][R24] · [Mock deploy](#mock-deploy)

### Vận hành và chẩn đoán

- **Web chạy nhưng API trả 502/503 thì xem gì trước?** Tách target group web và Gateway. Dùng target health và, nếu có, ALB log để xác định mã lỗi đến từ ALB hay target. Nếu Gateway healthy và nó sinh lỗi, em kiểm tra route, Service Connect và backend được gọi.
  **Hỏi sâu.** Em kiểm tra gì nếu target group Gateway không có target đăng ký? [Câu 112](#cau-112) · [Mock deploy](#mock-deploy)
- **ECS task dừng trước khi có log app thì làm gì?** Mở ECS events và stopped task, xem stopped reason, revision và exit code. Sau đó phân nhánh ECR, secret, network hoặc app startup dựa theo lỗi cụ thể.
  **Hỏi sâu.** AccessDenied khi lấy secret khác timeout khi kéo image thế nào? [Câu 114](#cau-114) · [Mock task startup](#mock-ecs-startup)
- **Course không kết nối RDS thì khoanh vùng sao?** Xác định endpoint, DNS và TCP 5432 từ đúng mạng task. Timeout dẫn tới kiểm tra đường kết nối và SG. Nếu PostgreSQL trả lỗi auth hoặc schema, em xem DB user, secret, Flyway và schema tương ứng.
  **Hỏi sâu.** RDS available có chứng minh task kết nối được không? [Câu 115](#cau-115) · [Mock RDS](#mock-rds)
- **Upload PDF lỗi AccessDenied thì xem IAM nào?** Nếu Content đã nhận request và SDK báo denied, em tìm action, resource và principal thực tế. Với upload SSE-KMS, kiểm tra task role của Content, quyền S3 và KMS key policy. Thử upload rồi đọc lại theo API sau khi sửa.
  **Hỏi sâu.** Tải file cũ được có chứng minh quyền upload không? [Câu 117](#cau-117) · [Mock upload S3](#mock-s3)
- **Có 5xx nhưng alarm im lặng thì kiểm tra gì?** Xác định lỗi do ALB hay target, chọn đúng metric và dimension, rồi xem datapoint, ngưỡng và missing data. Nếu alarm đã chuyển trạng thái, em kiểm tra SNS action và subscription.
  **Hỏi sâu.** Alarm OK khi thiếu datapoint nói được gì? [Câu 92](#cau-92) · [Mock CloudWatch](#mock-cloudwatch)
- **Redis healthy nhưng Gateway lỗi trong Compose thì sao?** Em đọc log từ phía Gateway. Nếu app gọi localhost, em xác nhận tên service redis và kết nối từ mạng container. Trên AWS em kiểm tra Redis endpoint thực tế được inject vào task. Phép thử cuối gọi một API có dùng rate limiter.
  **Hỏi sâu.** Vì sao login vẫn chạy khi API khóa học lỗi? [Câu 119](#cau-119) · [Mock Redis](#mock-redis)

### Đóng góp và giao tiếp

- **Em phụ trách phần nào?** Điền phạm vi, việc đã làm, một quyết định và cách kiểm chứng. Ví dụ “Em phụ trách [module], em thay đổi [file], em xác nhận bằng [kết quả thật].”
  **Hỏi sâu.** Trong thay đổi đó em tự quyết định gì? [Câu 121](#cau-121) · [Phần việc cá nhân](#phan-viec)
- **Kể một khó khăn kỹ thuật em đã xử lý?** Chọn case có dấu vết mình xác nhận được. Nêu triệu chứng, trách nhiệm, tín hiệu phân loại nguyên nhân và kết quả. Nếu dùng nhật ký của nhóm, nói rõ đoạn nào em đọc hoặc phối hợp.
  **Hỏi sâu.** Dữ kiện nào khiến em bỏ giả thuyết ban đầu? [Câu 123](#cau-123) · [Ba case STAR](#star)
- **Cập nhật sự cố cho PM thế nào?** Nói chức năng bị ảnh hưởng, thời điểm, bằng chứng đã có, việc đang kiểm tra và mốc cập nhật tiếp theo. Nếu nguyên nhân còn là giả thuyết, nói rõ tín hiệu nào sẽ xác nhận.
  **Hỏi sâu.** Khi nào em tuyên bố đã phục hồi? [Câu 126](#cau-126) · [Phỏng vấn thử](#mock-interview)

<a id="mock-interview"></a>
### Hai buổi phỏng vấn thử 30 phút

| Thời gian | Buổi Cloud | Buổi DevOps |
| --- | --- | --- |
| 0–4 phút | Giới thiệu SageLMS và vẽ luồng ALB → Gateway → Course → RDS | Giới thiệu dự án và kể luồng PR → ECR → ECS |
| 4–13 phút | [Mock 2](#mock-ecs-startup). Người hỏi đổi dữ kiện từ `AccessDenied` sang timeout để bạn chọn nhánh khác | [Mock 1](#mock-deploy). Người hỏi bổ sung rằng cả hai task definition đều dùng `latest` |
| 13–22 phút | [Mock 4](#mock-s3) hoặc [Mock 5](#mock-rds). Nêu một kiểm tra ngay từ phía workload | [Mock 6](#mock-cloudwatch) hoặc [Mock 7](#mock-redis). Nêu một tín hiệu có thể bác bỏ giả thuyết đầu tiên |
| 22–27 phút | Trả lời cần đổi gì để chịu được mất một AZ và xác minh bằng bài kiểm tra nào | PM hỏi “Bao giờ hết lỗi?”. Cập nhật ảnh hưởng, bằng chứng hiện có và mốc cập nhật tiếp theo |
| 27–30 phút | Nêu một việc mình từng làm thật và bằng chứng | Nêu tiêu chí đóng sự cố và một cách ngăn lỗi lặp lại |

Chấm mỗi ca trên 10 điểm, mỗi mục tối đa 2 điểm. Tính điểm cho phạm vi ảnh hưởng, tín hiệu đọc đầu tiên, khả năng đổi nhánh khi thấy dữ kiện mới, cách giảm tác động, và cách xác nhận phục hồi từ góc nhìn user. Nếu bí, thử nói một câu cập nhật như “Web vẫn vào được, API khóa học trả `503` sau deploy. Em thấy gateway target group chưa có target đăng ký và đang kiểm tra sự kiện ECS. Em sẽ cập nhật khi xác nhận task có khởi động được không.”

<a id="cau-hoi"></a>
## Phụ lục A. Bộ 130 câu hỏi và câu trả lời

Các câu 01–75 thiên về nền tảng; 76–110 gắn vào triển khai thực tế; 111–130 luyện suy luận và giao tiếp. “Nếu cải thiện” trong câu trả lời là đề xuất, không phải tính năng đã được làm.

- Nền tảng. [Hiểu dự án](#nhom-1) · [Cloud](#nhom-2) · [Networking](#nhom-3) · [IAM](#nhom-4)
- Triển khai. [Docker và ECS](#nhom-5) · [Database và storage](#nhom-6) · [IaC và CI/CD](#nhom-7) · [Monitoring và chi phí](#nhom-8)
- Thực hành phỏng vấn. [Auth và AI](#nhom-9) · [Linux và xử lý sự cố](#nhom-10) · [Giao tiếp và hướng phát triển](#nhom-11)

<a id="nhom-1"></a>
### Nhóm 1 — Hiểu dự án (01–10)

<a id="cau-01"></a>
#### Câu 01. Em giới thiệu ngắn gọn SageLMS được không?

SageLMS là hệ thống quản lý học tập cho người học, giảng viên và quản trị viên. Chức năng chính gồm khóa học, bài học, đánh giá, thử thách và AI tutor. Về Cloud, dự án có mã hạ tầng AWS để chạy container trên ECS Fargate, định tuyến bằng ALB và lưu dữ liệu bằng RDS/S3. Em sẽ trình bày phần mình thực sự phụ trách, rồi chọn một luồng cụ thể để giải thích sâu thay vì chỉ liệt kê công nghệ.

#### Câu 02. Người học và giảng viên sử dụng hệ thống khác nhau thế nào?

Người học đăng ký học, xem nội dung được phép, làm bài và trao đổi với AI. Giảng viên tạo/quản lý khóa học và nội dung thuộc quyền của mình, quản lý việc đánh giá. Quản trị viên có quyền quản lý người dùng và duyệt giảng viên. Hai người đều có role instructor không có nghĩa được sửa khóa học của nhau: vai trò và quyền sở hữu tài nguyên là hai kiểm tra khác nhau. [Nguồn nghiệp vụ][R07]

<a id="cau-03"></a>
#### Câu 03. Dự án có bao nhiêu service?

Trong IaC có 9 đơn vị triển khai: web, gateway và 7 service nghiệp vụ. Nếu chỉ nói backend thì có gateway cộng 7 service; nếu nói ứng dụng Java thì có 7, bao gồm gateway, còn AI dùng Python. Em nói rõ cách đếm để không gây hiểu nhầm. Progress-service còn ở mức khung, nên số service không phản ánh mọi nghiệp vụ đã hoàn chỉnh. [Nguồn][R10]

#### Câu 04. Vì sao dùng microservices?

Microservices chia hệ thống theo trách nhiệm, giúp từng phần phát triển, triển khai và mở rộng tương đối độc lập. Ví dụ AI dùng Python còn quản lý khóa học dùng Java. Đổi lại phải xử lý mạng, xác thực giữa service, cấu hình, log và tính nhất quán dữ liệu. Với dự án nhỏ, monolith vẫn có thể đơn giản và tiết kiệm hơn; ở đây kiến trúc phân tách còn phục vụ mục tiêu học triển khai hệ thống phân tán.

#### Câu 05. Frontend và backend làm những gì?

Frontend hiển thị giao diện, nhận thao tác và gọi API. Backend kiểm tra dữ liệu, quyền truy cập, thực hiện nghiệp vụ và truy cập storage. Ví dụ frontend hiển thị nút xóa khóa học, nhưng course-service mới quyết định người gọi có được xóa hay không. Trên AWS, frontend cũng được đóng gói thành container Nginx; không phải mọi thành phần chạy trong container đều là API backend. [Nguồn frontend][R01]

<a id="cau-06"></a>
#### Câu 06. Gateway khác ALB thế nào?

ALB là load balancer phía hạ tầng: tiếp nhận HTTP/HTTPS, chọn target group và phân phối request. Gateway là ứng dụng hiểu route API, JWT và một số quy tắc vai trò của SageLMS. Trong dự án, ALB chuyển `/api/*` tới gateway, gateway tiếp tục chọn service nghiệp vụ. Hai thành phần bổ sung nhau; ALB không tự thực hiện toàn bộ logic phân quyền khóa học. [ALB][R13], [gateway][R02]

#### Câu 07. Tại sao tách course-service và content-service?

Course quản lý thông tin khóa học và việc đăng ký; content quản lý bài học và file. Hai loại trách nhiệm có thể thay đổi hoặc sử dụng tài nguyên khác nhau. Việc tách cũng tạo phụ thuộc: content cần hỏi course về quyền truy cập. Vì vậy lợi ích phân tách đi kèm chi phí request nội bộ và xử lý downstream lỗi, không phải cứ chia nhỏ là tốt hơn. [Course][R07], [content][R08]

<a id="cau-08"></a>
#### Câu 08. Tính năng nào của dự án chưa hoàn chỉnh?

Progress-service chưa có luồng API tiến độ hoàn chỉnh và route gateway đang comment. AI có context qua API nhưng chưa có vector RAG. Redis rate limiter/blacklist đã được thêm ở backend, nhưng logout frontend và cấu hình giữa các thành phần còn cần nối/kiểm chứng. Em phân biệt rõ phần chưa làm với phần đã có code nhưng chưa xác nhận end-to-end; đây cũng là các hướng phát triển tiếp. [Gateway][R06], [services][R18], [AI][R17]

#### Câu 09. Làm sao em biết tài liệu dự án có đúng không?

Em đối chiếu README với code thực thi, cấu hình deployment, migration và test. Chẳng hạn comment ghi sliding window nhưng counter thực tế chia theo phút; hoặc có nhắc RAG nhưng không thấy embedding/vector retrieval. Đối với trạng thái AWS, cần thêm task definition, logs hoặc kết quả kiểm tra được phép. Tài liệu thể hiện ý định; code thể hiện implementation; runtime mới xác nhận đang vận hành thế nào.

#### Câu 10. Giá trị của dự án đối với vị trí Cloud Fresher là gì?

Em có một hệ thống cụ thể để học đường đi request, container, network isolation, IAM, data persistence và CI/CD. Khi có lỗi, em có thể lần từ ALB xuống task rồi đến database hoặc dịch vụ ngoài. Giá trị không chỉ là “đã dùng AWS”, mà là giải thích được mỗi thành phần giải quyết việc gì, có đánh đổi nào và kiểm chứng bằng cách nào. Em không cần tự nhận đã xử lý quy mô production nếu chưa có kinh nghiệm đó.

<a id="nhom-2"></a>
### Nhóm 2 — Cloud căn bản (11–20)

#### Câu 11. Cloud computing là gì?

Cloud là cách sử dụng tài nguyên tính toán, lưu trữ, mạng và dịch vụ qua nhà cung cấp, có thể cấp phát theo nhu cầu. Thay vì tự mua và vận hành mọi phần cứng, mình cấu hình các dịch vụ cần thiết và chịu chi phí theo mô hình của chúng. Trong SageLMS, ví dụ dễ hiểu là dùng Fargate để chạy container và RDS để sử dụng PostgreSQL được quản lý. Cloud không có nghĩa tự động rẻ hoặc không cần vận hành.

#### Câu 12. IaaS, PaaS và SaaS khác nhau thế nào?

IaaS cung cấp hạ tầng như máy ảo/mạng, người dùng quản lý nhiều phần phía trên; EC2 là ví dụ gần gũi. PaaS cung cấp nền tảng được quản lý để triển khai ứng dụng, giảm công việc quản lý tầng thấp. SaaS là phần mềm hoàn chỉnh người dùng sử dụng. Ranh giới dịch vụ thực tế không phải lúc nào cũng nằm gọn trong ba nhãn; quan trọng là biết mình chịu trách nhiệm phần nào, không cố xếp mọi dịch vụ AWS vào một hộp.

#### Câu 13. Public cloud có nghĩa dữ liệu public không?

Không. Public cloud nói về mô hình nhà cung cấp cung cấp dịch vụ cho nhiều khách hàng, không phải ai cũng được đọc dữ liệu của mình. Trên AWS, mình vẫn có VPC, private subnet, IAM và bucket private. SageLMS đặt backend và database trong mạng riêng, chỉ có điểm vào công khai cần thiết. Dữ liệu bị public hay không phụ thuộc cấu hình truy cập và bảo mật, không phải chỉ tên mô hình cloud.

#### Câu 14. Region và Availability Zone là gì?

Region là khu vực địa lý của AWS; AZ là miền hạ tầng tách biệt trong một Region nhằm hỗ trợ khả năng chịu lỗi. IaC SageLMS chọn `ap-southeast-1` và tạo subnet ở hai AZ. Phải triển khai workload với số replica và cấu hình phù hợp mới tận dụng được điều đó: có hai subnet không làm một task hoặc một RDS Single-AZ tự có bản sao sẵn sàng ở cả hai nơi. [Network][R11a], [dev][R10]

#### Câu 15. Chọn Region dựa vào những yếu tố nào?

Em cân nhắc độ trễ đến người dùng, yêu cầu lưu trú dữ liệu, dịch vụ cần dùng, chi phí và khả năng vận hành. Repo chọn Singapore; có thể giải thích đây là cấu hình hiện tại, nhưng không tự khẳng định nó rẻ nhất hoặc nhanh nhất cho mọi người dùng Việt Nam. Muốn kết luận cần đo từ vị trí người dùng và đối chiếu yêu cầu. Fresher nên nêu tiêu chí trước, rồi nói dữ liệu nào cần thu thập.

#### Câu 16. Shared responsibility là gì?

AWS và khách hàng chia sẻ trách nhiệm bảo mật/vận hành theo loại dịch vụ. Khi dùng Fargate hay RDS, AWS quản lý nhiều tầng hạ tầng, nhưng mình vẫn chịu trách nhiệm code, quyền truy cập, secret, network rules và dữ liệu. Một database managed vẫn có thể bị cấu hình quyền sai. Vì vậy “AWS quản lý” không phải lý do bỏ qua backup policy, monitoring hoặc cập nhật dependency ứng dụng.

#### Câu 17. Scalability và elasticity khác nhau thế nào?

Scalability là khả năng tăng năng lực phục vụ khi tải tăng. Elasticity nhấn mạnh khả năng tăng và giảm tài nguyên theo nhu cầu. Ví dụ thêm gateway tasks là scale ngang; chính sách tự tăng rồi giảm task theo CPU là một cơ chế elastic. Trong SageLMS chỉ gateway được bật autoscaling ở root hiện tại, không phải mọi thành phần đều tự co giãn. [Nguồn autoscaling][R14]

#### Câu 18. High availability và backup khác nhau thế nào?

High availability nhằm duy trì khả năng phục vụ khi có thành phần lỗi. Backup nhằm có bản dữ liệu để phục hồi khi mất hoặc hỏng dữ liệu. Hai mục tiêu bổ sung nhau: nhiều replica vẫn có thể cùng nhận một thao tác xóa nhầm; có backup vẫn mất thời gian restore. Trong SageLMS, backup retention của RDS không biến cấu hình Single-AZ thành hệ thống HA. [RDS][R19]

#### Câu 19. Serverless có nghĩa không có server không?

Không; server vẫn tồn tại nhưng nhà cung cấp quản lý nhiều công việc cấp phát/vận hành server cho mình. Fargate chạy container mà mình không cần quản lý EC2 host. Mình vẫn chọn CPU, memory, networking và cách scale. Serverless cũng không bảo đảm scale-to-zero tự động hay miễn phí khi ít request; trong dự án task được duy trì theo desired count đã cấu hình. [ECS service][R14]

#### Câu 20. Vì sao không đưa mọi thứ lên một EC2 cho đơn giản?

Một EC2 có thể phù hợp lab nhỏ vì dễ hình dung và ít thành phần. Nhưng mình phải quản lý OS, runtime, process, patching và failure của máy chung; tách triển khai/scale cũng khó hơn. SageLMS dùng managed services để học ranh giới compute, database và storage. Em trình bày đây là đánh đổi giữa độ đơn giản, chi phí và mục tiêu học/vận hành, không khẳng định ECS luôn là lựa chọn tối ưu cho mọi dự án.

<a id="nhom-3"></a>
### Nhóm 3 — Networking (21–35)

#### Câu 21. VPC là gì và dự án dùng VPC để làm gì?

VPC là mạng ảo riêng về mặt logic để tổ chức tài nguyên AWS. Mình chọn dải IP, chia subnet, đặt route và kiểm soát kết nối. SageLMS dùng VPC `10.20.0.0/16` để tách điểm vào công khai, ứng dụng và dữ liệu. Có VPC không tự bảo vệ mọi thứ: vẫn cần security groups, cấu hình public IP, IAM và bảo mật ứng dụng phù hợp. [Network][R11a]

#### Câu 22. CIDR `/16` và `/24` nghĩa là gì?

CIDR biểu diễn dải địa chỉ bằng số bit mạng. Với IPv4, `/24` có 256 địa chỉ tổng cộng, `/16` có 65.536 địa chỉ tổng cộng; không phải tất cả đều dùng được cho workload. Dự án lấy các subnet `/24` bên trong VPC `/16`, giúp chia địa chỉ theo tầng và AZ. Cần chọn các dải không chồng lấn nếu sau này kết nối thêm mạng khác. [Dải cấu hình][R11a]

<a id="cau-23"></a>
#### Câu 23. Public subnet khác private subnet thế nào?

Điểm cốt lõi là route: public subnet có đường trực tiếp đến Internet Gateway; private subnet không có đường trực tiếp đó. Một tài nguyên muốn giao tiếp Internet trực tiếp còn cần địa chỉ phù hợp và được các rule cho phép. Private subnet vẫn có thể ra Internet qua NAT. Trong SageLMS, app subnet có NAT route, còn data subnet không khai báo default Internet route. Không nên chỉ nhìn tên subnet để kết luận. [Route tables][R11a]

#### Câu 24. Internet Gateway có nhiệm vụ gì?

IGW là thành phần giúp VPC giao tiếp với Internet khi tài nguyên và routing được cấu hình phù hợp. SageLMS gắn IGW với VPC và đưa default route của public subnets về đó. IGW không thay cho ALB, NAT hoặc firewall rules. Private task không tự có kết nối Internet trực tiếp chỉ vì VPC có IGW. [Network module][R11a]

#### Câu 25. NAT Gateway dùng để làm gì?

Trong kiến trúc này, NAT hỗ trợ private app tasks chủ động gọi ra Internet mà không cần public IP trên từng task. Ví dụ AI-service cần gọi Gemini. NAT không phải cổng để người dùng từ Internet chủ động gọi backend; đường vào vẫn qua ALB. Một NAT mặc định phục vụ nhiều app subnets giúp giảm số NAT nhưng tạo phụ thuộc đường ra vào AZ chứa nó. [Network][R11a]

#### Câu 26. Route table là gì?

Route table chỉ nơi chuyển traffic theo địa chỉ đích. Ví dụ đích trong VPC đi theo local route; `0.0.0.0/0` là tuyến mặc định cho các đích còn lại, trỏ IGW ở public subnet hoặc NAT ở app subnet trong dự án. Có route đúng chưa đủ: DNS, security groups, NACL và dịch vụ đích vẫn có thể ngăn kết nối. Khi debug, em kiểm tra cả đường đi lẫn quyền đi qua. [Nguồn][R11a]

<a id="cau-27"></a>
#### Câu 27. Security group là gì?

Security group là tập rule cho phép traffic vào/ra tài nguyên mạng gắn với nó, có tính stateful: traffic phản hồi của kết nối được cho phép được theo dõi. SageLMS cho RDS nhận `5432` từ ECS SG thay vì mở cho Internet. SG chỉ có rule allow, không phải nơi tạo rule deny tường minh; muốn chặn thường phải loại bỏ quyền cho phép tương ứng. [Cấu hình][R11b], [AWS security groups](https://docs.aws.amazon.com/vpc/latest/userguide/vpc-security-groups.html).

#### Câu 28. Security group khác NACL thế nào?

SG áp dụng cho các tài nguyên/ENI gắn với nó và stateful. NACL áp dụng ở biên subnet, có allow/deny và stateless nên phải tính cả chiều phản hồi. Với Fresher, nên hiểu phạm vi và tính trạng thái trước khi học rule phức tạp. Dự án chủ yếu thể hiện kiểm soát bằng SG; không nên tự nói đã thiết kế bộ NACL tùy chỉnh nếu chưa có bằng chứng. [AWS NACL](https://docs.aws.amazon.com/vpc/latest/userguide/vpc-network-acls.html).

#### Câu 29. Vì sao chỉ cho RDS nhận kết nối từ ECS SG?

Database chỉ cần phục vụ backend, không cần nhận kết nối trực tiếp từ người dùng Internet. Tham chiếu ECS SG giảm việc quản lý danh sách IP task vốn thay đổi và thu hẹp nguồn được phép. Tuy nhiên SG chỉ kiểm soát mạng: ứng dụng vẫn cần DB credentials đúng và quyền SQL phù hợp. Nhiều task dùng chung ECS SG vẫn có đường mạng đến DB, nên muốn cô lập sâu hơn cần thêm thiết kế quyền. [Nguồn][R11b]

#### Câu 30. DNS là gì và khác với port thế nào?

DNS giúp ánh xạ tên đến thông tin địa chỉ để tìm đích kết nối. Port xác định dịch vụ nhận kết nối trên đích đó. Ví dụ biết tên gateway chưa đủ nếu gọi sai cổng hoặc dùng HTTP vào nơi chỉ nhận HTTPS. Khi dùng Service Connect, còn phải kiểm tra namespace/client alias và cấu hình proxy tương ứng; không suy diễn mọi tên service đều là bản ghi DNS phổ thông. [Service Connect module][R30]

#### Câu 31. HTTP và HTTPS khác nhau thế nào?

HTTPS là HTTP được bảo vệ bởi TLS, giúp xác thực máy chủ và bảo vệ dữ liệu trên chặng kết nối. Trong SageLMS, HTTPS listener ở ALB dùng certificate đầu vào; backend target vẫn dùng HTTP. Vì vậy phải nói rõ chặng nào mã hóa. Chỉ thấy khóa trên trình duyệt không đủ để kết luận mọi kết nối nội bộ đến database hay service khác đều dùng TLS. [ALB][R13]

#### Câu 32. ALB biết chuyển request tới frontend hay API bằng cách nào?

ALB listener rule khớp đường dẫn `/api/*` rồi forward đến target group gateway; các request còn lại về target group web. Sau đó gateway có bảng route riêng để chọn auth, course, content hoặc service khác. Nếu UI mở được nhưng API lỗi, hai đường target khác nhau giúp thu hẹp kiểm tra; không nên kết luận toàn bộ hệ thống khỏe chỉ từ trang chủ. [ALB][R13], [gateway routes][R02]

#### Câu 33. Target group và health check là gì?

Target group là nhóm đích mà ALB chuyển request tới; trong dự án target type là IP, phù hợp task dùng `awsvpc`. Health check định kỳ gọi endpoint để quyết định target có đủ điều kiện nhận traffic hay không. Web dùng `/healthz`, gateway dùng `/actuator/health`. Health check chỉ chứng minh điều endpoint đó kiểm tra, không thay thế việc thử đăng nhập, truy cập DB và thực hiện một nghiệp vụ. [Nguồn][R13]

#### Câu 34. VPC endpoint giải quyết việc gì?

Endpoint cung cấp đường truy cập đến dịch vụ được hỗ trợ theo cơ chế endpoint tương ứng, giúp workload private không phải phụ thuộc NAT cho các luồng đó. SageLMS cấu hình interface endpoints cho ECR, Secrets Manager, Logs và gateway endpoint S3. S3 gateway endpoint dùng route table và không phải PrivateLink. Vẫn phải có quyền IAM và cấu hình mạng đúng; endpoint không cấp quyền đọc bucket thay cho IAM. [Module][R11c], [AWS](https://docs.aws.amazon.com/vpc/latest/privatelink/gateway-endpoints.html).

<a id="cau-35"></a>
#### Câu 35. Vì sao đã có VPC endpoints mà vẫn cần NAT?

Endpoints hiện tại chỉ phục vụ các dịch vụ/luồng tương ứng, không phải mọi website bên ngoài. AI-service gọi Gemini nên vẫn cần đường ra Internet trong kiến trúc này. Các task app cùng có default NAT route, do đó không nên nói NAT đã bị giới hạn chỉ AI dùng về mặt enforcement. Muốn kiểm soát egress theo service cần thiết kế thêm; đó chưa phải cấu hình được chứng minh ở đây. [Network][R11a], [AI][R17]

<a id="nhom-4"></a>
### Nhóm 4 — IAM, secret và bảo mật nền tảng (36–45)

#### Câu 36. IAM là gì?

IAM quản lý danh tính và quyền truy cập tài nguyên AWS: ai hoặc workload nào được thực hiện hành động gì trên tài nguyên nào, dưới điều kiện nào. Trong SageLMS, IAM phân biệt pipeline deploy với ứng dụng content truy cập S3. Đây không phải hệ thống vai trò student/instructor/admin của LMS; đó là authorization ở tầng ứng dụng. Hai tầng quyền có mục đích khác nhau và đều cần thiết. [IAM][R12], [auth][R03]

#### Câu 37. IAM user và IAM role khác nhau thế nào?

IAM user là danh tính trong account, có thể được cấp credential dài hạn. Role là tập quyền có thể được một principal phù hợp assume, nhận credential tạm thời. Workload ECS và pipeline trong dự án dùng role thay vì nhúng access key dài hạn vào source. Role vẫn cần trust policy và permission policy đúng; dùng role không tự bảo đảm quyền đã tối thiểu. [Nguồn][R12]

#### Câu 38. Least privilege nghĩa là gì?

Là chỉ cấp những hành động và tài nguyên cần cho nhiệm vụ, không cấp rộng chỉ để tránh lỗi quyền. Ví dụ content cần thao tác object trong bucket materials và quyền KMS liên quan, còn các service khác không mặc nhiên cần quyền S3 đó. IaC đã có role content riêng, nhưng role deploy vẫn có một số phạm vi rộng. Em sẽ mô tả mức thu hẹp đang có, không nói hệ thống đã hoàn toàn least privilege. [IAM policies][R12]

<a id="cau-39"></a>
#### Câu 39. Task execution role khác task role thế nào?

Execution role phục vụ việc ECS khởi chạy/vận hành task, như pull ECR, gửi log và lấy secret được tham chiếu. Task role cung cấp quyền để code trong container gọi AWS API, ví dụ content upload S3. Khi upload báo AccessDenied, em kiểm tra task role; khi task không lấy được secret để khởi động, em kiểm tra execution role cùng cấu hình mạng. [Repo][R12], [AWS giải thích execution role](https://docs.aws.amazon.com/AmazonECS/latest/developerguide/task_execution_IAM_role.html).

#### Câu 40. OIDC trong GitHub Actions giúp ích gì?

Workflow dùng token danh tính do GitHub cấp để được AWS kiểm tra và cấp phiên role tạm thời, tránh lưu AWS access key dài hạn trong GitHub secret. Cần giới hạn trust policy theo repository, branch hoặc environment phù hợp. Repo hiện có điều kiện subject khá rộng theo repository; việc dùng OIDC không chứng minh chỉ branch main có thể assume role. [IAM][R12], [GitHub OIDC trên AWS](https://docs.github.com/en/actions/how-tos/secure-your-work/security-harden-deployments/oidc-in-aws).

#### Câu 41. Secrets Manager khác biến môi trường thông thường ở điểm nào?

Secrets Manager là nơi quản lý secret có kiểm soát truy cập; biến môi trường là một cách đưa cấu hình vào process. Hai thứ có thể kết hợp: ECS đọc secret được tham chiếu rồi inject vào môi trường container lúc khởi động. Không commit giá trị thật vào YAML hay Dockerfile. Repo còn cần đối chiếu tên biến giữa IaC và ứng dụng, vì lưu secret đúng nơi nhưng không inject đúng chỗ thì service vẫn lỗi. [Secrets][R22], [dev configuration][R10]

<a id="cau-42"></a>
#### Câu 42. Đổi secret trong Secrets Manager thì task đang chạy tự nhận không?

Với cách ECS inject secret thành environment variable đang dùng, không. Giá trị được lấy khi container khởi động; muốn nhận giá trị mới cần task mới hoặc deployment phù hợp. Đổi secret dùng chung giữa các service phải có kế hoạch phối hợp, tránh bên gửi và bên nhận tạm dùng hai giá trị khác nhau. Repo chưa chứng minh có quy trình rotation tự động hoàn chỉnh. [AWS secret injection](https://docs.aws.amazon.com/AmazonECS/latest/developerguide/secrets-envvar-secrets-manager.html).

#### Câu 43. KMS làm gì trong dự án?

KMS quản lý khóa và quyền sử dụng khóa cho các hoạt động mã hóa. SageLMS dùng cấu hình KMS cho một số dữ liệu như materials S3, RDS và secrets. KMS không thay IAM hoặc application authorization: dữ liệu mã hóa vẫn có thể bị đọc bởi principal có quyền giải mã và truy cập tương ứng. Khi S3 lỗi quyền, ngoài policy S3 còn cần kiểm tra quyền KMS liên quan. [IAM][R12], [S3][R16], [RDS][R19]

#### Câu 44. Encryption at rest khác encryption in transit thế nào?

At rest bảo vệ dữ liệu được lưu trên storage; in transit bảo vệ dữ liệu đang đi qua kết nối. S3 SSE-KMS và RDS storage encryption là ví dụ at rest; HTTPS là ví dụ in transit. Hai loại không thay thế nhau. SageLMS có cấu hình at rest và HTTPS ở ALB, nhưng chưa cưỡng chế TLS cho mọi chặng nội bộ; phải nêu đúng phạm vi. [Storage][R16], [RDS][R19], [ALB][R13]

#### Câu 45. Nếu phát hiện lộ secret trong Git thì em làm gì?

Em báo người phụ trách, hạn chế tiếp tục phát tán, thu hồi/rotate credential theo quy trình được phép và kiểm tra dấu hiệu sử dụng trái phép. Sau đó cập nhật nơi sử dụng, xử lý lịch sử repository nếu cần và bổ sung kiểm tra để tránh lặp lại. Xóa dòng secret ở commit mới không làm secret cũ hết hiệu lực hoặc biến mất khỏi lịch sử. Không dán secret vào ticket/chat để chứng minh lỗi; dùng thông tin đã che và định danh phù hợp.

<a id="nhom-5"></a>
### Nhóm 5 — Docker, ECS và khả năng mở rộng (46–60)

#### Câu 46. Docker giải quyết vấn đề gì?

Docker giúp đóng gói ứng dụng cùng môi trường runtime thành image, để cách chạy nhất quán hơn giữa máy phát triển và môi trường triển khai. Nó giảm lỗi “máy em chạy được” nhưng không loại bỏ khác biệt về cấu hình, mạng, CPU architecture hay dịch vụ bên ngoài. Trong SageLMS, frontend, Java backend và Python AI có Dockerfile riêng, giúp pipeline build/push từng thành phần. [Dockerfiles trong services][R18], [web][R01]

#### Câu 47. Image khác container thế nào?

Image là mẫu đóng gói ứng dụng và các layer cần thiết. Container là một instance đang chạy hoặc đã được tạo từ image, có trạng thái runtime riêng. Có thể chạy nhiều container từ cùng image để tăng số bản sao. Sửa file bên trong một container không tự cập nhật image trong ECR; muốn thay đổi tái lập được phải sửa source/build rồi triển khai image mới.

#### Câu 48. Container khác máy ảo thế nào?

Máy ảo thường có hệ điều hành khách riêng trên tầng ảo hóa; container cô lập process và tài nguyên theo cơ chế container runtime, thường chia sẻ kernel của môi trường host phù hợp. Container thường thuận tiện để đóng gói ứng dụng và khởi chạy nhiều instance. Tuy nhiên không nên suy ra container không cần bảo mật hoặc có mức cô lập hoàn toàn giống mọi mô hình VM. Với Fargate, phần hạ tầng host do AWS quản lý, mình tập trung vào task và ứng dụng.

<a id="cau-49"></a>
#### Câu 49. Multi-stage Docker build là gì?

Dockerfile dùng một stage để build, rồi chỉ đưa artifact cần chạy sang stage runtime. Java có thể build bằng JDK/Maven rồi chạy bằng JRE; frontend build bằng Node rồi phục vụ file tĩnh bằng Nginx. Điều này giúp tránh mang cả bộ công cụ build vào image cuối. Trong repo, Java/web dùng cách này; Python Dockerfile hiện không nhất thiết cùng mô hình, nên không nói mọi image đều multi-stage. [Dockerfiles][R18], [web][R01]

#### Câu 50. Vì sao chạy container bằng non-root?

Non-root giảm quyền của process ứng dụng, hạn chế tác động của một số tình huống khai thác hoặc thao tác nhầm trong container. Các Dockerfile trong SageLMS có cấu hình user không phải root. Đây là một lớp bảo vệ, không thay thế vá dependency, quyền filesystem, secret management hay network policy. Nếu ứng dụng cần ghi file, phải cấp đúng thư mục/quyền thay vì đổi về root chỉ để chạy được. [Nguồn Docker][R18]

<a id="cau-51"></a>
#### Câu 51. `EXPOSE` trong Dockerfile có tự mở port ra Internet không?

Không. `EXPOSE` mô tả cổng ứng dụng dự kiến sử dụng; việc truy cập còn phụ thuộc process lắng nghe, port mapping, network và các rule. Với ECS còn phải khớp container port, Service Connect và target group attachment. Vì thế khi không kết nối được, em kiểm tra nhiều lớp, không chỉ thấy `EXPOSE 8080` rồi kết luận port chắc chắn đã mở. [ECS task configuration][R14]

#### Câu 52. ECR là gì?

ECR là nơi lưu trữ và phân phối container image trên AWS. Pipeline SageLMS build image, gắn tag rồi push vào repository ECR; ECS pull image đó khi khởi chạy task. ECR không tự chạy ứng dụng, đó là nhiệm vụ của ECS/Fargate. Repo bật scan on push và lifecycle rules; có kết quả scan không đồng nghĩa deployment tự bị chặn nếu phát hiện lỗ hổng. [ECR][R31], [CD][R24]

#### Câu 53. ECS cluster, task definition, task và service khác nhau thế nào?

Cluster là nhóm logic để tổ chức workload ECS. Task definition là bản mô tả cách chạy: image, tài nguyên, cổng, log, secret, roles. Task là instance được khởi chạy theo mô tả đó. Service duy trì số task mong muốn và quản lý deployment/kết nối load balancer. Ví dụ gateway-service duy trì gateway tasks; không nên gọi task definition là một container đang chạy. [Module cluster][R15], [module service][R14]

#### Câu 54. Tại sao chọn ECS Fargate thay vì tự quản lý EC2 chạy Docker?

Fargate giảm công việc quản lý host, cài agent/runtime và bố trí container trên máy. Mình khai báo tài nguyên/network rồi triển khai task. Đổi lại có cách tính chi phí và giới hạn cấu hình của dịch vụ, ít kiểm soát host hơn. Với mục tiêu học Cloud, dự án dùng nó để tập trung vào triển khai ứng dụng, IAM và networking; không khẳng định Fargate luôn rẻ hơn một EC2 chạy ổn định.

#### Câu 55. `awsvpc` nghĩa là gì?

Trong ECS, `awsvpc` cấp giao diện mạng cho task, giúp task có địa chỉ mạng riêng và gắn security groups theo cấu hình. SageLMS đặt task ở private app subnets và tắt public IP. Điều này giải thích vì sao ALB target type IP phù hợp và vì sao cần route/NAT/endpoints để task gọi ra ngoài. Task vẫn cần service process lắng nghe đúng địa chỉ/cổng; network mode không sửa lỗi binding của ứng dụng. [ECS][R14], [ALB][R13]

#### Câu 56. Desired count là gì? Đặt bằng 1 có đủ HA không?

Desired count là số task service muốn duy trì. Nếu bằng 1, ECS có thể khởi động lại khi task lỗi, nhưng trong khoảng thay thế có thể không có instance phục vụ. Để chịu lỗi tốt hơn thường cần nhiều replica phân bố phù hợp và downstream cũng phải chịu lỗi. Repo mặc định một task mỗi service, nên không được suy ra HA chỉ vì cluster có subnet ở hai AZ. [Service configuration][R14]

#### Câu 57. Scale dọc và scale ngang khác nhau thế nào?

Scale dọc tăng CPU/memory cho một instance; scale ngang tăng số instance. Ví dụ tăng gateway từ 0.5 lên 1 vCPU là scale dọc, tăng từ 1 lên 2 tasks là scale ngang. Chọn cách nào dựa vào bottleneck, khả năng chia tải và chi phí. Thêm task không xử lý được mọi vấn đề nếu database đang nghẽn hoặc ứng dụng lưu trạng thái chỉ trong RAM một instance.

#### Câu 58. Autoscaling gateway của dự án hoạt động theo ý tưởng nào?

IaC bật target tracking theo CPU với mục tiêu 70%, giới hạn từ 1 đến 3 tasks và có cooldown. Khi metric phù hợp cho thấy tải cần thay đổi, cơ chế scaling điều chỉnh desired count trong giới hạn. Đây là cấu hình chính sách, chưa phải kết quả kiểm thử tải. CPU cũng không phản ánh toàn bộ độ trễ: cần quan sát request, memory và downstream trước khi kết luận ngưỡng này tối ưu. [ECS autoscaling][R14], [dev][R10]

#### Câu 59. Stateless application là gì và vì sao dễ scale hơn?

Một instance không giữ trạng thái bắt buộc phải quay lại chính instance đó giữa các request; dữ liệu cần bền vững được đặt ở hệ thống chung phù hợp. SageLMS dùng DB cho nghiệp vụ/token/hội thoại và S3 cho file ở cấu hình AWS, giúp thay task thuận tiện hơn. Không có nghĩa ứng dụng không dùng RAM hoặc không có state ở đâu cả. Local file storage trên một container sẽ gây khó nếu nhiều replica cần cùng tài liệu. [Content][R08], [AI DB][R17b]

#### Câu 60. Rolling deployment có bảo đảm zero downtime không?

Không tự động. Nó thay dần task cũ bằng task mới, nhưng kết quả còn phụ thuộc số replica, health check, thời gian startup, tài nguyên, connection draining và tương thích database. Repo có thông số rolling deployment và chờ service stable, nhưng chưa có bằng chứng zero downtime hoặc cấu hình rollback tự động hoàn chỉnh. Khi phỏng vấn, em nói “dùng rolling update” thay vì “đã bảo đảm không gián đoạn”. [ECS module][R14], [CD][R24]

<a id="nhom-6"></a>
### Nhóm 6 — Database và storage (61–75)

#### Câu 61. Vì sao dùng PostgreSQL cho LMS?

LMS có dữ liệu có cấu trúc và quan hệ như user, course, enrollment, question và attempt. PostgreSQL hỗ trợ SQL, transaction và ràng buộc dữ liệu, phù hợp các thao tác cần nhất quán như lưu lượt làm bài. Quyết định trong repo là dùng PostgreSQL; không cần khẳng định đây là database tốt nhất cho mọi tải. Nếu có yêu cầu mới, mình đánh giá dựa vào access pattern và khả năng vận hành. [Models/migrations][R18]

#### Câu 62. RDS khác tự cài PostgreSQL trên EC2 thế nào?

RDS quản lý nhiều công việc ở tầng dịch vụ database như vận hành instance, tích hợp backup và một số thao tác bảo trì theo cấu hình. Với EC2 mình kiểm soát OS rộng hơn nhưng cũng tự làm nhiều việc hơn. Dù dùng RDS, mình vẫn chịu trách nhiệm schema, query, quyền, retention và thử restore. Trong repo RDS không public, có encryption và backup config, nhưng còn các lựa chọn dev như Single-AZ và tắt deletion protection. [RDS][R19]

#### Câu 63. Database và schema khác nhau thế nào trong dự án?

Database là phạm vi cơ sở dữ liệu kết nối vào; schema trong PostgreSQL là namespace tổ chức các đối tượng như table. SageLMS dùng một database chung với các schema theo service. Tách schema giúp tránh trộn tên bảng, nhưng nhiều service dùng chung credential nên chưa phải cách ly quyền mạnh. Một service có schema riêng cũng không có nghĩa có instance RDS riêng. [Service configs][R18], [dev][R10]

#### Câu 64. Primary key và foreign key dùng để làm gì?

Primary key định danh duy nhất một dòng; foreign key ràng buộc một tham chiếu đến dữ liệu hợp lệ ở bảng khác. Ví dụ answer thuộc một attempt trong cùng miền dữ liệu có thể được bảo vệ bằng ràng buộc DB. Tham chiếu xuyên service thường chỉ giữ UUID trong repo, nên cần API/logic đảm bảo ý nghĩa nghiệp vụ. Không tự nói mọi quan hệ đều được PostgreSQL kiểm tra bằng foreign key. [Migrations][R18]

#### Câu 65. Index là gì? Có phải càng nhiều càng tốt?

Index là cấu trúc hỗ trợ tìm kiếm/tra cứu theo một số điều kiện nhanh hơn, đổi lại tốn storage và tăng công việc khi ghi dữ liệu. Không nên tạo index cho mọi cột theo cảm tính. Ví dụ truy vấn theo user hoặc course có thể cần xem index phù hợp, nhưng phải dựa vào query thực tế và execution plan. Trong phỏng vấn, không đưa ra số tăng tốc cụ thể nếu chưa đo trên dữ liệu tương ứng.

#### Câu 66. Transaction giải quyết việc gì?

Transaction nhóm các thay đổi liên quan để commit cùng nhau hoặc rollback khi lỗi, giúp tránh dữ liệu ở trạng thái dở dang trong phạm vi được quản lý. AI-service có luồng lưu tin nhắn và commit/rollback bằng DB session. Tuy nhiên transaction của một database không tự bao phủ request HTTP đến Gemini hoặc service khác. Nếu bên ngoài đã xử lý xong rồi DB lỗi, cần xem cách ứng dụng xử lý tình huống đó. [AI main/database][R17]

#### Câu 67. Flyway là gì?

Flyway áp dụng thay đổi schema theo migration có phiên bản, giúp môi trường khác nhau tiến hóa database có kiểm soát. Các Java service có file `V1__...`, `V2__...` và cấu hình schema. Thêm migration mới thường rõ ràng hơn sửa migration cũ đã được áp dụng. Trong repo, AI dùng cách khởi tạo SQLAlchemy khác, nên không nói tất cả service đều chạy Flyway hoặc Alembic. [Migration directories][R18], [AI DB][R17b]

#### Câu 68. Vì sao test H2 pass chưa chứng minh RDS PostgreSQL sẽ chạy tốt?

H2 khác PostgreSQL về SQL, kiểu dữ liệu và một số hành vi. Test context/mock cũng có thể không mở kết nối tới dịch vụ thật; cấu hình test của các Java module còn tắt Flyway ở các trường hợp được khảo sát. Vì thế test pass là bằng chứng cho phạm vi test, không phải bằng chứng migration hay SG/credential RDS đúng. Muốn tăng độ tin cậy cần integration test PostgreSQL và kiểm tra môi trường được phép. [Tests/configs][R18]

<a id="cau-69"></a>
#### Câu 69. RDS Multi-AZ khác read replica thế nào?

Về mục tiêu cơ bản, Multi-AZ phục vụ khả năng sẵn sàng/failover; read replica phục vụ bản sao đọc và các nhu cầu sao chép phù hợp. Không được mặc định standby của mọi kiểu Multi-AZ đều dùng để scale read. SageLMS đang khai báo DB instance Single-AZ và không có read replica trong cấu hình này. Với Fresher, nắm sự khác nhau về mục tiêu trước. [RDS hiện tại][R19], [AWS Multi-AZ instance](https://docs.aws.amazon.com/AmazonRDS/latest/UserGuide/Concepts.MultiAZSingleStandby.html), [AWS read replicas](https://docs.aws.amazon.com/AmazonRDS/latest/UserGuide/USER_ReadRepl.html).

#### Câu 70. Backup và restore cần được hiểu thế nào?

Backup là tạo/giữ bản dữ liệu phục hồi; restore là đưa bản đó thành dữ liệu/hệ thống sử dụng được. Chỉ bật retention chưa biết restore mất bao lâu hay ứng dụng kết nối lại ra sao. Với SageLMS cần tính cả RDS và file S3, quyền truy cập, cấu hình endpoint và bước xác nhận nghiệp vụ sau phục hồi. Chưa có diễn tập thì không cam kết RTO/RPO bằng số cụ thể. [RDS][R19], [S3][R16]

#### Câu 71. S3 khác ổ đĩa trong container thế nào?

S3 lưu object qua API, tách khỏi vòng đời task. File trong writable layer của container không phải nơi bảo đảm dữ liệu tồn tại khi task bị thay. Dự án có local storage cho phát triển và S3 implementation cho cấu hình AWS. S3 phù hợp tài liệu dùng chung giữa nhiều replica, nhưng không có đầy đủ hành vi của một filesystem local để mọi chương trình dùng thay thế nguyên trạng. [Storage implementations][R08]

#### Câu 72. S3 versioning giải quyết được gì và không giải quyết được gì?

Versioning giữ các phiên bản object, hữu ích để phục hồi sau ghi đè hoặc một số thao tác xóa. Nó không thay application authorization, không ngăn mọi principal có quyền xóa version và có thể làm tăng storage. Bucket materials bật versioning nhưng cũng bật force destroy trong IaC; vì vậy không được coi versioning là lớp ngăn xóa hạ tầng tuyệt đối. Cần policy bảo vệ và quy trình khôi phục phù hợp. [S3 configuration][R16]

#### Câu 73. Presigned URL là gì? SageLMS đã dùng chưa?

Presigned URL là URL được ký để cho phép một thao tác trên object trong thời hạn nhất định theo quyền của bên ký. Nó có thể giúp client truyền file trực tiếp với S3 mà không đi qua toàn bộ backend. Implementation SageLMS hiện upload/download qua server và AWS SDK, chưa có luồng presign. Khi đề xuất, cần tính thời hạn, quyền cấp URL và việc URL bị chia sẻ; đây là hướng cải thiện. [S3 implementation][R08], [AWS presigned URLs](https://docs.aws.amazon.com/AmazonS3/latest/userguide/using-presigned-url.html).

#### Câu 74. Redis thường dùng làm gì? Dự án đã sử dụng đến đâu?

Redis thường dùng cho cache, counter hoặc trạng thái có thời hạn. Bản code mới của SageLMS dùng counter theo phút để giới hạn request và key `blacklist:<jti>` để đánh dấu access token bị thu hồi. TTL giúp key tự hết hạn khi không cần nữa. Chưa thấy cache dữ liệu khóa học; cũng chưa chứng minh logout/blacklist chạy end-to-end vì frontend và một số cấu hình còn lệch. [Redis][R20], [gateway filters][R06], [auth][R03]

#### Câu 75. Nếu sau này thêm cache, cần chú ý gì?

Đầu tiên xác định dữ liệu đọc nhiều, chấp nhận cũ trong bao lâu và cache key có cần gắn user/quyền không. Có thể cân nhắc cache-aside: đọc cache, miss thì đọc DB và ghi cache với TTL; khi dữ liệu đổi phải có cách cập nhật/hủy phù hợp. Cần đo hit rate và có hành vi khi cache lỗi. Đây là kiến thức mở rộng; không khẳng định SageLMS đã triển khai chiến lược này.

<a id="nhom-7"></a>
### Nhóm 7 — IaC và CI/CD (76–90)

#### Câu 76. Infrastructure as Code là gì?

IaC mô tả hạ tầng bằng mã cấu hình có thể version, review và áp dụng bằng công cụ. SageLMS dùng OpenTofu trong `infra/aws/opentofu`, chia module rồi ghép ở môi trường dev. Lợi ích là biết ý định cấu hình và xem diff trước thay đổi, không phải bảo đảm tuyệt đối không có drift. Thao tác Console ngoài quy trình vẫn có thể làm runtime khác code. [IaC root][R10]

#### Câu 77. OpenTofu dùng để làm gì trong dự án?

OpenTofu đọc cấu hình HCL, sử dụng provider để tính và thực hiện thay đổi tài nguyên, đồng thời quản lý state. Dự án dùng nó cho network, IAM, ECS, database, storage và monitoring. Trong CV nên ghi đúng OpenTofu; có thể nói làm việc với khái niệm IaC/HCL tương tự hệ sinh thái Terraform, nhưng không tự đổi tên công cụ hoặc giả định mọi phiên bản/provider đều tương thích tuyệt đối. [IaC][R10], [workflow][R25]

#### Câu 78. `init`, `plan` và `apply` khác nhau thế nào?

`init` chuẩn bị working directory, provider/module và backend theo tùy chọn. `plan` tính thay đổi dự kiến bằng cấu hình/state và dữ liệu cần đọc. `apply` thực hiện thay đổi, có thể tạo, sửa hoặc xóa tài nguyên và phát sinh chi phí. Fresher cần đọc plan, đặc biệt các mục destroy/replace, không chạy apply theo thói quen. Trong dự án, apply chỉ thuộc workflow hạ tầng và phải tuân thủ quyền/phạm vi đã cho phép. [Workflow][R25]

#### Câu 79. Vì sao chia IaC thành module?

Module gom một nhóm trách nhiệm với input/output rõ, ví dụ network cung cấp subnet IDs cho ECS/RDS. Cách này giúp tái sử dụng và xem thay đổi theo phạm vi. Quá nhiều abstraction cũng làm khó lần lỗi nếu tên biến không rõ; ví dụ full ARN và ARN suffix không được coi như nhau. Trong SageLMS, root dev là nơi dễ bắt đầu để hiểu module nào phụ thuộc module nào. [Dev composition][R10]

<a id="cau-80"></a>
#### Câu 80. State là gì và vì sao cần remote state?

State lưu ánh xạ giữa tài nguyên trong cấu hình và tài nguyên do công cụ quản lý, cùng thông tin cần cho các lần thao tác sau. Remote state giúp các phiên làm việc dùng nguồn trạng thái chung; repo có S3 backend và DynamoDB locking. Nó không thay Git: Git lưu code, state chứa tình trạng quản lý và có thể có dữ liệu nhạy cảm. Không đưa state lên repository hoặc chia sẻ công khai. [Bootstrap][R21], [OpenTofu state security](https://opentofu.org/docs/language/state/sensitive-data/).

#### Câu 81. State locking giải quyết vấn đề gì?

Locking ngăn những thao tác ghi state không tương thích diễn ra đồng thời theo cơ chế backend, giảm nguy cơ hai người/pipeline cùng thay đổi một trạng thái. Nếu gặp lock, em kiểm tra có job đang chạy không trước khi xử lý. Không tự force-unlock chỉ vì muốn chạy tiếp, vì có thể đang có thao tác hợp lệ. Repo dùng bảng DynamoDB cho locking ở cấu hình backend đã khảo sát. [Bootstrap][R21]

#### Câu 82. Drift là gì?

Drift là sự khác nhau giữa trạng thái tài nguyên thực và cấu hình/trạng thái mong muốn được quản lý. Ví dụ ai đó sửa SG trên Console mà không cập nhật IaC. Em kiểm tra diff và bối cảnh trước khi quyết định đưa thay đổi vào code hay hoàn nguyên bằng quy trình được phép. Trong repo, `ignore_changes` với task definition/desired count là chủ ý giao một phần quản lý cho deployment/scaling, không nên gộp mọi khác biệt vào lỗi. [ECS lifecycle][R14]

#### Câu 83. CI và CD khác nhau thế nào?

CI tích hợp thay đổi thường xuyên kèm kiểm tra như lint, test và build để phát hiện lỗi sớm. CD chuẩn bị/phân phối thay đổi đến môi trường chạy; mức tự động hóa và approval quyết định delivery hay deployment theo cách tổ chức. SageLMS có PR workflow riêng và AWS deploy workflow riêng. Em giải thích trigger và bước thực tế thay vì suy ra chỉ từ tên file `ci` hoặc `cd`. [CI][R23], [CD][R24]

<a id="cau-84"></a>
#### Câu 84. Một pull request được kiểm tra những gì?

Workflow có lọc đường dẫn thay đổi, kiểm tra secret/naming, Java/Python/frontend tests và build tương ứng, cùng các bước quét dependency, Dockerfile/image, IaC/workflow. Một số bước như Sonar có điều kiện, một số cấu hình còn đường dẫn lịch sử. Vì vậy không nói mọi bước luôn chạy cho mọi PR hoặc đã xanh nếu chưa xem run cụ thể. Việc bắt buộc check trước merge còn phụ thuộc branch protection ngoài YAML. [PR workflow][R23]

#### Câu 85. Test, lint và vulnerability scan có thay thế nhau không?

Không. Test kiểm tra hành vi trong những trường hợp được viết; lint kiểm tra quy tắc/lỗi tĩnh; vulnerability scan tìm rủi ro đã biết theo dữ liệu/cấu hình công cụ. Test pass không chứng minh không có lỗ hổng; scan sạch cũng không chứng minh nghiệp vụ đúng. Repo dùng nhiều lớp để bổ sung nhau, nhưng hiệu quả còn phụ thuộc coverage, cấu hình và việc pipeline có thực sự chặn khi kiểm tra thất bại. [CI][R23]

<a id="cau-86"></a>
#### Câu 86. Quy trình deploy ứng dụng lên AWS hiện tại là gì?

Workflow nhận trigger từ main theo đường dẫn hoặc chạy thủ công, xác định service, nhận role AWS, build và tag image, scan rồi push ECR. Sau đó gọi ECS force new deployment và chờ service ổn định. Repo dùng image `latest` trong task configuration, chưa tạo revision mới gắn trực tiếp digest/SHA vừa build. Em trình bày đúng cơ chế hiện tại và tách cải tiến immutable deployment thành bước tương lai. [CD][R24], [ECS][R14]

#### Câu 87. Tag `latest` có nhược điểm gì so với SHA/digest?

`latest` là tên có thể được trỏ sang image khác; chỉ nhìn tag không biết chắc binary nào đã chạy tại một thời điểm. SHA tag giúp liên hệ source nếu được quản lý đúng, còn digest định danh nội dung image. Muốn deployment tái lập được phải pin deployment vào định danh phù hợp, không chỉ push thêm tag. Trong SageLMS, đây là khác biệt giữa “có image tag theo commit” và “task đang chạy đúng image đã chọn”. [CD][R24]

<a id="cau-88"></a>
#### Câu 88. Nếu bản deploy mới lỗi, em rollback thế nào?

Em xác định bản đang chạy và bản tốt gần nhất, kiểm tra thay đổi database/cấu hình có cho phép quay lại không, rồi theo quy trình đã được duyệt triển khai lại artifact xác định. Với repo hiện tại cần đặc biệt kiểm tra digest vì dùng mutable tag; không mặc định chọn task definition cũ là trở lại image cũ. Sau rollback phải kiểm tra health và nghiệp vụ, ghi nhận nguyên nhân. Đây là cách tiếp cận, không phải lời khẳng định đã có rollback tự động.

#### Câu 89. Có scan bảo mật thì lỗ hổng nghiêm trọng chắc chắn chặn deploy không?

Không, phải xem exit code và chế độ fail. Nhánh CD AWS dùng Trivy với `exit-code: 0`, nên báo HIGH/CRITICAL chưa làm bước đó thất bại chỉ vì có finding. Workflow IaC cũng có scan soft-fail. Cách nói đúng là đã tích hợp công cụ scan, còn mức enforcement phụ thuộc từng pipeline; nếu muốn làm gate cần chính sách rõ và xử lý ngoại lệ có kiểm soát. [CD][R24], [IaC workflow][R25]

#### Câu 90. Vì sao pipeline xanh chưa đủ kết luận deploy thành công?

Pipeline có thể chỉ kiểm tra build hoặc service stable, bỏ qua nghiệp vụ quan trọng. Trong repo, post-deploy workflow có nhánh báo lỗi bằng echo thay vì fail; thiếu URL còn có thể bỏ qua kiểm tra. Em cần biết từng check thực sự xác nhận gì, chạy smoke test có kiểm tra kết quả và quan sát log/metric phù hợp. “Xanh” là trạng thái của các bước được thiết kế, không phải chứng nhận toàn hệ thống. [Post-deploy][R28], [smoke script][R29]

<a id="nhom-8"></a>
### Nhóm 8 — Giám sát, độ tin cậy và chi phí (91–100)

#### Câu 91. Log, metric và trace khác nhau thế nào?

Log ghi sự kiện có chi tiết; metric là số đo theo thời gian như CPU, số request/lỗi; trace nối các bước của một request xuyên thành phần. SageLMS có awslogs/CloudWatch và correlation ID ở gateway. Correlation ID hữu ích để liên hệ log, nhưng không tự tạo distributed tracing đầy đủ với spans và thời gian từng downstream. Khi lỗi, metric giúp thấy xu hướng, log/trace phù hợp giúp hiểu nguyên nhân. [Monitoring][R26], [gateway filters][R06]

<a id="cau-92"></a>
#### Câu 92. CloudWatch đang được cấu hình theo dõi gì?

Repo có log groups cho các service, retention 14 ngày, dashboard và alarms về lỗi target, unhealthy target, CPU/memory ECS và CPU RDS. Container Insights được bật ở cluster. Đây là cấu hình observability ban đầu; cần kiểm tra đúng namespace/dimensions, có dữ liệu thật và đúng phạm vi metric. [Phần giới hạn](#gioi-han) ghi nhận nghi vấn ARN suffix khiến một số ALB metrics không khớp, nên không nói mọi alarm đã được thử thành công. [Monitoring][R26], [cluster][R15]

#### Câu 93. Alarm có ngưỡng rồi thì còn cần chú ý gì?

Cần hiểu statistic, period, số kỳ đánh giá, dimensions, xử lý missing data và nơi nhận cảnh báo. Ví dụ alarm target 5xx trong repo dùng Sum lớn hơn 10 cho từng kỳ 60 giây, đánh giá hai kỳ; không phải đơn giản “tổng hai phút lớn hơn 10”. Ngoài việc tạo alarm, cần kiểm tra có datapoint, subscription được xác nhận và cảnh báo thử đến đúng người trong môi trường cho phép. [Alarm configuration][R26]

#### Câu 94. Correlation ID giúp debug thế nào?

Nó là định danh để liên hệ các sự kiện thuộc cùng request. Gateway SageLMS giữ hoặc tạo `X-Correlation-Id` rồi truyền tiếp. Khi người dùng báo lỗi, nếu ứng dụng thực sự ghi ID đó vào log, có thể tìm các dòng liên quan thay vì chỉ đoán theo thời gian. Không tự khẳng định mọi service đều log ID hoặc có đầy đủ trace chỉ vì gateway gắn header. [CorrelationIdFilter trong gateway][R06]

#### Câu 95. CPU cao có nghĩa phải tăng cấu hình ngay không?

Không. Em xem CPU tăng trong bao lâu, request có tăng không, latency/error có xấu đi không và có thay đổi gần thời điểm đó không. Có thể do tải hợp lệ, vòng lặp lỗi, GC hoặc task khởi động. Tăng tài nguyên có thể giảm tác động tạm thời nếu được phép, nhưng vẫn cần tìm bottleneck. Với gateway autoscaling, còn kiểm tra đã chạm max tasks hay chưa và downstream có chịu được số kết nối tăng không.

#### Câu 96. Health check khác smoke test thế nào?

Health check thường nhỏ, lặp lại thường xuyên để hỗ trợ điều phối. Smoke test kiểm tra một số luồng trọng yếu sau triển khai, ví dụ đăng nhập rồi xem khóa học bằng tài khoản test được cấp. AI `/health` chỉ trả trạng thái cơ bản nên không chứng minh gọi Gemini được. Một smoke test tốt phải đánh giá status/body phù hợp và làm quy trình thất bại khi tiêu chí không đạt, tránh chỉ in thông báo rồi kết thúc thành công. [AI][R17], [smoke][R29]

#### Câu 97. RTO và RPO là gì?

RTO là mục tiêu thời gian khôi phục dịch vụ sau gián đoạn; RPO là mức mất dữ liệu chấp nhận được, thường biểu diễn theo thời gian. Ví dụ mục tiêu RPO 15 phút có nghĩa phải có khả năng phục hồi dữ liệu gần thời điểm lỗi trong giới hạn đó, không chỉ đặt backup retention 7 ngày. SageLMS chưa có số đo diễn tập trong lần khảo sát này; không đưa ra cam kết RTO/RPO đã đạt. Fresher cần giải thích mục tiêu và cách đo.

#### Câu 98. Chi phí dự án đến từ những nhóm nào?

Compute tasks, database, Redis, ALB, NAT, interface endpoints, storage, logs và data transfer đều có thể góp phần. Gemini có chi phí theo dịch vụ/gói sử dụng bên ngoài AWS cần tính riêng. Em lập danh sách theo tài nguyên thực, thời gian chạy, lượng dữ liệu và Region, rồi dùng số liệu giá/hóa đơn hiện hành để ước tính. Tài liệu này không đưa hóa đơn giả hoặc số tiết kiệm chưa đo. [Danh mục IaC][R10]

#### Câu 99. Dừng ECS và RDS có đưa chi phí về 0 không?

Không. Script giảm task/dừng RDS không xóa các tài nguyên như ALB, NAT, Redis, interface endpoints và storage. RDS dừng tạm còn có giới hạn thời gian và chi phí lưu trữ như đã nêu ở [phần chi phí](#monitoring-chi-phi). Ngoài ra cần xem autoscaling có làm desired count thay đổi không; script chưa chứng minh đã suspend các chính sách. Em kiểm tra từng tài nguyên thay vì tin dòng thông báo “stopped” là toàn account không còn phí. [Script][R27]

#### Câu 100. Em tối ưu chi phí mà không làm hỏng hệ thống thế nào?

Em bắt đầu bằng đo usage và phân loại môi trường, rồi chọn thay đổi có phạm vi nhỏ: right-size tài nguyên sau đo, giảm log/image lưu không cần thiết, hoặc lịch hoạt động cho lab nếu phù hợp. Mỗi thay đổi cần biết tác động đến độ sẵn sàng và dữ liệu, có cách kiểm tra/quay lại. Không giảm backup hoặc mở database public chỉ để tiện. Các hướng này là quy trình đề xuất, không phải mức tiết kiệm đã được chứng minh trong SageLMS.

<a id="nhom-9"></a>
### Nhóm 9 — Ứng dụng, xác thực và AI (101–110)

#### Câu 101. Authentication và authorization khác nhau thế nào?

Authentication xác định người gọi là ai; authorization quyết định người đó được làm gì. JWT hợp lệ giúp xác thực danh tính, nhưng một student vẫn không được sửa khóa học của instructor. SageLMS có RBAC tại gateway và kiểm tra ownership/enrollment ở business service. Không lấy “đăng nhập thành công” làm bằng chứng có quyền với mọi tài nguyên. [Gateway][R06], [course][R07]

#### Câu 102. JWT có những phần gì và có được mã hóa không?

JWT dạng ký thường gồm header, payload và signature. Header mô tả thuật toán/loại token, payload chứa claims, signature giúp bên có cơ chế xác minh phát hiện chỉnh sửa. Payload có thể đọc được nên không đặt password/API key vào đó. SageLMS phát JWT HMAC chứa subject, email, roles, thời hạn và ở code mới có `jti`. Cần bảo vệ signing secret và kiểm tra claims phù hợp ở bên nhận. [JwtService][R04]

#### Câu 103. Vì sao cần cả access token và refresh token?

Access token phục vụ API trong thời hạn ngắn hơn, refresh token dùng xin bộ token mới để người dùng không đăng nhập lại quá thường xuyên. Trong repo mặc định là 30 phút và 7 ngày; refresh token lưu hash trong DB và có rotation. Refresh token có thời hạn dài nên cần bảo vệ kỹ. Thu hồi refresh token ngăn lấy token mới nhưng không tự làm một access token đã phát hết hạn ngay. [AuthService][R03], [auth config][R18]

#### Câu 104. Logout hiện đã thu hồi JWT hoàn toàn chưa?

Chưa thể khẳng định end-to-end. Backend mới có endpoint logout, ghi `jti` vào Redis blacklist và gọi thu hồi refresh tokens; gateway có filter kiểm tra. Nhưng frontend hiện chỉ xóa localStorage, chưa gọi endpoint đó. Cấu hình secret/Redis và transaction của nhánh logout còn cần kiểm chứng. Cách nói đúng là “đã có implementation backend cho thu hồi, luồng tích hợp còn cần xác minh”, không nói bấm logout đã vô hiệu mọi token. [Auth][R03], [frontend][R05], [filters][R06]

#### Câu 105. Vì sao gateway phải xóa header user do client tự gửi?

Client không được tự quyết định mình là user nào hoặc có role admin. Nếu backend tin trực tiếp `X-User-Id`/`X-User-Roles` từ Internet, kẻ gọi API có thể giả mạo. Gateway SageLMS loại các header context tương ứng và thêm lại theo token đã xác thực. Backend vẫn cần bảo vệ đường gọi trực tiếp và kiểm tra quyền nghiệp vụ; shared header không phải cơ chế nhận dạng mạnh nếu secret hoặc đường mạng bị lộ. [UserContextHeaderFilter][R06]

#### Câu 106. CORS là gì? CORS có thay authorization được không?

CORS là cơ chế để trình duyệt kiểm soát việc JavaScript từ một origin truy cập response của origin khác. Nó không ngăn mọi client như curl gọi API, nên không thay xác thực hay phân quyền. Gateway có danh sách origin cho local và domain dự án. Nếu trình duyệt lỗi nhưng curl được, em kiểm tra preflight, origin và headers; nếu user không có quyền thì sửa CORS không giải quyết đúng vấn đề. [SecurityConfig][R32]

#### Câu 107. Lưu token trong localStorage có rủi ro gì?

JavaScript cùng origin có thể đọc localStorage; nếu ứng dụng có XSS, token có nguy cơ bị lấy. Đây là cách frontend đang dùng, không được mô tả là token đã nằm trong HttpOnly cookie. Hướng khác như cookie HttpOnly cũng có các yêu cầu riêng về CSRF, SameSite và kiến trúc auth. Fresher chỉ cần nhận ra tradeoff, bảo vệ đầu vào/đầu ra và tránh lưu hoặc log secret bừa bãi. [AuthContext và Axios][R05]

#### Câu 108. AI tutor lấy kiến thức từ đâu? Có phải RAG không?

Nó lấy lịch sử hội thoại từ DB và dữ liệu khóa học/thử thách từ API nội bộ, định dạng thành context rồi gọi Gemini. Nếu dùng từ RAG theo nghĩa rất rộng là bổ sung thông tin truy xuất thì dễ gây hiểu nhầm; em nói cụ thể “context-enriched chat qua API”. Repo chưa có embedding/vector search pipeline, nên không ghi “RAG dùng pgvector đã hoàn thiện”. Quan trọng là mô tả đúng đường dữ liệu và quyền truy cập. [Learning context][R17c], [chatbot][R17a]

#### Câu 109. Nếu Gemini chậm hoặc lỗi thì ảnh hưởng gì?

Luồng AI có thể trả lỗi hoặc chậm trong khi các nghiệp vụ khác vẫn có thể hoạt động, tùy tài nguyên và phụ thuộc chung. Em kiểm tra context API, cấu hình model/key, đường ra mạng và response của nhà cung cấp trước khi quy kết lỗi model. `/health` hiện không đủ xác nhận Gemini. Hướng cải thiện có thể là timeout phù hợp, giới hạn đồng thời, thông báo lỗi rõ và retry chọn lọc; không nói đã có circuit breaker nếu code chưa có. [AI main/context][R17]

#### Câu 110. Rate limiting mới trong dự án hoạt động thế nào?

Gateway tăng Redis counter theo user/IP và bucket phút; request vượt giới hạn trả `429` kèm header hướng dẫn. Code đặt ngưỡng 10 cho AI chat và 30 cho nhóm khác, bỏ qua một số public routes. Đây là fixed window, không phải sliding window thực sự; key còn dùng chung giữa các nhóm. Rate limit không thay quota nhà cung cấp, bảo vệ DDoS đầy đủ hay kiểm tra quyền; cần test cả biên phút và Redis mất kết nối. [RateLimitFilter][R06]

<a id="nhom-10"></a>
### Nhóm 10 — Linux và xử lý sự cố cơ bản (111–120)

#### Câu 111. Em thường dùng những lệnh Linux nào để kiểm tra ứng dụng?

`pwd`, `ls` và `rg` để định vị/tìm thông tin; `ps` để xem process; `ss -lnt` để xem cổng TCP đang lắng nghe; `df -h` để xem filesystem; `free -m` để xem bộ nhớ; `curl` để kiểm tra HTTP. Trong container tối giản có thể thiếu các lệnh này và Fargate không phải máy EC2 để SSH tùy ý. Khi đó ưu tiên ECS events/CloudWatch và công cụ được môi trường cho phép, không tự cài thêm vào production để debug.

<a id="cau-112"></a>
#### Câu 112. Website không truy cập được, em kiểm tra theo thứ tự nào?

Em ghi nhận URL, thời điểm, phạm vi người bị ảnh hưởng và lỗi cụ thể. Sau đó kiểm tra DNS/TLS, kết nối đến ALB, listener/rule, trạng thái target rồi task/log ứng dụng. Nếu web được mà API không được, tách hai target groups và route tương ứng. Em không restart hoặc sửa nhiều lớp cùng lúc trước khi có bằng chứng; một phép thử nhỏ đúng chỗ giúp khoanh vùng nhanh hơn thay đổi ngẫu nhiên.

#### Câu 113. Phân biệt nhanh các HTTP status thường gặp như thế nào?

`400`: request không hợp lệ; `401`: cần xác thực hoặc token không được chấp nhận; `403`: bị từ chối quyền; `404`: không tìm thấy route/tài nguyên; `429`: quá giới hạn; `500`: lỗi server; `502/503/504`: có thể liên quan gateway/upstream, khả năng phục vụ hoặc timeout. Không suy ra nguyên nhân duy nhất từ mã: cần xác định thành phần nào tạo response, xem body/log và request ID. Rate limiter mới của SageLMS có nhánh trả `429`. [Gateway][R06]

<a id="cau-114"></a>
#### Câu 114. ECS task không khởi động được thì em xem gì?

Em xem service events, stopped reason và container exit code trước, rồi phân loại: pull image, lấy secret, khởi động ứng dụng hay health check. Tiếp theo kiểm tra image/tag, execution role, endpoints/NAT, secret reference và log ứng dụng theo nhóm lỗi. Không thấy log có thể do container chưa chạy đến bước ghi log, không chứng minh app không có lỗi. Em chỉ sửa lớp được bằng chứng chỉ ra và trong quyền được giao.

<a id="cau-115"></a>
#### Câu 115. Backend không kết nối RDS thì em kiểm tra gì?

Em kiểm tra DB đang available không, endpoint/port/db name, DNS và SG từ task đến RDS. Sau đó xem credential reference, DB user/schema, TLS và lỗi cụ thể như timeout hay authentication failed. Timeout thiên về đường kết nối nhưng không đủ kết luận; password authentication failed cho thấy đã tới được một DB server. Không mở `5432` cho `0.0.0.0/0` chỉ để thử, vì mở rộng rủi ro và có thể không xử lý đúng nguyên nhân. [SG][R11b], [RDS][R19]

#### Câu 116. API qua gateway lỗi 403 dù JWT hợp lệ thì sao?

Em phân biệt RBAC ở gateway, ownership/enrollment tại service và shared-secret kiểm tra nguồn gọi. Trong SageLMS, một số secret injection giữa IaC/code chưa đồng bộ nên đây là giả thuyết cần đối chiếu, không kết luận ngay user sai role. Kiểm tra route, claims đã che dữ liệu nhạy cảm, tên biến cấu hình và log từ đúng lớp. Không sửa role thành admin để che một lỗi cấu hình nội bộ. [Filters][R06], [dev][R10], [course][R07]

<a id="cau-117"></a>
#### Câu 117. Upload S3 báo AccessDenied, em xử lý thế nào?

Em xác định lỗi phát sinh khi gọi S3 hay KMS, kiểm tra task role thực sự gắn cho content, action/resource policy và bucket/key được gọi. Đồng thời xem bucket policy, key policy và các lớp deny áp dụng nếu có. Execution role pull image không phải role upload file của code. Em không cấp `AdministratorAccess` để “cho chạy trước”; đối chiếu đúng quyền thiếu rồi đề xuất thay đổi có phạm vi nhỏ. [IAM][R12], [S3 code][R08]

#### Câu 118. Giao diện vẫn gọi API URL cũ sau deploy có thể do đâu?

Frontend Vite đưa biến `VITE_*` vào build; Dockerfile web nhận `VITE_API_URL` ở build stage. Chỉ đổi environment của container Nginx đã chạy không tự viết lại JavaScript bundle. Em kiểm tra build arguments, image digest và request URL trong trình duyệt, đồng thời xem cache asset. Đây là ví dụ phải phân biệt build-time với runtime configuration. Nginx web trong repo phục vụ SPA; ALB đảm nhiệm phân route API. [Web Dockerfile/Nginx][R01]

<a id="cau-119"></a>
#### Câu 119. Gateway bắt đầu lỗi sau khi thêm Redis thì em kiểm tra gì?

Em xác định route lỗi và xem log Redis của Gateway, rồi kiểm tra host/port mà process thực sự nhận. Trên Compose, kiểm tra DNS tên service `redis` từ mạng container. Trên ECS, kiểm tra task definition đang chạy, ElastiCache endpoint, DNS và SG. IaC AWS cấp endpoint cho cả Gateway và Auth. Nếu chỉ nhánh logout lỗi, em lần từ request phía UI tới Auth, thao tác ghi Redis và filter đọc blacklist. [Gateway][R06] · [AuthService][R03] · [AWS dev][R10] · [Mock Redis](#mock-redis)

#### Câu 120. Làm sao chứng minh đã xử lý xong một lỗi?

Em tái hiện được vấn đề trước hoặc có bằng chứng đủ rõ, thực hiện thay đổi được phép rồi chạy lại đúng tình huống cùng các kiểm tra lân cận. Ghi lại status/log/metric trước và sau, xác nhận không còn tác động người dùng trong phạm vi kiểm tra. “Không thấy báo lỗi nữa” hoặc “task running” chưa đủ nếu nghiệp vụ vẫn hỏng. Xem [các bài mock](#mock-troubleshoot) để luyện xác nhận phục hồi theo từng tình huống.

<a id="nhom-11"></a>
### Nhóm 11 — PM, cách làm việc và hướng phát triển (121–130)

<a id="cau-121"></a>
#### Câu 121. Phần nào trong dự án do em tự làm?

Em cần trả lời theo đóng góp thật: phần nhận yêu cầu, file/module thay đổi, quyết định đã đưa ra, cách kiểm tra và kết quả. Nếu dùng template hoặc được hỗ trợ, em nói rõ phần tái sử dụng và phần mình hiểu/chịu trách nhiệm. Mẫu: “Em phụ trách [phạm vi thật], thay đổi [artifact], kiểm tra bằng [bằng chứng]. Phần [khác] em mới đọc hoặc phối hợp.” Tài liệu này không xác nhận thay quyền tác giả hay công việc cá nhân của bạn.

#### Câu 122. Vì sao chọn kiến trúc này thay vì giải pháp đơn giản hơn?

Em liên hệ mục tiêu: học triển khai nhiều service, tách runtime Java/Python và sử dụng managed services. Sau đó thừa nhận overhead network, CI/CD, chi phí nền và vận hành. Nếu là sản phẩm nhỏ ngân sách thấp, em sẽ cân nhắc phương án đơn giản hơn dựa vào yêu cầu thật. Một câu trả lời tốt không cần bảo vệ mọi quyết định cũ bằng mọi giá; cần hiểu lý do và khi nào quyết định đó không còn phù hợp.

<a id="cau-123"></a>
#### Câu 123. Hãy kể một khó khăn em đã gặp và cách giải quyết.

Dùng STAR: Situation là bối cảnh, Task là nhiệm vụ, Action là các bước bạn thực sự làm, Result là kết quả có bằng chứng. Nếu chưa có sự cố triển khai thật, hãy kể bài kiểm tra/local investigation thật, ghi rõ phạm vi việc mình đã làm. Mẫu: “Em thấy [triệu chứng], đối chiếu [log/config], xác định [nguyên nhân], thực hiện [thay đổi], kiểm tra lại bằng [kết quả].” Nêu điều học được, không chỉ tên lệnh.

#### Câu 124. Nếu PM yêu cầu deploy gấp, em làm gì?

Em làm rõ thay đổi, môi trường, ảnh hưởng và deadline; dùng quy trình kiểm tra tối thiểu theo rủi ro, xác định artifact và cách phục hồi trước deploy. Nếu cần bỏ qua một gate, phải báo rủi ro và xin quyết định từ người có quyền theo quy trình, không tự tắt bảo mật. Em cập nhật ngắn: đã xác minh gì, còn nguy cơ nào, lựa chọn nào khả thi. Gấp không có nghĩa được tạo tài nguyên ngoài phạm vi hoặc sửa production tùy ý.

#### Câu 125. Em ưu tiên cải thiện gì trước khi dùng production?

Em ưu tiên khả năng truy cập đúng và bảo vệ dữ liệu trước: kiểm chứng secret/Redis/authorization, TLS phù hợp, backup/restore và bảo vệ xóa. Tiếp theo làm deployment có artifact xác định, smoke test thật sự fail khi lỗi và monitoring có dữ liệu/cảnh báo thử. Sau đó quyết định HA/capacity theo yêu cầu và ngân sách. Đây là thứ tự đề xuất dựa vào các khoảng trống đã thấy, không phải kế hoạch đã được áp dụng. [Các giới hạn](#gioi-han)

<a id="cau-126"></a>
#### Câu 126. Khi có sự cố, em báo PM như thế nào?

Em nói tác động và bằng chứng trước: chức năng nào bị ảnh hưởng, bắt đầu lúc nào, phạm vi biết được, đang kiểm tra gì và khi nào cập nhật tiếp. Phân biệt nguyên nhân đã xác nhận với giả thuyết. Ví dụ giả định: “Trang web mở được nhưng API khóa học lỗi; em đang kiểm tra gateway/downstream. Chưa đủ bằng chứng kết luận database lỗi.” Không đưa ETA chắc chắn khi chưa biết, nhưng cần giữ nhịp cập nhật và báo blocker rõ.

#### Câu 127. PM hỏi dự án phục vụ được bao nhiêu người dùng, em trả lời sao?

Nếu chưa load test thì em nói chưa có số liệu để cam kết. Số tasks và CPU chỉ là cấu hình ban đầu, không tự đổi thành lượng user. Muốn đo cần xác định kịch bản, tỷ lệ request, dữ liệu, số user đồng thời, p95 latency, error rate và bottleneck; AI chat còn chịu giới hạn nhà cung cấp. Em có thể trình bày cách đo dự kiến, không tự đưa con số đẹp vào CV.

#### Câu 128. Nếu không biết câu trả lời kỹ thuật thì em làm gì?

Em nêu phần mình biết, chỉ rõ phần chưa chắc và cách xác minh bằng tài liệu chính thức, cấu hình hoặc phép thử nhỏ. Ví dụ: “Em hiểu execution role khác task role; với lỗi cụ thể này em cần xem action bị từ chối và role đang gắn.” Trung thực không có nghĩa trả lời mỗi “em không biết”; Fresher có thể thể hiện cách suy luận và học có kiểm chứng mà không đoán thành sự thật.

#### Câu 129. Vì sao không chuyển luôn sang Kubernetes/EKS?

Kubernetes có hệ sinh thái và khả năng điều phối rộng, nhưng kéo theo thêm khái niệm và trách nhiệm vận hành. Repo AWS hiện dùng ECS/Fargate; chưa có yêu cầu chứng minh cần chuyển. Em sẽ đánh giá năng lực nhóm, tính di động, networking, vận hành và chi phí trước. Biết một công nghệ phổ biến không phải lý do đủ để thay nền tảng đang phục vụ mục tiêu học hoặc sản phẩm phù hợp.

#### Câu 130. Bài học lớn nhất và bước học tiếp theo của em là gì?

Em học được phải nối kiến thức thành luồng: network cho đường đi, IAM cho quyền AWS, application authorization cho quyền nghiệp vụ, CI/CD cho phát hành và monitoring cho bằng chứng. Bước tiếp theo là tự kiểm chứng một luồng nhỏ từ source đến runtime, luyện Linux/network và ghi lại các sự cố thật. Em ưu tiên hiểu sâu phần đã đưa vào CV, sau đó mới mở rộng sang HA, load test hoặc orchestration nâng cao.

<a id="phu-luc-ky-thuat"></a>
## Phụ lục B. Kiến trúc chi tiết, bằng chứng và thuật ngữ

- [Cách đọc bằng chứng](#huong-dan) · [Chín thành phần](#tong-quan) · [Luồng nghiệp vụ](#luong) · [AWS và triển khai](#ha-tang)
- [Giới hạn và các điểm cần kiểm chứng](#gioi-han) · [Thuật ngữ](#tu-dien) · [Nguồn và kết quả kiểm thử](#nguon)

<a id="huong-dan"></a>
### B.1. Cách học và cách hiểu bằng chứng

Mỗi câu trả lời là mẫu để hiểu và diễn đạt lại, không phải kịch bản phải đọc nguyên văn. Với câu kỹ thuật, hãy tập trả lời theo thứ tự: **nó là gì → giải quyết việc gì → SageLMS dùng ra sao → giới hạn hoặc đánh đổi**. Một câu trả lời 45–90 giây, có ví dụ đúng, thường hữu ích hơn việc kể nhiều tên dịch vụ.

Tài liệu sử dụng ba mức thông tin:

- **Có trong mã nguồn/cấu hình:** có file hoặc luồng thực thi đối chiếu được; độ tin cậy cao về trạng thái repository.
- **Suy luận từ cấu hình:** hệ quả hợp lý nhưng cần triển khai/đo đạc để xác nhận; ví dụ một NAT tạo phụ thuộc vào một AZ.
- **Chưa xác minh:** trạng thái tài nguyên AWS, DNS hiện tại, hóa đơn, tải thực tế, thời gian phục hồi, quyền đóng góp cá nhân. Không chuyển các thông tin này thành thành tích đã đạt.

Phần khảo sát đã xem các nhóm mã ứng dụng, migration, Docker, IaC AWS, workflow, script vận hành và tài liệu kiến trúc. Không coi dependency tải về, build output, ảnh minh họa hay tài liệu kế hoạch cũ là bằng chứng một tính năng đang hoạt động. Khi README khác implementation, phần giải thích dưới đây ưu tiên code/config đang được dùng.

Ưu tiên học: nhóm 1–6 trước; tiếp theo CI/CD, monitoring và troubleshooting; cuối cùng luyện câu hỏi PM. Những lưu ý như dimension CloudWatch hay secret nội bộ không phải kiến thức phải thuộc lòng của Fresher, nhưng là ví dụ tốt về thói quen kiểm chứng cấu hình.

<a id="tong-quan"></a>
### B.2. Toàn cảnh dự án

#### B.2.1. SageLMS giải quyết bài toán gì?

SageLMS là hệ thống quản lý học tập: người học đăng ký, tham gia khóa học, xem nội dung, làm bài đánh giá/thử thách và trao đổi với AI tutor. Giảng viên quản lý nội dung và việc đánh giá; quản trị viên quản lý người dùng và duyệt giảng viên. Giá trị Cloud của dự án nằm ở việc đóng gói ứng dụng, kết nối các dịch vụ, lưu dữ liệu bền vững, triển khai có kiểm soát và quan sát vận hành.

Ba vai trò chính là `STUDENT`, `INSTRUCTOR`, `ADMIN`. UI có trang bảo vệ theo trạng thái đăng nhập/vai trò, nhưng quyền truy cập phải được kiểm tra ở backend; ẩn một nút trên UI không bảo vệ API. Nguồn: [giao diện và routing][R01], [xác thực][R03].

#### B.2.2. Danh mục thành phần

| Thành phần | Công nghệ/cổng trong container | Trách nhiệm và mức hoàn thiện |
| --- | --- | --- |
| `web` | React, TypeScript, Vite; Nginx `8080` khi đóng gói | Giao diện đăng nhập, khóa học, đánh giá, AI, quản trị |
| `gateway` | Spring Cloud Gateway, Java; `8080` | Route API, JWT/RBAC, user context; có thêm Redis blacklist và rate limiter |
| `auth-service` | Spring Boot, Java; `8081` | Người dùng, đăng nhập/refresh token, duyệt giảng viên, thông báo, audit quản trị |
| `course-service` | Spring Boot, Java; `8082` | Khóa học, quyền sở hữu, đăng ký học và phê duyệt |
| `content-service` | Spring Boot, Java; `8083` | Bài học, nội dung, upload/tải PDF qua local storage hoặc S3 |
| `progress-service` | Spring Boot, Java; `8084` | Mới có khung ứng dụng/entity/migration; chưa có luồng API tiến độ hoàn chỉnh |
| `assessment-service` | Spring Boot, Java; `8085` | Bài đánh giá trong khóa học, câu hỏi, lượt làm, chấm điểm |
| `challenge-service` | Spring Boot, Java; `8086` | Thử thách, bộ câu hỏi, lượt làm, kết quả/bảng xếp hạng |
| `ai-tutor-service` | FastAPI, Python; `8087` | Hội thoại, lấy ngữ cảnh học tập qua API, gọi Gemini |

Đếm chính xác: **9 đơn vị triển khai = 1 frontend + 1 gateway + 7 dịch vụ nghiệp vụ**. Trong backend có 7 ứng dụng Java, tính cả gateway, và 1 ứng dụng Python. Không nên nói “9 microservice nghiệp vụ đã hoàn chỉnh”. Cùng cổng `8080` ở web và gateway không xung đột vì chúng chạy trong môi trường mạng container/task riêng. Nguồn: [khai báo các ECS service][R10].

Java được nhắm tới phiên bản 17 trong cấu hình build/container. Không phải mọi module dùng cùng Spring Boot: `auth-service` khai báo `4.0.6`, các module Java còn lại được khảo sát khai báo `3.5.14`. Đây là phiên bản trong repo, không phải lời khuyên chọn phiên bản mới nhất.

#### B.2.3. Sơ đồ đường đi chính

```text
Trình duyệt
    |
    | HTTPS, khi listener/certificate tương ứng được cấu hình
    v
Public ALB — public subnets, 2 AZ
    |
    +-- đường dẫn /api/* --> Gateway ở private app subnet
    |                           |
    |                           +--> Auth / Course / Content
    |                           +--> Assessment / Challenge / AI
    |                           `--> Progress: route hiện đang comment
    |
    `-- đường dẫn còn lại --> Web Nginx ở private app subnet

Backend -- kết nối SQL --> RDS PostgreSQL, private data subnets
Content -- AWS SDK -----> S3 materials, dùng IAM task role
AI ------ API nội bộ --> Course / Content / Assessment / Challenge
AI ------ HTTPS -------> Gemini bên ngoài AWS, đường ra NAT

Hỗ trợ: ECR, Secrets Manager, KMS, CloudWatch, SNS, VPC endpoints
Redis: gateway kiểm tra blacklist/rate limit; auth có code ghi blacklist
```

Sơ đồ thể hiện ý định và đường nối trong code/IaC, không chứng minh mọi kết nối đang thành công. Service Connect hỗ trợ kết nối bằng tên/alias giữa ECS services trong namespace; không nên coi mọi alias là một DNS record private thông thường có thể phân giải ở bất kỳ máy nào. Nguồn: [gateway][R02], [ALB][R13], [ECS service][R14], [AWS Service Connect](https://docs.aws.amazon.com/AmazonECS/latest/developerguide/service-connect.html).

#### B.2.4. Bản đồ thư mục để tự đọc lại

```text
apps/web/                         Frontend, Dockerfile và Nginx
services/gateway/                 Routing và bảo mật tại gateway
services/*-service/               Business API, entity, migration, test
services/ai-tutor-service/         FastAPI, SQLAlchemy, Gemini, context
infra/docker/                    Môi trường Docker Compose local
infra/aws/opentofu/bootstrap/     Backend lưu state và cơ chế khóa
infra/aws/opentofu/modules/       Module network, IAM, ECS, RDS, ...
infra/aws/opentofu/envs/dev/       Ghép module, thông số môi trường dev
.github/workflows/                CI, deploy ứng dụng, plan/apply IaC
scripts/aws/                     Script kiểm tra, triển khai, quản lý chi phí
docs/                            Tài liệu hiện tại lẫn kế hoạch lịch sử
```

<a id="luong"></a>
### B.3. Các luồng nghiệp vụ cần kể được

#### B.3.1. Đăng nhập và làm mới token

1. React gọi API đăng nhập qua ALB rồi gateway đến auth-service.
2. Auth kiểm tra tài khoản, mật khẩu đã hash và trạng thái hoạt động. Đăng ký giảng viên có bước chờ duyệt; không đồng nghĩa đăng ký xong đã có toàn quyền.
3. Auth tạo access token JWT, ký HMAC; cấu hình mặc định access token sống 30 phút, refresh token 7 ngày.
4. Refresh token là chuỗi ngẫu nhiên; DB lưu bản SHA-256 của token, không lưu nguyên token theo luồng này.
5. Frontend hiện lưu token và user trong `localStorage`. Axios gắn `Authorization: Bearer ...` vào request phù hợp.
6. Khi gặp `401`, interceptor thử refresh, phối hợp các request chờ và giới hạn retry. Refresh thành công sẽ thu hồi refresh token cũ, phát token mới.
7. Logout phía frontend hiện xóa dữ liệu local. Không có cơ sở nói thao tác này lập tức vô hiệu mọi access token ở server.

Điểm cần hiểu: chữ ký JWT chống sửa nội dung, không che giấu payload. Bản mới có JWT `jti`, backend `/auth/logout`, service ghi blacklist Redis với TTL bằng thời hạn token còn lại và gateway kiểm tra blacklist. Nhưng frontend chưa gọi endpoint logout này, nên phải phân biệt **có code thu hồi ở backend** với **nút logout đã thu hồi token end-to-end**. Nguồn: [AuthService][R03], [JWT auth][R04], [frontend auth][R05], [gateway filters][R06].

#### B.3.1a. Redis rate limiting và blacklist mới được bổ sung

Gateway dùng Redis reactive để tăng counter theo key `rate:<identifier>:<epoch_minute>`, hết hạn sau 65 giây khi tạo counter. Ngưỡng trong code là 10 request/phút cho đường dẫn bắt đầu `/api/v1/ai/chat`, 30 cho nhóm còn lại; các đường dẫn public được liệt kê và actuator được bỏ qua. Vượt ngưỡng trả `429`. Dù comment/commit gọi là sliding window, implementation chia bucket theo phút nên cần gọi chính xác là **fixed-window counter**. Key không tách nhóm AI và non-AI, vì vậy không nên mô tả đây là hai quota độc lập hoàn toàn.

Blacklist dùng key `blacklist:<jti>`. Gateway có code đọc key, Auth có code ghi khi gọi logout. IaC AWS tại `1670e0a` truyền `REDIS_HOST` và `REDIS_PORT` cho cả Gateway và Auth. Docker Compose thiếu phần khai báo hai biến này trong cấu hình của hai container. Blacklist filter đọc `app.jwt.secret`, còn JWT decoder đọc property khác. Nhánh logout bắt lỗi ghi blacklist. Cần kiểm tra cả luồng thu hồi token và hành vi khi Redis lỗi. [Gateway filters][R06] · [AuthService][R03] · [AWS dev][R10] · [Docker Compose](../infra/docker/docker-compose.yml#L70)

#### B.3.2. Một request xem khóa học/bài học

Gateway kiểm tra JWT, áp quy tắc vai trò theo route và loại các header user context do client tự gửi. Sau đó gateway chèn context lấy từ token cùng dấu hiệu/secret của gateway. Service nghiệp vụ vẫn phải kiểm tra quyền cụ thể: ai sở hữu khóa học, ai đã đăng ký, nội dung có được xuất bản hay không.

Content-service gọi course-service để kiểm tra ownership hoặc quyền xem nội dung. Đây là HTTP đồng bộ, không phải message queue. Nếu không kiểm tra được quyền, một số nhánh từ chối truy cập thay vì tự cho qua. Course-service có nhánh gọi auth để lấy thông tin người dùng/gửi thông báo theo kiểu best effort: lỗi downstream có thể bị bỏ qua, nên không bảo đảm thông báo luôn đến. Nguồn: [gateway filters][R06], [course][R07], [content][R08].

#### B.3.3. Upload và tải PDF

Người có vai trò phù hợp gửi multipart upload đến content-service. Implementation S3 kiểm tra file rỗng, kích thước tối đa **25 MiB**, phần mở rộng/MIME PDF, sinh tên UUID và lưu object dưới prefix `content/`. S3 client sử dụng chuỗi credential mặc định của AWS SDK; trên ECS, quyền ứng dụng đến từ task role dành cho content.

Bucket cấu hình private, versioning và SSE-KMS. API trả đường dẫn ứng dụng dạng `/content/files/<uuid>.pdf`; frontend dùng nó qua base API tương ứng. Khi tải, server lấy toàn bộ object vào bộ nhớ rồi trả dữ liệu. **Chưa phải presigned URL hoặc streaming thực sự**. Kiểm tra MIME/đuôi file không phải quét mã độc hay xác thực hoàn toàn cấu trúc PDF.

Lưu ý phân quyền: endpoint tải file kiểm tra tên file, nhưng tại endpoint này chưa thấy đối chiếu file với quyền trên bài học/khóa học. Gateway vẫn yêu cầu xác thực; vì vậy không gọi đây là “file công khai”, cũng không khẳng định đã có phân quyền tài liệu đến từng người. Nguồn: [content storage/controller][R08], [S3 IaC][R16], [IAM][R12].

#### B.3.4. Làm bài đánh giá và thử thách

Assessment quản lý bài đánh giá gắn khóa học; challenge quản lý thử thách và bộ câu hỏi. Mã nguồn có câu hỏi trắc nghiệm và tự luận, lượt làm, câu trả lời và xử lý chấm điểm tương ứng. Trắc nghiệm có thể chấm tự động; tự luận có nhánh chấm của giảng viên. Một số migration bổ sung giới hạn lượt làm và mô hình bộ câu hỏi.

Không có bằng chứng về môi trường sandbox chạy mã của người dùng. Vì thế “challenge” ở đây không đồng nghĩa hệ thống chấm code kiểu online judge. Cũng không được lấy bảng thiết kế quiz cũ làm schema hiện tại. Nguồn: [assessment][R09a], [challenge][R09b].

#### B.3.5. Hội thoại với AI tutor

1. API xác thực context người dùng từ gateway, kiểm tra quyền sở hữu conversation.
2. Request có thể chọn ngữ cảnh khóa học hoặc thử thách; không chọn đồng thời cả hai.
3. AI-service gọi API nội bộ để lấy thông tin và nội dung liên quan, có timeout 5 giây ở lớp lấy context.
4. Nội dung context được định dạng, giới hạn ký tự; lịch sử gần đây được đưa vào prompt cùng câu hỏi.
5. Ứng dụng gọi Gemini qua LangChain, lưu tin nhắn người dùng và câu trả lời bằng SQLAlchemy/PostgreSQL; lỗi có xử lý rollback.

Đây là **chat có bổ sung ngữ cảnh từ API**. Chưa thấy pipeline chia nhỏ tài liệu → embedding → truy vấn vector → xếp hạng kết quả; không nên ghi “đã triển khai RAG bằng pgvector”. Có image PostgreSQL hỗ trợ pgvector ở local không chứng minh tính năng đó đã được dùng.

Hai điểm vận hành: `/health` của AI trả trạng thái cơ bản, không xác thực Gemini đang hoạt động; tên model mặc định trong Python khác giá trị đặt ở IaC, nên phải kiểm tra cấu hình runtime và model được nhà cung cấp hỗ trợ trước khi khẳng định. Prompt hiện có email/vai trò người dùng: cần cân nhắc giảm dữ liệu cá nhân gửi sang nhà cung cấp AI. Nguồn: [AI service][R17].

#### B.3.6. Dữ liệu nằm ở đâu?

| Schema | Dữ liệu chính | Cơ chế khởi tạo |
| --- | --- | --- |
| `auth` | Users, refresh token, notification, preference, admin audit | Flyway |
| `course` | Courses, enrollments | Flyway |
| `content` | Lessons | Flyway |
| `progress` | Lesson progress, hiện chủ yếu là khung dữ liệu | Flyway |
| `assessment` | Assessment, question set, question, choice, attempt, answer | Flyway |
| `challenge` | Challenge, question set, question, choice, attempt, answer | Flyway |
| `ai_tutor` | Conversations, messages | SQLAlchemy `create_all` khi khởi động |

Đây là **một RDS PostgreSQL dùng chung, phân chia schema**, không phải bảy RDS độc lập. IaC truyền cùng thông tin DB cho nhiều service; tách schema giúp tổ chức dữ liệu nhưng chưa tạo ranh giới quyền chặt bằng DB user riêng. Các service thường giữ UUID tham chiếu đối tượng của service khác; điều này không tự bảo đảm toàn vẹn xuyên dịch vụ như một foreign key nội bộ.

Theo migration/model được khảo sát có thể đếm 23 bảng nghiệp vụ, không tính bảng lịch sử Flyway; đây không phải kết quả truy vấn DB đang chạy. Để phỏng vấn Fresher, hiểu dữ liệu và quan hệ quan trọng hơn thuộc số bảng. AI có file `alembic.ini` nhưng luồng đang đọc dùng `create_all`, không đủ cơ sở nói đã vận hành Alembic migrations. Nguồn: migration tại [các services][R18] và [AI database][R17b].

<a id="ha-tang"></a>
### B.4. Hạ tầng AWS và triển khai

#### B.4.1. Network: tách public, application và data

| Hạng mục | Cấu hình trong repo | Ý nghĩa |
| --- | --- | --- |
| Region | `ap-southeast-1` | Môi trường được khai báo ở Singapore |
| VPC | `10.20.0.0/16` | Không gian địa chỉ riêng |
| Public subnets | `10.20.1.0/24`, `10.20.2.0/24` | ALB/NAT; route Internet qua IGW |
| Private app subnets | `10.20.11.0/24`, `10.20.12.0/24` | ECS tasks, không gán public IP; đường ra qua NAT |
| Private data subnets | `10.20.21.0/24`, `10.20.22.0/24` | RDS/Redis; không khai báo default route ra Internet |
| AZ | `ap-southeast-1a`, `ap-southeast-1b` | Trải subnet trên hai miền lỗi |
| NAT | Mặc định một NAT | Giảm số NAT nhưng tăng phụ thuộc vào AZ chứa NAT |

Security group của ALB nhận `80/443`; ECS nhận `8080` từ ALB, có rule nội bộ cùng SG cho `8080–8087`. RDS chỉ nhận `5432` từ ECS SG, Redis nhận `6379` từ ECS SG. Backend không mở trực tiếp các cổng nghiệp vụ ra Internet. Tuy nhiên các task cùng SG và egress rộng; chưa phải network segmentation riêng từng service. Nguồn: [network][R11a], [security groups][R11b].

VPC endpoints gồm interface endpoints cho ECR API, ECR Docker, Secrets Manager, CloudWatch Logs và gateway endpoint cho S3. S3 gateway endpoint không phải PrivateLink và endpoint này không có phí riêng; interface endpoint có mô hình phí khác, không được mặc định kết luận “thêm endpoint luôn rẻ hơn NAT”. Mục đích hiện tại là có đường truy cập dịch vụ AWS phù hợp từ private subnets. Nguồn: [endpoint module][R11c], [AWS gateway endpoints](https://docs.aws.amazon.com/vpc/latest/privatelink/gateway-endpoints.html).

#### B.4.2. Compute, load balancing và discovery

ECS quản lý task/service, Fargate cung cấp năng lực chạy container mà không cần tự vận hành EC2 host. Module task dùng `awsvpc`; task private không gán public IP. ALB có hai target groups chính: web với `/healthz`, gateway với `/actuator/health`; API rule khớp `/api/*`, còn lại về web.

HTTPS listener dùng certificate ARN đầu vào và chuyển HTTP sang HTTPS khi certificate được cấu hình. TLS kết thúc tại ALB; target dùng HTTP. Không gọi cấu hình này là TLS end-to-end. Repo không chứng minh certificate còn hợp lệ hoặc DNS hiện đang trỏ đúng ALB. Nguồn: [ALB][R13].

| Cấu hình dev | Giá trị | Cách hiểu đúng |
| --- | --- | --- |
| Gateway | `0.5 vCPU`, `1 GiB RAM` | Cấu hình tài nguyên, không phải mức sử dụng thực |
| Mỗi đơn vị còn lại | `0.25 vCPU`, `0.5 GiB RAM` | Có thể cần điều chỉnh theo Java heap/proxy/tải |
| Desired count mặc định | `1` mỗi service | Không đủ để nói từng service có replica ở hai AZ |
| Gateway autoscaling | CPU target `70%`, min `1`, max `3` | Chỉ gateway được bật ở cấu hình root đã khảo sát |
| Rolling deployment | minimum healthy `50%`, maximum `200%` | Không phải bằng chứng zero downtime |
| Fargate Spot | Cluster có khai báo capacity provider | Service dùng launch type Fargate; chưa chứng minh chạy Spot |

Nguồn: [dev composition][R10], [ECS service][R14], [ECS cluster][R15].

#### B.4.3. Storage, secret và IAM

RDS dùng PostgreSQL, instance `db.t4g.micro`, storage gp3 khởi điểm 20 GB và giới hạn autoscaling 50 GB; `multi_az = false`, `publicly_accessible = false`, encryption at rest bật, backup retention cấu hình 7 ngày. Có subnet ở hai AZ **không đồng nghĩa RDS Multi-AZ**. Redis được khai báo một node `cache.t4g.micro`; code mới dùng counter rate limit và blacklist, chưa thấy cache dữ liệu khóa học. Nguồn: [RDS][R19], [Redis][R20], [gateway filters][R06].

Ba nhóm quyền phải phân biệt:

- GitHub deployment role: pipeline nhận credential tạm thời qua OIDC, push ECR và yêu cầu cập nhật ECS.
- ECS task execution role: ECS sử dụng cho pull image, chuyển log và lấy secret được khai báo trong task definition.
- ECS task role: code trong container dùng gọi AWS API; content có role S3/KMS riêng.

Nguồn: [IAM trong dự án][R12], [AWS task execution role](https://docs.aws.amazon.com/AmazonECS/latest/developerguide/task_execution_IAM_role.html).

Secrets Manager chứa các secret DB/JWT/gateway/internal/Gemini được task tham chiếu; không đưa giá trị secret thật vào tài liệu học. Secret sinh bằng IaC có thể xuất hiện trong state dù output được đánh dấu sensitive. Backend state có S3 versioning, encryption, public access block và bảng DynamoDB để khóa; phải bảo vệ quyền đọc state. Nguồn: [bootstrap][R21], [secrets module][R22], [OpenTofu sensitive state](https://opentofu.org/docs/language/state/sensitive-data/).

#### B.4.4. CI/CD thực tế

```text
Pull request
  -> lọc thành phần thay đổi
  -> lint / test / build tùy thành phần
  -> scan secret, dependency, container, IaC và workflow

Push main có đường dẫn phù hợp, hoặc chạy CD thủ công
  -> nhận AWS role qua OIDC
  -> build image, gắn short-SHA và latest
  -> scan image (nhánh CD hiện không chặn theo kết quả lỗ hổng)
  -> push ECR
  -> ECS force-new-deployment
  -> chờ service stable

Workflow IaC riêng
  -> fmt / validate
  -> remote plan khi chạy thủ công
  -> apply nếu input apply=true
```

Điểm quan trọng: CD chưa đăng ký task definition mới pin vào SHA/digest vừa build; task đang tham chiếu `latest`. Việc push thêm tag SHA giúp lưu dấu image, nhưng không tự làm deployment trở thành immutable. Workflow deploy cũng không chứng minh branch protection đã bắt buộc mọi CI check trước merge. Nguồn: [CI][R23], [CD AWS][R24], [IaC workflow][R25].

<a id="monitoring-chi-phi"></a>
#### B.4.5. Monitoring và chi phí

IaC có CloudWatch log groups retention 14 ngày, Container Insights, dashboard và các alarm cho target 5xx/unhealthy target, ECS CPU/memory, RDS CPU; SNS có email subscription khi cung cấp email. Một subscription trong config không chứng minh người nhận đã xác nhận hay đã nhận được cảnh báo thử.

Script `manage-cost.ps1` có thao tác giảm desired count ECS về 0 và dừng RDS, rồi khởi động lại theo nhánh tương ứng. Đây là script được gọi, chưa phải lịch tự động được triển khai. NAT, ALB, Redis, endpoints, lưu trữ và một số thành phần khác vẫn có thể phát sinh chi phí. RDS dừng tạm tự khởi động lại sau tối đa 7 ngày và vẫn tính phí storage/backup áp dụng. Nguồn: [monitoring][R26], [script chi phí][R27], [AWS dừng RDS](https://docs.aws.amazon.com/AmazonRDS/latest/UserGuide/USER_StopInstance.html).

<a id="gioi-han"></a>
### B.5. Giới hạn thực tế: phần đặc biệt quan trọng trước phỏng vấn

#### B.5.1. Không nhầm giữa đã làm và dự định làm

| Chủ đề | Kết luận được chứng minh trong repo | Không nên khẳng định |
| --- | --- | --- |
| ECS | Có IaC triển khai Fargate | Tất cả service đang healthy trên AWS |
| High availability | Network trải hai AZ | Toàn hệ thống HA: vẫn một NAT, RDS Single-AZ, thường một task/service |
| Redis | Có ElastiCache config và code rate limit/blacklist mới | Đã có cache khóa học, sliding-window thật, hoặc logout/blacklist đã kiểm chứng end-to-end |
| Progress | Có entity/migration | Đã hoàn thiện API theo dõi tiến độ; route gateway còn comment |
| AI | Context qua API + lịch sử + Gemini | Đã có vector RAG/pgvector retrieval |
| Challenge | Bộ câu hỏi, làm bài, chấm điểm | Có sandbox chạy code an toàn |
| S3 | Private, versioning, SSE-KMS, SDK upload/download | Có CDN, presigned URL hoặc phân quyền file đầy đủ |
| CI/CD | Nhiều bước kiểm tra và deploy tự động | Mọi scan đều blocking, mọi deployment dùng immutable image |
| TLS | Có HTTPS listener và encryption at rest ở một số dịch vụ | Mọi chặng truyền dữ liệu đều mã hóa/bắt buộc TLS |
| Cloud stack | AWS IaC hiện tại | GCP/Kubernetes/Flux/Harbor/CloudFront/WAF đều đã được triển khai trong nhánh AWS này |
| Số đo | Có thông số cấu hình | SLA 99.99%, phục vụ hàng nghìn user, giảm chi phí X% nếu chưa đo |

#### B.5.2. Các điểm cần kiểm chứng trước khi demo hoặc ghi thành tựu

Các mục dưới đây là kết quả đọc tĩnh, không phải báo cáo sự cố live, cũng không phải các sửa đổi đã thực hiện trong nhiệm vụ viết tài liệu.

1. **Secret giữa các service chưa đồng bộ đầy đủ trong IaC.** Gateway/course/content có truyền một số secret nội bộ được sinh ngẫu nhiên; auth thiếu injection cho các biến gateway/internal mà code có đọc. AI thiếu `INTERNAL_API_SECRET`; assessment còn thiếu biến host course/internal secret phù hợp với các client hiện tại; challenge cũng có chỗ dùng giá trị internal mặc định. Suy luận: một triển khai mới chỉ từ các khai báo này có nguy cơ bị từ chối gọi nội bộ hoặc trỏ sai host. Cần đối chiếu task definition và biến cấu hình thực tế, không in giá trị secret. Nguồn: [dev main][R10], [service config/code][R18], [AI context][R17c].
2. **Dimension CloudWatch có khả năng sai.** Root truyền full ARN vào đầu vào đặt tên `*_arn_suffix`; ALB metrics cần phần suffix tương ứng. Với `notBreaching`, thiếu dữ liệu có thể không báo động. Phải xem metric có datapoint thật trước khi nói alarm đã hoạt động. Nguồn: [dev main][R10], [monitoring][R26], [AWS ALB metric dimensions](https://docs.aws.amazon.com/elasticloadbalancing/latest/application/load-balancer-cloudwatch-metrics.html).
3. **TLS nội bộ chưa được bắt buộc đầy đủ.** RDS parameter `rds.force_ssl = 0`; ALB đến target là HTTP; Redis module chưa khai báo các cơ chế encryption/auth tương ứng. Điều đó không chứng minh mọi phiên DB thực tế là plaintext, nhưng không thể tuyên bố đã cưỡng chế TLS toàn hệ thống. Nguồn: [RDS][R19], [ALB][R13], [Redis][R20].
4. **Rollback chưa có quy trình tái lập chặt chẽ.** Mutable `latest` cộng với force deploy không gắn revision deployment vào image digest mới. Có tag SHA thôi chưa đủ để bảo đảm quay lại đúng binary. Nguồn: [CD][R24], [ECS task/service][R14].
5. **Smoke test có thể xanh dù kiểm tra lỗi.** Workflow post-deploy thủ công dùng nhánh `|| echo` và có thể skip nếu thiếu URL; endpoint `/api/v1/actuator/health` cũng không khớp route gateway đã khảo sát. Script PowerShell in lỗi từng check nhưng không tổng hợp thành exit code thất bại đáng tin cậy. Nguồn: [post-deploy workflow][R28], [smoke script][R29], [gateway routes][R02].
6. **Còn cấu hình lịch sử trong CI/tài liệu.** Có đường dẫn `infra/opentofu/envs/devsecops` cũ và các bước liên quan GCP/Sonar theo điều kiện; không đồng nhất với cây AWS hiện tại. Nguồn: [CI][R23], `.checkov.yml`, README và tài liệu kế hoạch cũ.
7. **Một số bảo vệ dữ liệu thiên về môi trường dev.** RDS tắt deletion protection và bỏ final snapshot khi xóa; S3 materials cho phép force destroy; secret có recovery window 0. Không coi đây là mẫu production an toàn để sao chép nguyên trạng. Nguồn: [RDS][R19], [S3][R16], [secrets][R22].
8. **Ranh giới bảo mật ứng dụng còn cần củng cố.** LocalStorage mang rủi ro khi có XSS; JWT decoder gateway chưa thấy kiểm tra expected issuer rõ ràng; shared-secret filtering chưa đồng nhất giữa các service; endpoint file chưa kiểm tra quyền theo bài học. Có kiểm tra bảo mật ở nhiều lớp không đồng nghĩa đã kiểm thử xâm nhập hoặc đạt chứng nhận. Nguồn: [frontend auth][R05], [gateway][R06], [content][R08].
9. **Kiểm tra tích hợp Redis và logout.** AWS IaC cấp endpoint cho cả Gateway và Auth. Docker Compose thiếu khai báo Redis host/port cho hai service. Blacklist filter và JWT decoder đọc tên property khác nhau, frontend chỉ xóa phiên local, và query thu hồi refresh token cần kiểm tra trong transaction. Rate limiter chia counter theo phút. Các điểm này là kết quả đọc source cần kiểm chứng trong môi trường chạy. [Auth][R03] · [Gateway][R06] · [AWS dev][R10] · [Docker Compose](../infra/docker/docker-compose.yml#L70)
10. **Test auth hiện không biên dịch sau thay đổi Redis.** Chạy lại `mvnw.cmd test -q` tại `auth-service` trên commit `1670e0a` cho lỗi ở `AuthServiceTest.java:60`: test tạo `AuthService` với 6 tham số trong khi constructor mới cần thêm `TokenBlacklistService`. Đây là lỗi đã quan sát tại local, khác với các giả thuyết runtime phía trên. Nhiệm vụ này chỉ ghi nhận, không sửa test/code. [Test nguồn](../services/auth-service/src/test/java/dev/sagelms/auth/service/AuthServiceTest.java)

Khi PM hỏi về điểm yếu, hãy chọn 1–2 mục hiểu rõ: nêu bằng chứng, tác động dự kiến, cách kiểm tra và hướng cải thiện. Không cần biến buổi phỏng vấn Fresher thành buổi liệt kê mọi lỗi cấu hình.

<a id="tu-dien"></a>
### B.6. Từ điển thuật ngữ

| Thuật ngữ | Cách hiểu ngắn |
| --- | --- |
| Workload | Ứng dụng/tác vụ cần chạy và tài nguyên phục vụ nó |
| Provisioning | Cấp phát tài nguyên |
| Managed service | Dịch vụ nhà cung cấp quản lý một phần công việc vận hành |
| VPC / subnet | Mạng riêng logic / mạng con trong VPC |
| CIDR | Ký hiệu dải địa chỉ mạng |
| Ingress / egress | Traffic vào / ra |
| SG | Security group, rule truy cập mạng gắn tài nguyên |
| IGW / NAT | Kết nối Internet cho VPC / dịch địa chỉ cho đường đi phù hợp |
| ALB | Application Load Balancer, cân bằng tải HTTP/HTTPS |
| Target group | Nhóm đích load balancer chuyển traffic đến |
| TLS | Cơ chế bảo vệ kết nối truyền dữ liệu |
| IAM / role / policy | Quản lý quyền AWS / danh tính assume được / tài liệu quyền |
| ARN | Định danh tài nguyên AWS; không đồng nghĩa ARN suffix |
| OIDC | Giao thức nhận dạng dùng trong liên kết danh tính |
| Secret | Dữ liệu nhạy cảm cần bảo vệ như credential hoặc signing key |
| KMS | Dịch vụ quản lý khóa mã hóa |
| Image / container | Mẫu ứng dụng đóng gói / instance của mẫu đó |
| ECR / ECS / Fargate | Registry image / điều phối container / năng lực chạy container được quản lý |
| Task definition / task | Mô tả chạy có phiên bản / instance được chạy |
| Replica | Bản sao workload hoặc dữ liệu; ý nghĩa phụ thuộc ngữ cảnh |
| RDS / PostgreSQL | Dịch vụ database được quản lý / database engine |
| Schema / migration | Namespace dữ liệu / thay đổi cấu trúc có kiểm soát |
| S3 object | Một đối tượng dữ liệu với key và metadata trong bucket |
| TTL | Thời gian sống trước khi dữ liệu/key hết hạn |
| JWT / jti | Token có claims / định danh của token |
| RBAC / ownership | Quyền theo vai trò / quyền theo sở hữu tài nguyên |
| CI/CD | Tích hợp và kiểm tra / phân phối hoặc triển khai thay đổi |
| IaC / state / drift | Hạ tầng bằng mã / trạng thái quản lý / sai khác cấu hình-thực tế |
| Digest | Định danh nội dung, dùng xác định image cụ thể |
| Rollback | Quay về phiên bản/trạng thái tốt đã xác định |
| Latency / throughput | Độ trễ / lượng công việc xử lý trong một đơn vị thời gian |
| p95 | 95% mẫu quan sát không vượt giá trị này, trong tập đo tương ứng |
| Bottleneck | Thành phần giới hạn khả năng toàn luồng |
| Health check / smoke test | Kiểm tra sức khỏe hẹp / thử nhanh các chức năng trọng yếu |
| RTO / RPO | Mục tiêu thời gian phục hồi / mức mất dữ liệu chấp nhận được |
| LLM / prompt / context | Mô hình ngôn ngữ lớn / đầu vào hướng dẫn / thông tin ngữ cảnh |
| Embedding / vector retrieval | Biểu diễn dạng vector / tìm dữ liệu theo vector |
| Hallucination | Câu trả lời AI nghe hợp lý nhưng không đúng hoặc không có căn cứ |

<a id="nguon"></a>
### B.7. Bản đồ mã nguồn và phạm vi kiểm chứng

#### B.7.1. Nguồn nội bộ theo chủ đề

Các link tương đối dưới đây mở được từ file trong thư mục `docs`. Thư mục service được dùng khi một kết luận cần nhiều controller/service/model; tên file cụ thể giúp tìm bằng `rg --files` hoặc IDE. Đường dẫn và symbol là mốc chính, vì số dòng thay đổi khi repository được cập nhật.

| Chủ đề | Điểm bắt đầu đọc và ký hiệu cần tìm |
| --- | --- |
| UI, routes, Docker frontend | [apps/web][R01]: `src/App.tsx`, `Dockerfile`, `nginx.conf`, `package.json` |
| Tokens phía trình duyệt | [AuthContext][R05]: `login`, `logout`; [Axios][R05b]: request/response interceptors |
| Routing | [gateway application.yml][R02]: `spring.cloud.gateway.routes` |
| JWT và quyền gateway | [gateway config/filters][R06]: `JwtConfig`, `RbacFilter`, `UserContextHeaderFilter`, `CorrelationIdFilter` |
| Redis mới | [filters][R06]: `RateLimitFilter`, `JwtBlacklistFilter`; [auth service][R03]: `logout`, `TokenBlacklistService` trong cùng thư mục |
| User/auth/admin | [AuthService][R03], [JwtService][R04], auth controllers và migrations |
| Course/enrollment | [course-service][R07]: `CourseService`, `EnrollmentService`, `AuthUserClient` |
| Content/S3 | [content-service][R08]: `LessonService`, `CourseOwnershipClient`, `S3FileStorageService`, `ContentFileController` |
| Bài đánh giá/thử thách | [assessment][R09a], [challenge][R09b]: API/service/entities/migrations |
| Progress | [services][R18] → `progress-service`: entity/migration; đối chiếu route comment trong gateway |
| AI | [main.py][R17], [chatbot.py][R17a], [database.py][R17b], [learning_context.py][R17c] |
| Network | [network main][R11a] và file `variables.tf` cạnh đó; [security][R11b], [endpoints][R11c] |
| Ghép AWS modules | [dev main.tf][R10], cùng thư mục có backend/variables/outputs |
| Quyền và secret | [IAM][R12], [secret resources][R22] |
| Compute/load balancing | [ALB][R13], [ECS service][R14], [cluster][R15], [Service Connect][R30] |
| Storage | [S3][R16], [RDS][R19], [Redis][R20], [ECR][R31] |
| Remote state | [bootstrap][R21] và backend config môi trường dev |
| Delivery | [PR CI][R23], [AWS CD][R24], [IaC workflow][R25], [post-deploy][R28] |
| Operations | [monitoring][R26], [manage-cost][R27], [smoke-test][R29] |

#### B.7.2. Bằng chứng kiểm thử và giới hạn

Ở mốc khảo sát ban đầu `bc40df9`, các báo cáo Surefire thu được cho 7 module Java có **89 tests, 0 failures, 0 errors**: gateway 3, auth 10, course 39, content 29, assessment 2, challenge 5, progress 1. Chạy local sử dụng Java 21 trong môi trường thực thi dù project nhắm Java 17. Các test này không chứng minh tải thực tế, kết nối AWS hoặc PostgreSQL migrations hoạt động.

**Không chuyển kết quả 89 tests này sang chứng nhận cho commit Redis mới `1670e0a`.** Sau khi phát hiện HEAD thay đổi, phần source Redis và IaC liên quan đã được đọc bổ sung; trạng thái kiểm tra lại hai module chịu tác động được ghi ở phần kết quả xác minh dưới đây. Các phần không đổi giữ nguyên phạm vi bằng chứng, không mặc định trở thành end-to-end coverage.

| Kiểm tra lại trên `1670e0a` | Kết quả quan sát | Giới hạn |
| --- | --- | --- |
| Gateway: `mvnw.cmd test -q` | Exit code 0; 3 tests, không failure/error | Có cảnh báo dependency/config deprecation; không kiểm chứng Redis live hoặc blacklist end-to-end |
| Auth: `mvnw.cmd test -q` | Exit code 1 tại bước `testCompile` | `AuthServiceTest.java:60` thiếu tham số `TokenBlacklistService`; chưa chạy được test suite mới |
| Tài liệu Markdown | Đủ câu 01–130; 39 reference definitions trỏ đến đường dẫn tồn tại; mục lục/anchor khớp | Kiểm tra cấu trúc/source, không phải chứng nhận vận hành AWS |

Khi nói với PM, dùng cách diễn đạt “test hiện phát hiện một chỗ chưa cập nhật theo constructor mới” thay vì “toàn bộ tests đều pass”. Báo cáo Surefire cũ vẫn có thể còn trên đĩa sau lỗi compile, nên phải ưu tiên exit code và log lần chạy mới nhất.

Không chạy live AWS deployment, test phá hủy/failover, benchmark, diễn tập restore hoặc kiểm thử bảo mật chuyên sâu trong nhiệm vụ này. Frontend/Python chưa được xác nhận bằng một lần chạy test mới trong phiên soạn tài liệu. Chỉ tạo tài liệu; không sửa application code, workflow, secret hoặc hạ tầng.

#### B.7.3. Tài liệu chính thức để tra cứu thêm

Các khái niệm có chi tiết dịch vụ đã được đối chiếu với nguồn chính thức và dẫn ngay tại phần liên quan: AWS về IAM execution role, Service Connect, Secrets Manager injection, VPC endpoints, SG/NACL, RDS stop/Multi-AZ/read replica, S3 presigned URL và ALB metric dimensions; GitHub về OIDC; OpenTofu về sensitive state. Hành vi rolling ECS có thể đối chiếu thêm tại [AWS ECS rolling deployments](https://docs.aws.amazon.com/AmazonECS/latest/developerguide/deployment-type-ecs.html).

Không cố định giá dịch vụ, quota/model Gemini đang hỗ trợ hoặc trạng thái domain trong tài liệu, vì các thông tin này cần kiểm tra tại thời điểm sử dụng. Nguyên tắc khi trả lời phỏng vấn: **đúng khái niệm, đúng mã nguồn, đúng phần mình làm, và nói rõ điều chưa kiểm chứng**.

<a id="so-do-chi-tiet"></a>
### B.8. Ba sơ đồ chi tiết

<a id="mermaid-request"></a>
#### Các backend và đường dữ liệu

![ALB chuyển web hoặc API. Gateway gọi các backend, Content kết nối S3, backend dùng RDS, Gateway dùng Redis.](../images/interview-guide/mermaid-request-detail.svg)

Trong IaC có chín đơn vị triển khai, gồm web, gateway và bảy backend. Progress có task và schema nhưng route gateway đang được comment, nên sơ đồ dùng các API đã nối route. Hai AZ của VPC giúp bố trí hạ tầng theo AZ. Môi trường dev vẫn dùng một NAT và RDS Single-AZ, còn phần lớn service bắt đầu từ một task. [Gateway routes][R02] · [AWS dev][R10] · [ALB][R13]

<a id="mermaid-egress"></a>
#### Task lấy image và secret, AI gọi Gemini

![Task dùng interface endpoints cho ECR, Secrets Manager và Logs, dùng S3 gateway endpoint cho image layers. Content gọi S3 và AI dùng NAT để gọi Gemini.](../images/interview-guide/mermaid-aws-egress.svg)

Fargate task trong private app subnets. ECR, S3, Secrets Manager và CloudWatch Logs có đường qua VPC endpoints khi được bật. AI Tutor đi NAT khi gọi Gemini. [VPC endpoints][R11c] · [IAM][R12]

<a id="mermaid-cd"></a>
#### Kích hoạt CD, OIDC và hậu kiểm

![PR đi qua CI. Merge vào main hoặc chạy thủ công kích hoạt CD. Build, scan, OIDC, push ECR và rollout ECS trước khi xác minh.](../images/interview-guide/mermaid-deploy-detail.svg)

Workflow hậu kiểm hiện chạy thủ công và có thể tiếp tục khi `curl` thất bại. Pipeline IaC chạy kiểm tra trên PR. Remote plan và apply thuộc nhánh `workflow_dispatch` của pipeline IaC. [PR CI][R23] · [AWS CD][R24] · [Infra workflow][R25] · [Post-deploy][R28]

<a id="on-tap"></a>
## Phụ lục C. Bài thực hành và lộ trình ôn tập

### C.1. Bảy buổi học có đầu ra cụ thể

| Buổi | Nội dung | Đầu ra tự kiểm tra |
| --- | --- | --- |
| 1 | [Kiến trúc](#so-do-phong-van), [luồng nghiệp vụ](#luong) và câu 01–10 | Vẽ đường đi request không nhìn tài liệu; nói 90 giây về sản phẩm |
| 2 | Câu 11–35 | Giải thích public/private, SG, IGW/NAT, ALB bằng một ví dụ |
| 3 | Câu 36–60 | Phân biệt ba loại role, image/container, task/service và scale |
| 4 | Câu 61–75, xem migration/storage | Giải thích dữ liệu nào ở DB, S3, Redis; backup khác HA |
| 5 | Câu 76–100, xem workflow | Kể pipeline thật và hai giới hạn của việc “pipeline xanh” |
| 6 | Câu 101–120 và [mock xử lý sự cố](#mock-troubleshoot) | Luyện task không start, API 403 và DB timeout. Với mỗi ca, chọn tín hiệu đầu tiên và nêu cách xác nhận phục hồi. |
| 7 | Câu 121–130, rà CV | Mỗi bullet CV có một file, một quyết định và một bằng chứng |

Nếu thời gian ít, dùng [lịch ôn nhanh](#cv) và [25 câu ưu tiên](#cau-uu-tien).

### C.2. Bài thực hành đọc source, không tạo tài nguyên

Chạy từ root repo trong PowerShell. Các lệnh sau chỉ xem trạng thái/source; không gọi apply, deploy, scale hay đọc giá trị secret thật.

```powershell
git rev-parse HEAD
git status --short
rg --files services apps/web infra/aws/opentofu .github/workflows
rg -n 'Path=|uri:|progress-service' services/gateway/src/main/resources/application.yml
rg -n 'assign_public_ip|task_role_arn|execution_role_arn|desired_count' infra/aws/opentofu/modules/ecs-service
rg -n 'multi_az|publicly_accessible|backup_retention|force_ssl' infra/aws/opentofu/modules/rds infra/aws/opentofu/envs/dev
rg -n 'force-new-deployment|latest|exit-code|wait services-stable' .github/workflows/cd-aws.yml
rg -n 'REDIS_HOST|REDIS_PORT|app.jwt.secret' services/gateway/src/main services/auth-service/src/main infra/aws/opentofu/envs/dev/main.tf
```

Sau mỗi lệnh, tự trả lời một câu: “Kết quả này chứng minh điều gì, và chưa chứng minh điều gì?” Ví dụ thấy `REDIS_HOST` trong source chỉ chứng minh ứng dụng có đọc biến; phải tìm injection theo đúng service để biết IaC có truyền hay không.

<a id="lenh-chan-doan-aws"></a>
### C.3. Kiểm tra AWS chỉ khi đã được cấp phạm vi và quyền phù hợp

Các ví dụ dưới đây là **mẫu read-only**, chưa được chạy trong nhiệm vụ viết tài liệu này. Thay placeholder bằng tên tài nguyên đã xác nhận; không in secret, token hoặc dữ liệu người dùng. Nếu không có quyền, dùng source/local tests để học, không tự tạo tài nguyên thay thế trên account thật.

```powershell
aws sts get-caller-identity
aws ecs describe-services --cluster '<cluster-name>' --services '<service-name>' --query 'services[].{deployments:deployments,events:events[0:5]}'
aws elbv2 describe-target-health --target-group-arn '<target-group-arn>' --query 'TargetHealthDescriptions[].{port:Target.Port,state:TargetHealth.State,reason:TargetHealth.Reason}'
aws ecs list-tasks --cluster '<cluster-name>' --service-name '<service-name>' --desired-status STOPPED
aws ecs describe-tasks --cluster '<cluster-name>' --tasks '<task-id-or-arn>' --query 'tasks[].{revision:taskDefinitionArn,stop:stoppedReason,containers:containers[].{name:name,digest:imageDigest,exit:exitCode,reason:reason}}'
aws rds describe-db-instances --db-instance-identifier '<db-id>' --query 'DBInstances[].{status:DBInstanceStatus,multiAZ:MultiAZ,public:PubliclyAccessible,encrypted:StorageEncrypted}'
```

Không dùng `get-secret-value`, dump toàn bộ environment hoặc dán nguyên task definition vào tài liệu công khai chỉ để học. `manage-cost.ps1`, `update-service`, `tofu apply` và `destroy` đều thay đổi hệ thống; không phải lệnh kiểm tra an toàn để chạy tùy ý. Việc tài khoản từng cho phép một loại lệnh không thay thế phạm vi công việc hiện tại.

### C.4. Bốn bài luyện giải thích trước PM

1. Vẽ browser → ALB → gateway → course → RDS, nói chức năng từng mũi tên. PM hỏi “web lên nhưng course lỗi” thì chỉ ra nơi kiểm tra tiếp.
2. Lấy một Dockerfile Java và web, giải thích build stage/runtime stage, non-root và build-time environment.
3. Mở CD workflow, chỉ đúng nơi dùng OIDC, push tag, force deployment, scan advisory. Nói cách biết task chạy image nào.
4. Mở Redis filter và AuthContext, giải thích vì sao “backend có logout” chưa bằng “frontend đã thực hiện logout server”. Đây là bài luyện đọc liên kết giữa các file, không phải yêu cầu sửa ngay.

Tự chấm mỗi bài 0–2 điểm ở bốn tiêu chí: đúng khái niệm, đúng dự án, có bằng chứng, nói rõ giới hạn. Đạt 6/8 và không có khẳng định sai quan trọng là nền tảng tốt để luyện trả lời tự nhiên hơn.

[R01]: ../apps/web/
[R02]: ../services/gateway/src/main/resources/application.yml
[R03]: ../services/auth-service/src/main/java/dev/sagelms/auth/service/AuthService.java
[R04]: ../services/auth-service/src/main/java/dev/sagelms/auth/service/JwtService.java
[R05]: ../apps/web/src/contexts/AuthContext.tsx
[R05b]: ../apps/web/src/lib/axios.ts
[R06]: ../services/gateway/src/main/java/dev/sagelms/gateway/
[R07]: ../services/course-service/
[R08]: ../services/content-service/
[R09a]: ../services/assessment-service/
[R09b]: ../services/challenge-service/
[R10]: ../infra/aws/opentofu/envs/dev/main.tf
[R11a]: ../infra/aws/opentofu/modules/network/main.tf
[R11b]: ../infra/aws/opentofu/modules/security/main.tf
[R11c]: ../infra/aws/opentofu/modules/vpc-endpoints/main.tf
[R12]: ../infra/aws/opentofu/modules/iam/main.tf
[R13]: ../infra/aws/opentofu/modules/alb/main.tf
[R14]: ../infra/aws/opentofu/modules/ecs-service/main.tf
[R15]: ../infra/aws/opentofu/modules/ecs-cluster/main.tf
[R16]: ../infra/aws/opentofu/modules/s3/main.tf
[R17]: ../services/ai-tutor-service/main.py
[R17a]: ../services/ai-tutor-service/chatbot.py
[R17b]: ../services/ai-tutor-service/database.py
[R17c]: ../services/ai-tutor-service/learning_context.py
[R18]: ../services/
[R19]: ../infra/aws/opentofu/modules/rds/main.tf
[R20]: ../infra/aws/opentofu/modules/elasticache/main.tf
[R21]: ../infra/aws/opentofu/bootstrap/main.tf
[R22]: ../infra/aws/opentofu/modules/secrets/main.tf
[R23]: ../.github/workflows/ci-pr.yml
[R24]: ../.github/workflows/cd-aws.yml
[R25]: ../.github/workflows/infra-plan-aws.yml
[R26]: ../infra/aws/opentofu/modules/monitoring/main.tf
[R27]: ../scripts/aws/manage-cost.ps1
[R28]: ../.github/workflows/post-deploy-aws.yml
[R29]: ../scripts/aws/smoke-test.ps1
[R30]: ../infra/aws/opentofu/modules/service-connect/main.tf
[R31]: ../infra/aws/opentofu/modules/ecr/main.tf
[R32]: ../services/gateway/src/main/java/dev/sagelms/gateway/config/SecurityConfig.java
