-- SageLMS supplemental demo lesson seed.
--
-- Scope:
--   - Add richer TEXT lessons for already seeded/demo published courses.
--   - Keep the seed idempotent through stable UUIDs and active lesson order.
--   - Do not truncate or delete existing data.

BEGIN;

CREATE EXTENSION IF NOT EXISTS pgcrypto;
CREATE SCHEMA IF NOT EXISTS course;
CREATE SCHEMA IF NOT EXISTS content;

DO $$
BEGIN
    IF to_regclass('course.courses') IS NULL THEN
        RAISE EXCEPTION 'Missing table course.courses. Run course-service migrations first.';
    END IF;
    IF to_regclass('content.lessons') IS NULL THEN
        RAISE EXCEPTION 'Missing table content.lessons. Run content-service migrations first.';
    END IF;
    IF NOT EXISTS (
        SELECT 1
        FROM information_schema.columns
        WHERE table_schema = 'content'
          AND table_name = 'lessons'
          AND column_name = 'instructor_id'
    ) THEN
        RAISE EXCEPTION 'Missing content.lessons.instructor_id. Run content-service migration V2 first.';
    END IF;
END $$;

WITH target_courses(course_key, course_id, instructor_id) AS (
    SELECT 'spring-boot', id, instructor_id FROM course.courses WHERE id = '30000000-0000-0000-0000-000000000001'
    UNION ALL SELECT 'react-lms', id, instructor_id FROM course.courses WHERE id = '30000000-0000-0000-0000-000000000002'
    UNION ALL SELECT 'postgres-dev', id, instructor_id FROM course.courses WHERE id = '30000000-0000-0000-0000-000000000005'
    UNION ALL SELECT 'docker-compose', id, instructor_id FROM course.courses WHERE id = '30000000-0000-0000-0000-000000000006'
    UNION ALL SELECT 'ui-tailwind', id, instructor_id FROM course.courses WHERE id = '30000000-0000-0000-0000-000000000007'
    UNION ALL SELECT 'business-analytics', id, instructor_id FROM course.courses WHERE id = '30000000-0000-0000-0000-000000000008'
    UNION ALL SELECT 'mobile-product', id, instructor_id FROM course.courses WHERE id = '30000000-0000-0000-0000-000000000009'
    UNION ALL SELECT 'marketing-landing', id, instructor_id FROM course.courses WHERE id = '30000000-0000-0000-0000-000000000010'
    UNION ALL SELECT 'frontend-performance', id, instructor_id FROM course.courses WHERE id = '30000000-0000-0000-0000-000000000013'
    UNION ALL SELECT 'react-admin', id, instructor_id FROM course.courses WHERE id = '30000000-0000-0000-0000-000000000014'
    UNION ALL SELECT 'design-systems', id, instructor_id FROM course.courses WHERE id = '30000000-0000-0000-0000-000000000015'
    UNION ALL SELECT 'python-data', id, instructor_id FROM course.courses WHERE id = '30000000-0000-0000-0000-000000000017'
    UNION ALL SELECT 'ml-product', id, instructor_id FROM course.courses WHERE id = '30000000-0000-0000-0000-000000000018'
    UNION ALL SELECT 'sql-reporting', id, instructor_id FROM course.courses WHERE id = '30000000-0000-0000-0000-000000000019'
    UNION ALL SELECT 'kubernetes-basics', id, instructor_id FROM course.courses WHERE id = '30000000-0000-0000-0000-000000000021'
    UNION ALL SELECT 'cicd-quality', id, instructor_id FROM course.courses WHERE id = '30000000-0000-0000-0000-000000000022'
    UNION ALL SELECT 'observability', id, instructor_id FROM course.courses WHERE id = '30000000-0000-0000-0000-000000000023'
    UNION ALL SELECT 'cloud-security', id, instructor_id FROM course.courses WHERE id = '30000000-0000-0000-0000-000000000024'
    UNION ALL SELECT 'product-discovery', id, instructor_id FROM course.courses WHERE id = '30000000-0000-0000-0000-000000000025'
    UNION ALL SELECT 'learning-experience', id, instructor_id FROM course.courses WHERE id = '30000000-0000-0000-0000-000000000026'
    UNION ALL SELECT 'saas-marketing', id, instructor_id FROM course.courses WHERE id = '30000000-0000-0000-0000-000000000027'
    UNION ALL SELECT 'demo-cloud-native', id, instructor_id FROM course.courses WHERE title = 'SageLMS Demo - Cloud Native Java'
),
lesson_rows(id, course_key, title, sort_order, duration_minutes, text_content) AS (
    VALUES
    ('51000000-0000-0000-0000-000000000001'::uuid, 'spring-boot', 'Module demo: request lifecycle trong Spring Boot', 101, 18, $lesson$Bài học này đi qua một request từ controller, service, repository cho tới database. Người học cần xác định dữ liệu đầu vào, validation, mapping DTO, transaction boundary và response trả về cho frontend.

Checklist demo: mở endpoint qua gateway, xem log correlation id, kiểm tra status code thành công và mô phỏng lỗi validation để thấy format lỗi nhất quán.$lesson$),
    ('51000000-0000-0000-0000-000000000002'::uuid, 'spring-boot', 'Module demo: transaction và rollback', 102, 20, $lesson$Nội dung tập trung vào cách đặt transaction ở service layer. Khi một bước ghi dữ liệu thất bại, toàn bộ thay đổi phải rollback để tránh trạng thái nửa vời trong database.

Trong buổi demo có thể dùng ví dụ tạo enrollment, sau đó ép một điều kiện conflict để kiểm tra dữ liệu không bị ghi sai.$lesson$),
    ('51000000-0000-0000-0000-000000000003'::uuid, 'spring-boot', 'Module demo: exception handling cho microservice', 103, 16, $lesson$Bài học mô tả cách chuyển lỗi nghiệp vụ thành response dễ hiểu cho frontend: not found, forbidden, conflict và validation error. Mục tiêu là frontend không cần đoán lỗi từ message thô.

Người học nên so sánh response lỗi giữa auth, course và content service để giữ contract ổn định.$lesson$),

    ('51000000-0000-0000-0000-000000000004'::uuid, 'react-lms', 'Module demo: cấu trúc route cho LMS', 101, 17, $lesson$Bài học giải thích cách tổ chức route cho trang public, trang học viên, trang giảng viên và trang quản trị. Mỗi route cần biết trạng thái đăng nhập và vai trò hiện tại trước khi render action quan trọng.

Khi demo, hãy đăng nhập bằng student và instructor để thấy cùng một khóa học nhưng nút hành động khác nhau.$lesson$),
    ('51000000-0000-0000-0000-000000000005'::uuid, 'react-lms', 'Module demo: loading, empty và error state', 102, 14, $lesson$Một ứng dụng LMS phải hiển thị tốt cả khi dữ liệu đang tải, danh sách rỗng hoặc API trả lỗi. Bài học này đưa ra quy ước text, skeleton, retry và cách giữ layout không nhảy khi dữ liệu về.

Demo tốt nhất là lọc khóa học theo từ khóa không có kết quả và xem empty state.$lesson$),
    ('51000000-0000-0000-0000-000000000006'::uuid, 'react-lms', 'Module demo: form tạo khóa học', 103, 19, $lesson$Form tạo khóa học cần validate title, description, category, thumbnail và enrollment policy. Dữ liệu gửi lên API phải rõ ràng, không phụ thuộc vào giá trị mặc định ẩn trên frontend.

Người học thực hành tạo draft trước, kiểm tra trong dashboard, sau đó publish để khóa xuất hiện ở trang public.$lesson$),

    ('51000000-0000-0000-0000-000000000007'::uuid, 'postgres-dev', 'Module demo: thiết kế index cho truy vấn khóa học', 101, 22, $lesson$Bài học dùng bảng course và content để phân tích truy vấn theo status, category và sort order. Index tốt phải bám vào cách màn hình thật truy vấn dữ liệu, không chỉ dựa vào cảm giác.

Trong demo, so sánh truy vấn danh sách khóa published với truy vấn lesson theo course_id để thấy khác biệt về pattern đọc.$lesson$),
    ('51000000-0000-0000-0000-000000000008'::uuid, 'postgres-dev', 'Module demo: dữ liệu seed idempotent', 102, 18, $lesson$Seed idempotent giúp chạy lại nhiều lần mà không tạo bản ghi trùng. Kỹ thuật chính là dùng UUID ổn định, unique key đúng nghĩa và ON CONFLICT để cập nhật dữ liệu demo.

Bài học này liên hệ trực tiếp với dữ liệu demo SageLMS đang chạy trên GKE.$lesson$),
    ('51000000-0000-0000-0000-000000000009'::uuid, 'postgres-dev', 'Module demo: kiểm tra dữ liệu sau migration', 103, 15, $lesson$Sau migration hoặc seed, cần có query verify để đếm bản ghi, kiểm tra quan hệ mềm giữa schema và tìm dữ liệu rỗng bất thường. Đây là bước giúp bàn giao database đáng tin hơn.

Người học thực hành viết query đếm lessons theo course và phát hiện lesson thiếu text_content.$lesson$),

    ('51000000-0000-0000-0000-000000000010'::uuid, 'docker-compose', 'Module demo: profile local cho microservices', 101, 16, $lesson$Docker Compose profile giúp chạy vừa đủ service cho từng luồng kiểm thử. Khi chỉ cần auth và course, không nhất thiết bật toàn bộ stack.

Nội dung demo gồm postgres, gateway, auth-service, course-service và content-service, sau đó kiểm tra health endpoint trước khi gọi API nghiệp vụ.$lesson$),
    ('51000000-0000-0000-0000-000000000011'::uuid, 'docker-compose', 'Module demo: đọc log container hiệu quả', 102, 13, $lesson$Khi một request lỗi, log cần được đọc theo thứ tự gateway trước, service đích sau, database cuối cùng. Cách này giúp phân biệt lỗi routing, lỗi auth và lỗi nghiệp vụ.

Người học nên tìm correlation id trong log để nối các bước xử lý trong một request.$lesson$),
    ('51000000-0000-0000-0000-000000000012'::uuid, 'docker-compose', 'Module demo: biến môi trường và secret local', 103, 18, $lesson$Bài học phân biệt biến cấu hình an toàn để commit và secret cần để ngoài git. Local compose có thể dùng file env, nhưng môi trường Kubernetes nên dùng Secret hoặc ExternalSecret.

Demo bàn giao nên chỉ rõ giá trị nào là tạm thời, giá trị nào phải chuyển cho người phụ trách secret/registry.$lesson$),

    ('51000000-0000-0000-0000-000000000013'::uuid, 'ui-tailwind', 'Module demo: token màu và spacing', 101, 14, $lesson$Design token giúp giao diện LMS nhất quán giữa card khóa học, bảng quản trị, form và trạng thái trống. Người học cần hiểu token là quyết định thiết kế dùng lại, không phải màu rời rạc.

Demo có thể lấy một card course và chỉ ra title, category, instructor, CTA đang dùng spacing và typography nào.$lesson$),
    ('51000000-0000-0000-0000-000000000014'::uuid, 'ui-tailwind', 'Module demo: trạng thái tương tác của component', 102, 16, $lesson$Button, input, tab và menu cần có hover, focus, disabled và loading state. Những trạng thái này giúp người dùng hiểu hệ thống đang xử lý gì.

Bài học nhấn mạnh focus ring và keyboard navigation vì đây là phần dễ bị bỏ qua trong demo frontend.$lesson$),
    ('51000000-0000-0000-0000-000000000015'::uuid, 'ui-tailwind', 'Module demo: responsive dashboard', 103, 18, $lesson$Dashboard học tập cần giữ thông tin quan trọng khi chuyển từ desktop sang mobile. Thay vì thu nhỏ mọi thứ, layout nên ưu tiên tiến độ học, khóa đang học và action tiếp tục.

Người học thực hành kiểm tra màn hình course detail ở hai viewport và ghi lại phần nào bị che hoặc quá dài.$lesson$),

    ('51000000-0000-0000-0000-000000000016'::uuid, 'business-analytics', 'Module demo: chọn metric cho LMS', 101, 17, $lesson$Không phải metric nào cũng đáng đưa vào dashboard. Với LMS, các metric hữu ích gồm active learners, completion rate, lesson progress, pending enrollments và challenge pass rate.

Bài học hướng dẫn phân biệt metric vận hành, metric học tập và metric tăng trưởng để dashboard không bị nhiễu.$lesson$),
    ('51000000-0000-0000-0000-000000000017'::uuid, 'business-analytics', 'Module demo: phân tích funnel học viên', 102, 19, $lesson$Funnel cơ bản gồm xem khóa học, ghi danh, mở lesson đầu tiên, hoàn thành lesson, làm assessment và quay lại học tiếp. Mỗi bước bị rơi cần một giả thuyết sản phẩm khác nhau.

Demo dùng dữ liệu enrollments và lessons để giải thích vì sao chỉ đếm user đăng ký là chưa đủ.$lesson$),
    ('51000000-0000-0000-0000-000000000018'::uuid, 'business-analytics', 'Module demo: báo cáo cho giảng viên', 103, 16, $lesson$Giảng viên cần biết khóa nào có nhiều học viên, lesson nào bị bỏ dở và bài kiểm tra nào có nhiều câu sai. Báo cáo tốt phải dẫn tới hành động cụ thể.

Bài học gợi ý cách trình bày insight ngắn, kèm link tới khóa học hoặc gradebook để xử lý ngay.$lesson$),

    ('51000000-0000-0000-0000-000000000019'::uuid, 'mobile-product', 'Module demo: ưu tiên luồng học trên mobile', 101, 15, $lesson$Trên mobile, người học thường chỉ có vài phút để tiếp tục bài học. Màn hình cần ưu tiên nút Continue, tiến độ gần nhất và nội dung lesson dễ đọc.

Demo nên kiểm tra course detail, lesson detail và menu điều hướng ở kích thước điện thoại.$lesson$),
    ('51000000-0000-0000-0000-000000000020'::uuid, 'mobile-product', 'Module demo: thiết kế notification học tập', 102, 14, $lesson$Notification nên nhắc đúng ngữ cảnh: yêu cầu ghi danh được duyệt, bài học mới, assessment cần hoàn thành hoặc feedback từ giảng viên. Quá nhiều thông báo sẽ làm người học bỏ qua.

Bài học đưa ra nguyên tắc viết title ngắn, message rõ và target_url dẫn đúng nơi cần hành động.$lesson$),
    ('51000000-0000-0000-0000-000000000021'::uuid, 'mobile-product', 'Module demo: kiểm thử MVP học tập', 103, 18, $lesson$MVP không chỉ là giao diện tối giản. Với LMS, MVP phải chứng minh người học đăng nhập được, tìm khóa, ghi danh, đọc lesson và có bằng chứng hoàn thành.

Người học lập checklist test ngắn để đánh giá một bản deploy trước khi bàn giao.$lesson$),

    ('51000000-0000-0000-0000-000000000022'::uuid, 'marketing-landing', 'Module demo: cấu trúc offer cho khóa học', 101, 13, $lesson$Một landing page khóa học cần trả lời nhanh: khóa dành cho ai, học được gì, mất bao lâu và bằng chứng nào cho thấy khóa đáng học. Nội dung không nên chỉ liệt kê tính năng.

Demo dùng card course để chỉ ra title, description, category và CTA đang truyền tải offer ra sao.$lesson$),
    ('51000000-0000-0000-0000-000000000023'::uuid, 'marketing-landing', 'Module demo: social proof trong LMS', 102, 15, $lesson$Social proof có thể là số học viên, đánh giá, instructor bio, completion rate hoặc ví dụ sản phẩm học viên tạo được. Chọn proof phù hợp với đối tượng người học.

Bài học gợi ý cách bổ sung dữ liệu demo cho instructor profile để card khóa học đáng tin hơn.$lesson$),
    ('51000000-0000-0000-0000-000000000024'::uuid, 'marketing-landing', 'Module demo: đo hiệu quả campaign', 103, 16, $lesson$Một campaign tốt cần theo dõi lượt xem, đăng ký, bắt đầu học và hoàn thành. Nếu chỉ đo click, nhóm sản phẩm có thể tối ưu sai mục tiêu.

Người học thiết kế bảng metric đơn giản cho khóa học mới và giải thích quyết định ưu tiên.$lesson$),

    ('51000000-0000-0000-0000-000000000025'::uuid, 'frontend-performance', 'Module demo: bundle và lazy loading', 101, 20, $lesson$Frontend LMS có nhiều màn hình theo vai trò, vì vậy bundle nên được chia theo route. Lazy loading giúp học viên vào trang chính nhanh hơn mà không tải dashboard giảng viên ngay từ đầu.

Demo kiểm tra network tab và xác định chunk nào được tải khi chuyển route.$lesson$),
    ('51000000-0000-0000-0000-000000000026'::uuid, 'frontend-performance', 'Module demo: tránh render thừa', 102, 18, $lesson$Render thừa thường đến từ state đặt quá cao, dependency array sai hoặc component nhận object mới mỗi lần render. Bài học hướng dẫn quan sát bằng React DevTools Profiler.

Người học chọn một danh sách course, thay đổi filter và đo số component render lại.$lesson$),
    ('51000000-0000-0000-0000-000000000027'::uuid, 'frontend-performance', 'Module demo: cache dữ liệu API', 103, 17, $lesson$Cache giúp tránh gọi lại dữ liệu course/lesson không cần thiết khi người dùng quay lại trang trước. Cache cũng cần invalidation khi instructor cập nhật khóa học.

Demo mô phỏng mở course detail, quay lại danh sách, rồi mở lại để so sánh request network.$lesson$),

    ('51000000-0000-0000-0000-000000000028'::uuid, 'react-admin', 'Module demo: bảng quản trị có thể scan nhanh', 101, 16, $lesson$Bảng admin tốt phải giúp người dùng quét trạng thái nhanh: pending, active, rejected, published, draft. Cột ít nhưng đúng quan trọng hơn nhiều cột nhưng khó đọc.

Bài học gợi ý grouping action như approve, reject, view detail và tránh làm hàng bảng quá cao.$lesson$),
    ('51000000-0000-0000-0000-000000000029'::uuid, 'react-admin', 'Module demo: filter và pagination', 102, 18, $lesson$Filter cần phản ánh đúng API query để kết quả ổn định khi chuyển trang. Khi filter thay đổi, pagination nên quay về trang đầu để tránh trang rỗng gây hiểu nhầm.

Demo dùng danh sách courses hoặc users để kiểm tra filter theo role/status/category.$lesson$),
    ('51000000-0000-0000-0000-000000000030'::uuid, 'react-admin', 'Module demo: thao tác nguy hiểm trong dashboard', 103, 14, $lesson$Các action như reject instructor, archive course hoặc delete lesson cần xác nhận rõ hệ quả. UI nên tách action thường dùng khỏi action phá hủy.

Bài học mô tả cách hiển thị confirmation dialog ngắn, nêu đối tượng bị ảnh hưởng và trạng thái sau thao tác.$lesson$),

    ('51000000-0000-0000-0000-000000000031'::uuid, 'design-systems', 'Module demo: component contract', 101, 18, $lesson$Component contract gồm props, state, event và quy tắc accessibility. Nếu contract mơ hồ, mỗi màn hình sẽ dùng component theo một kiểu khác nhau.

Người học lấy ví dụ Button hoặc CourseCard để định nghĩa variant, size, disabled và loading rõ ràng.$lesson$),
    ('51000000-0000-0000-0000-000000000032'::uuid, 'design-systems', 'Module demo: documentation cho UI team', 102, 15, $lesson$Documentation nên có mục đích dùng, ví dụ đúng, ví dụ sai và checklist review. Tài liệu dài nhưng không có ngữ cảnh sẽ ít được dùng.

Bài học hướng dẫn viết doc ngắn cho empty state trong LMS: khi nào dùng, text gì, CTA nào hợp lý.$lesson$),
    ('51000000-0000-0000-0000-000000000033'::uuid, 'design-systems', 'Module demo: review giao diện bằng checklist', 103, 16, $lesson$Checklist review giúp phát hiện lỗi lặp lại: text tràn, contrast thấp, focus thiếu, action không rõ, trạng thái loading bị giật layout.

Người học áp dụng checklist lên màn hình course detail và ghi lại ba điểm cần cải thiện.$lesson$),

    ('51000000-0000-0000-0000-000000000034'::uuid, 'python-data', 'Module demo: notebook reproducible', 101, 17, $lesson$Notebook demo cần chạy lại được từ đầu đến cuối, có cell tải dữ liệu, làm sạch, phân tích và xuất kết quả. Không nên phụ thuộc vào biến được tạo thủ công ở giữa.

Bài học nhấn mạnh việc ghi lại seed, phiên bản dữ liệu và câu hỏi phân tích trước khi vẽ biểu đồ.$lesson$),
    ('51000000-0000-0000-0000-000000000035'::uuid, 'python-data', 'Module demo: làm sạch dữ liệu học tập', 102, 20, $lesson$Dữ liệu LMS có thể thiếu completed_at, trùng enrollment hoặc lesson bị soft delete. Người phân tích cần quyết định rõ cách xử lý từng trường hợp trước khi tính metric.

Demo dùng ví dụ active, dropped, completed enrollment để giải thích vì sao định nghĩa rất quan trọng.$lesson$),
    ('51000000-0000-0000-0000-000000000036'::uuid, 'python-data', 'Module demo: biểu đồ tiến độ khóa học', 103, 16, $lesson$Biểu đồ tốt giúp thấy course nào nhiều học viên bắt đầu nhưng ít hoàn thành. Trục, màu và chú thích phải phục vụ câu hỏi sản phẩm, không chỉ làm đẹp.

Người học tạo một chart đơn giản từ số lesson đã hoàn thành theo course và viết insight một câu.$lesson$),

    ('51000000-0000-0000-0000-000000000037'::uuid, 'ml-product', 'Module demo: framing bài toán ML', 101, 18, $lesson$Trước khi chọn mô hình, cần xác định mục tiêu: dự đoán học viên bỏ học, gợi ý khóa tiếp theo hay chấm điểm câu trả lời. Mỗi mục tiêu cần dữ liệu và thước đo khác nhau.

Bài học giúp product team đặt câu hỏi đúng trước khi yêu cầu kỹ thuật xây model.$lesson$),
    ('51000000-0000-0000-0000-000000000038'::uuid, 'ml-product', 'Module demo: rủi ro dữ liệu thiên lệch', 102, 17, $lesson$Nếu dữ liệu chỉ đến từ một nhóm học viên tích cực, mô hình có thể đưa ra gợi ý không phù hợp cho người mới. Cần kiểm tra phân bố dữ liệu trước khi tin vào kết quả.

Demo dùng dataset enrollment nhỏ để giải thích sample bias bằng ngôn ngữ dễ hiểu.$lesson$),
    ('51000000-0000-0000-0000-000000000039'::uuid, 'ml-product', 'Module demo: đánh giá model bằng sản phẩm', 103, 16, $lesson$Accuracy không phải lúc nào cũng là metric chính. Với LMS, có thể cần đo completion uplift, time-to-first-lesson hoặc mức hài lòng với gợi ý.

Người học viết một giả thuyết sản phẩm và chọn metric kiểm chứng trước khi thử mô hình.$lesson$),

    ('51000000-0000-0000-0000-000000000040'::uuid, 'sql-reporting', 'Module demo: join dữ liệu nhiều schema', 101, 19, $lesson$SageLMS tách schema auth, course, content và challenge. Báo cáo vận hành cần join mềm qua UUID, đồng thời kiểm tra bản ghi mất quan hệ để tránh kết luận sai.

Bài học thực hành join course với lesson và enrollment để tạo báo cáo course overview.$lesson$),
    ('51000000-0000-0000-0000-000000000041'::uuid, 'sql-reporting', 'Module demo: aggregate theo trạng thái', 102, 15, $lesson$Aggregate theo status giúp thấy số course published/draft, enrollment active/pending và attempt graded/pending review. Đây là bảng đầu tiên nên có khi kiểm tra demo data.

Người học viết query GROUP BY status và giải thích ý nghĩa từng nhóm.$lesson$),
    ('51000000-0000-0000-0000-000000000042'::uuid, 'sql-reporting', 'Module demo: truy vấn audit trước bàn giao', 103, 18, $lesson$Trước khi bàn giao môi trường demo, cần truy vấn audit: course không có instructor, lesson không có course, enrollment không có student và lesson text rỗng.

Bài học cho thấy verify SQL quan trọng ngang với seed SQL vì nó tạo bằng chứng thay vì chỉ cảm giác dữ liệu đã ổn.$lesson$),

    ('51000000-0000-0000-0000-000000000043'::uuid, 'kubernetes-basics', 'Module demo: rollout deployment an toàn', 101, 18, $lesson$Một rollout an toàn cần image tag rõ, readiness probe đúng, replica sẵn sàng và rollback plan. Không nên chỉ nhìn pod Running rồi kết luận service dùng được.

Demo chạy rollout status, kiểm tra endpoints và gọi health qua ingress để nối bằng chứng từ Kubernetes tới web app.$lesson$),
    ('51000000-0000-0000-0000-000000000044'::uuid, 'kubernetes-basics', 'Module demo: service discovery trong cluster', 102, 16, $lesson$Các microservice gọi nhau qua DNS nội bộ của Kubernetes. Gateway public route vào service, còn service-to-service traffic nên dùng tên service trong namespace.

Bài học dùng ví dụ gateway gọi auth-service và course-service để giải thích vì sao config host khác local compose.$lesson$),
    ('51000000-0000-0000-0000-000000000045'::uuid, 'kubernetes-basics', 'Module demo: config và secret khi deploy', 103, 17, $lesson$ConfigMap phù hợp với cấu hình không nhạy cảm, còn Secret hoặc ExternalSecret dùng cho password, token và connection string. Quyền đọc secret cần giới hạn theo service account.

Người học kiểm tra manifest deployment để thấy envFrom, secretRef và serviceAccountName được nối với nhau thế nào.$lesson$),

    ('51000000-0000-0000-0000-000000000046'::uuid, 'cicd-quality', 'Module demo: pipeline từ commit tới image', 101, 18, $lesson$Pipeline nên chạy test, build artifact, build image, scan image và push registry theo thứ tự rõ ràng. Mỗi bước cần output có thể kiểm tra lại khi debug.

Bài học liên hệ với việc dùng Artifact Registry tạm thời trong lúc Harbor được hoàn thiện.$lesson$),
    ('51000000-0000-0000-0000-000000000047'::uuid, 'cicd-quality', 'Module demo: quality gate trước deploy', 102, 16, $lesson$Quality gate chặn deploy khi test fail, image scan có lỗi nghiêm trọng hoặc manifest thiếu probe. Gate tốt phải có thông báo rõ để developer biết sửa gì.

Demo có thể dùng một checklist ngắn: unit test, image exists, deployment manifest valid, health endpoint pass.$lesson$),
    ('51000000-0000-0000-0000-000000000048'::uuid, 'cicd-quality', 'Module demo: evidence cho bài DevSecOps', 103, 15, $lesson$Bằng chứng DevSecOps nên gồm log pipeline, image tag/digest, rollout status, health check, smoke API và backup database nếu có thay đổi dữ liệu.

Bài học giúp nhóm chuẩn bị phần trình bày theo evidence thay vì chỉ nói đã triển khai.$lesson$),

    ('51000000-0000-0000-0000-000000000049'::uuid, 'observability', 'Module demo: log có ngữ cảnh', 101, 15, $lesson$Log hữu ích cần có service name, correlation id, user id nếu phù hợp và thông tin lỗi đủ để tái hiện. Không nên log secret hoặc token.

Người học so sánh log gateway và service đích để tìm request đang lỗi ở đâu.$lesson$),
    ('51000000-0000-0000-0000-000000000050'::uuid, 'observability', 'Module demo: metric cho API gateway', 102, 17, $lesson$Gateway cần metric về request count, latency, status code và lỗi auth. Đây là nơi đầu tiên thấy hệ thống có đang phục vụ traffic ổn định hay không.

Bài học mô tả dashboard tối thiểu cho môi trường demo: traffic, error rate, pod restarts và health check.$lesson$),
    ('51000000-0000-0000-0000-000000000051'::uuid, 'observability', 'Module demo: incident note ngắn gọn', 103, 16, $lesson$Khi có sự cố, incident note nên ghi thời gian, triệu chứng, phạm vi ảnh hưởng, nguyên nhân gần nhất, cách khắc phục và việc cần làm sau. Ngắn nhưng đủ bằng chứng.

Demo dùng tình huống ingress timeout hoặc image pull lỗi để viết note bàn giao cho thành viên khác.$lesson$),

    ('51000000-0000-0000-0000-000000000052'::uuid, 'cloud-security', 'Module demo: least privilege cho service', 101, 18, $lesson$Mỗi service chỉ nên có quyền cần thiết để chạy. Service web không cần quyền đọc database secret, còn backend chỉ đọc secret của chính nó.

Bài học giải thích cách service account, Secret và namespace boundary giảm rủi ro khi một pod bị compromise.$lesson$),
    ('51000000-0000-0000-0000-000000000053'::uuid, 'cloud-security', 'Module demo: bảo vệ secret trong repo', 102, 14, $lesson$Secret không nên xuất hiện trong manifest commit lên git. Repo chỉ nên chứa ExternalSecret hoặc tham chiếu tới secret manager, còn giá trị thật nằm ngoài source control.

Người học kiểm tra ví dụ secretRef và phân biệt dữ liệu nhạy cảm với config thông thường.$lesson$),
    ('51000000-0000-0000-0000-000000000054'::uuid, 'cloud-security', 'Module demo: kiểm tra bề mặt public', 103, 16, $lesson$Public endpoint cần tối thiểu: web health, web app, API public được phép và API private có auth. Nếu endpoint nhạy cảm trả dữ liệu không cần token, đó là lỗi thiết kế.

Demo gọi health, login và một endpoint cần auth để xác nhận behavior đúng.$lesson$),

    ('51000000-0000-0000-0000-000000000055'::uuid, 'product-discovery', 'Module demo: giả thuyết người học', 101, 15, $lesson$Mỗi tính năng LMS nên bắt đầu từ giả thuyết: người học gặp vấn đề gì, trong bối cảnh nào và dấu hiệu nào cho thấy giải pháp có ích. Không nên bắt đầu bằng danh sách màn hình.

Bài học hướng dẫn viết giả thuyết cho tính năng continue learning và assessment reminder.$lesson$),
    ('51000000-0000-0000-0000-000000000056'::uuid, 'product-discovery', 'Module demo: interview không dẫn dắt', 102, 17, $lesson$Câu hỏi interview nên hỏi về hành vi thật trong quá khứ, không hỏi người dùng có thích ý tưởng của mình không. Câu trả lời cụ thể đáng tin hơn lời khen chung chung.

Người học viết năm câu hỏi cho học viên đã bỏ dở khóa học giữa chừng.$lesson$),
    ('51000000-0000-0000-0000-000000000057'::uuid, 'product-discovery', 'Module demo: ưu tiên cơ hội sản phẩm', 103, 18, $lesson$Không phải pain point nào cũng cần làm ngay. Nhóm nên đánh giá impact, confidence, effort và liên hệ với mục tiêu học tập hoặc vận hành.

Bài học thực hành xếp hạng ba cơ hội: search course, progress reminder và instructor analytics.$lesson$),

    ('51000000-0000-0000-0000-000000000058'::uuid, 'learning-experience', 'Module demo: thiết kế hành trình học', 101, 16, $lesson$Một hành trình học tốt có điểm bắt đầu rõ, mục tiêu từng module và phản hồi sau mỗi bài kiểm tra. Học viên cần biết mình đang ở đâu và bước tiếp theo là gì.

Demo dùng course detail để chỉ ra title, lesson order, assessment và trạng thái enrollment hỗ trợ hành trình này ra sao.$lesson$),
    ('51000000-0000-0000-0000-000000000059'::uuid, 'learning-experience', 'Module demo: động lực hoàn thành khóa học', 102, 15, $lesson$Động lực đến từ mục tiêu rõ, tiến độ nhìn thấy được và feedback kịp thời. Nếu khóa học chỉ là danh sách bài rời rạc, học viên dễ bỏ dở.

Bài học gợi ý thêm milestone nhỏ sau mỗi nhóm lesson để tăng cảm giác tiến bộ.$lesson$),
    ('51000000-0000-0000-0000-000000000060'::uuid, 'learning-experience', 'Module demo: feedback sau assessment', 103, 18, $lesson$Feedback tốt không chỉ nói đúng hay sai, mà chỉ ra người học nên ôn phần nào. Với câu essay, rubric rõ giúp giảng viên chấm nhất quán hơn.

Người học thiết kế một feedback message ngắn cho bài kiểm tra DevSecOps.$lesson$),

    ('51000000-0000-0000-0000-000000000061'::uuid, 'saas-marketing', 'Module demo: activation cho SaaS LMS', 101, 16, $lesson$Activation là khoảnh khắc người dùng nhận giá trị đầu tiên. Với LMS, đó có thể là ghi danh thành công, mở lesson đầu tiên hoặc hoàn thành bài đầu tiên.

Bài học giúp phân biệt signup với activation để team không tối ưu sai chỗ.$lesson$),
    ('51000000-0000-0000-0000-000000000062'::uuid, 'saas-marketing', 'Module demo: retention cohort', 102, 17, $lesson$Retention cohort cho thấy người học có quay lại sau ngày đầu, tuần đầu hoặc sau khi hoàn thành một module không. Dữ liệu này quan trọng hơn tổng số tài khoản.

Người học phác thảo bảng cohort đơn giản dựa trên ngày enrollment và ngày lesson completed.$lesson$),
    ('51000000-0000-0000-0000-000000000063'::uuid, 'saas-marketing', 'Module demo: growth experiment', 103, 18, $lesson$Growth experiment cần giả thuyết, đối tượng, thay đổi, metric chính và thời gian chạy. Nếu không định nghĩa trước, nhóm dễ diễn giải kết quả theo cảm tính.

Bài học đưa ví dụ thử email nhắc học cho nhóm đã ghi danh nhưng chưa mở lesson đầu tiên.$lesson$),

    ('51000000-0000-0000-0000-000000000064'::uuid, 'demo-cloud-native', 'Demo deep dive: từ DNS tới pod web', 101, 18, $lesson$Request từ trình duyệt đi tới domain sagelms.id.vn, qua HTTP(S) Load Balancer, vào Ingress, tới service web rồi mới tới container nginx. Đây là đường đi cần trình bày khi chứng minh web app đã public thành công.

Khi demo, mở health endpoint trước để xác nhận đường public ổn, sau đó mở trang web và đăng nhập bằng tài khoản student.$lesson$),
    ('51000000-0000-0000-0000-000000000065'::uuid, 'demo-cloud-native', 'Demo deep dive: gateway và JWT', 102, 20, $lesson$Frontend gọi login qua gateway để lấy access token. Các request nghiệp vụ sau đó gửi Authorization header để gateway kiểm tra và chuyển tiếp user context cho service phía sau.

Bài học này phù hợp để demo khác biệt giữa endpoint public như health/login và endpoint private cần token.$lesson$),
    ('51000000-0000-0000-0000-000000000066'::uuid, 'demo-cloud-native', 'Demo deep dive: bằng chứng bàn giao GKE', 103, 19, $lesson$Một bản bàn giao GKE nên có bằng chứng: deployment READY, pod không restart bất thường, domain HTTPS hoạt động, API trả dữ liệu demo, database backup completed và seed verify pass.

Người học có thể dùng checklist này để trình bày phần DevSecOps: không chỉ deploy được, mà còn chứng minh hệ thống đang phục vụ dữ liệu thật.$lesson$)
)
INSERT INTO content.lessons (
    id,
    course_id,
    instructor_id,
    title,
    type,
    content_url,
    text_content,
    sort_order,
    duration_minutes,
    is_published,
    created_at,
    updated_at
)
SELECT
    lr.id,
    tc.course_id,
    tc.instructor_id,
    lr.title,
    'TEXT',
    NULL,
    lr.text_content,
    lr.sort_order,
    lr.duration_minutes,
    TRUE,
    NOW() - INTERVAL '1 day',
    NOW()
FROM lesson_rows lr
JOIN target_courses tc ON tc.course_key = lr.course_key
ON CONFLICT (course_id, sort_order) WHERE is_deleted = FALSE DO UPDATE SET
    instructor_id = EXCLUDED.instructor_id,
    title = EXCLUDED.title,
    type = EXCLUDED.type,
    content_url = EXCLUDED.content_url,
    text_content = EXCLUDED.text_content,
    duration_minutes = EXCLUDED.duration_minutes,
    is_published = TRUE,
    is_deleted = FALSE,
    updated_at = NOW();

COMMIT;
