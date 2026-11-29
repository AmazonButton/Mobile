# Dry-run định tuyến — 15/11/2026

Chỉ diễn tập kế hoạch, không kích hoạt workflow triển khai, không tạo PRD/epic/sprint thật cho một tính năng chưa được giao xây. Đối chiếu entry skills và schema BMAD 6.12.4 trên đĩa. Các ID dưới đây chỉ minh họa, không phải ticket mới.

## A. “Sửa widget bị cắt trên màn hình nhỏ”

**Kết quả định tuyến: nhánh chẩn đoán.** Tái sử dụng UI-001 nếu người dùng đang chỉ task đó. UI-001 hiện thiếu màn hình, widget, viewport và bước tái hiện; chưa đủ để Build.

Kế hoạch: đọc UI-001/code liên quan → đọc diagnosing-bugs → thu thập dữ kiện quan trọng còn thiếu → tái hiện → cập nhật nguyên nhân/kế hoạch/AC → bmad-build theo đường dẫn UI-001 → TDD nếu tái hiện được bằng widget test → kiểm tra đúng viewport lỗi và một viewport rộng hơn, thao tác/animation → review tích hợp → ghi kết quả.

Nếu prompt đã nêu rõ widget/file, viewport, bước tái hiện và nguyên nhân có bằng chứng, chọn Build ngắn; không lập epic/sprint. Đây vẫn là regression hành vi nên không đủ điều kiện lightweight. Không tự suy đoán đây là device_detail_screen chỉ từ tên ticket.

**Kết quả kiểm tra:** PASS cho routing và giới hạn planning-only. Chặn build bởi dữ kiện thiếu; chưa chạy diagnosing-bugs, regression test, UI runtime hoặc Build trong dry-run.

## B. “Thêm luồng đặt hàng vãng lai”

**Kết quả định tuyến: lập kế hoạch lớn**, vì có ranh giới danh tính, tạo đơn, thanh toán và theo dõi đơn. Repo Mobile hiện có quickReorder(deviceId), không phải bằng chứng guest checkout. Backend source không nằm trong checkout.

Các quyết định quan trọng cần làm rõ trước khi coi spec sẵn sàng: guest có nghĩa không đăng nhập hay không có thiết bị; có OTP không; chọn/giao hàng và thông tin nhận hàng; COD/PayOS hoặc phương thức khác; cách truy cập lại đơn và quyền hủy; contract backend hiện có. Không tự thêm backend vào phạm vi được phép.

Chuỗi dự kiến: bmad-prd Create/Update Fast path → bmad-spec Create/Update slug guest-order → bmad-architecture Fast path và bmad-ux nếu cần → bmad-create-epics-and-stories với đường dẫn các input → bmad-sprint-planning (gate PASS) → bmad-build từng story sẵn sàng.

Phân rã minh họa, chưa phải yêu cầu đã chốt:

| Epic/story dự kiến | Kết quả có thể nghiệm thu | Phụ thuộc |
| --- | --- | --- |
| E1 / 1.1 | Khách duyệt/chọn mặt hàng qua luồng guest đã chốt | Định nghĩa guest, catalog contract |
| E1 / 1.2 | Khách nhập và kiểm tra thông tin giao nhận | 1.1, quy tắc địa chỉ/nhận hàng |
| E2 / 2.1 | Gửi đơn một lần và xử lý lỗi/thử lại đúng contract | 1.2, guest order API và quyền truy cập |
| E2 / 2.2 | Theo dõi kết quả thanh toán nếu có trong phạm vi | 2.1, quyết định phương thức và payment contract |
| E2 / 2.3 | Khách truy cập lại đơn theo cơ chế đã chốt | 2.1, contract nhận diện/quyền đọc đơn |

Kịch bản dispatch giả định: nếu 1.1 đã done, 1.2 đủ đầu vào nhưng 2.1 thiếu guest order API, tiếp tục 1.2; ghi blocker 2.1 và chưa dispatch 2.2/2.3. Nếu chỉ payment provider chặn 2.2 còn 2.1 đã done và 2.3 đủ contract, tiếp tục 2.3. Không giả lập một thanh toán thành công để mở khóa story.

**Kết quả kiểm tra:** PASS cho routing, dependency và bỏ qua story bị chặn. Chưa đạt readiness thực tế vì quyết định nghiệp vụ/contract còn thiếu. Không tạo SPEC.md/stories.yaml thủ công để vượt gate; không chạy Build hoặc sửa app.

## C. “Sửa một lỗi chính tả trong tài liệu”

**Kết quả định tuyến: lightweight.** Yêu cầu chỉ rõ chuỗi và file Markdown hiện có; không thay đổi runtime, contract, dependency, generated file hoặc luồng nghiệp vụ; phạm vi dưới ba file và có thể xác minh bằng đọc lại chuỗi cùng `git diff --check`.

Kế hoạch: kiểm tra file/trạng thái Git → nêu lightweight → sửa đúng chuỗi → chạy tìm kiếm đích và `git diff --check` cho file → bàn giao ngắn. Không resolve config, không tạo spec/task, không render Build, không gọi subagent/review/retro và không chạy Flutter test/build.

Nếu khi đọc file phát hiện chuỗi là tên API, enum, ID hoặc thuật ngữ hợp đồng được dùng ở nơi khác, gate thất bại; định tuyến lại thay vì tự coi là lỗi chính tả.

**Kết quả kiểm tra:** PASS cho lightweight gate và điều kiện nâng cấp luồng.

## Đối chiếu khả năng và giới hạn

- Đã đọc tên/activation của bmad-prd, bmad-spec, bmad-architecture, bmad-ux, bmad-create-epics-and-stories, bmad-sprint-planning, bmad-build và bmad-build-auto. UX có Create/Update/Validate, tạo DESIGN.md và EXPERIENCE.md; không giả định cùng kiểu renderer.
- Spec kernel có writer/memlog riêng; Story Breakdown của bmad-spec không chạy headless. Dispatcher dùng nhánh epic/sprint thay thế.
- Sprint status không có `blocked`; blocker nằm trong task, scheduler đọc dependency từ mô tả Markdown.
- Build Present có commit mặc định và lệch trạng thái spec done/sprint review: harness giữ chỉ thị không commit và chỉ đóng story khi đủ bằng chứng.
- Đây là kiểm tra thiết kế bằng đọc và walkthrough, không phải kiểm thử tự động hoặc chạy toàn trình. Không có thay đổi app hay baseline mới trong lượt này.
- Kiểm tra filesystem: các entry skill được tham chiếu và liên kết Markdown nội bộ của AGENTS/workflow/routing-examples đều tồn tại. `git diff --check` không có lỗi khoảng trắng ở diff tracked (có cảnh báo LF/CRLF).
