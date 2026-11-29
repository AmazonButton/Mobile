# Xác minh SmartOrder Mobile

## Chọn bằng chứng theo công việc

Chọn kiểm tra từ hành vi thay đổi và tiêu chí chấp nhận trong task BMAD. Nếu thay đổi thuộc nhiều nhóm, áp dụng tất cả nhóm liên quan. Kết quả build không thay thế kiểm tra UI hay nghiệp vụ; test mock không chứng minh tích hợp thật.

### Sửa UI

1. Tái hiện tại đúng kích thước từng gây lỗi. Ghi chiều rộng × chiều cao theo logical px, hướng màn hình, text scale, trạng thái bàn phím và dữ liệu liên quan. Nếu chưa biết kích thước lỗi, tìm trong báo cáo/test hoặc hỏi; không gọi một kích thước phỏng đoán là đã tái hiện.
2. Kiểm tra lại kích thước đó sau sửa và ít nhất một kích thước rộng hơn. Giữ dữ liệu và điều kiện so sánh rõ ràng; kiểm tra chữ dài, cuộn và bàn phím nếu liên quan.
3. Thực hiện thao tác bị ảnh hưởng: chạm, mở/đóng sheet, quay lại, nhập liệu, cuộn hoặc xác nhận. Với animation, kiểm tra trạng thái đầu, chuyển động và trạng thái kết thúc; ảnh tĩnh không chứng minh animation hoạt động.
4. Chạy widget test phù hợp. Khi có runtime, quan sát trên emulator/thiết bị và lưu ảnh trước/sau hoặc video khi cần chứng minh chuyển động. Ghi thiết bị, nền tảng, viewport và đường dẫn artifact vào task; che dữ liệu nhạy cảm.

Chỉ đánh dấu UI đạt trong phạm vi đã quan sát. Nếu chỉ chạy widget tests, ghi rõ phần runtime/thao tác/animation chưa được kiểm tra là **chưa xác minh**, không suy ra từ việc APK build thành công.

### Sửa logic

Chạy test liên quan đến provider, service, model hoặc hành vi widget thay đổi. Khi lỗi tái hiện được bằng test, dùng `tdd`: chứng minh test thất bại do đúng lỗi trước sửa, rồi đạt sau sửa. Nếu đã sửa trước khi thêm test, ghi rõ chưa có bằng chứng red; không hoàn tác thay đổi của người khác để tạo bằng chứng.

Kiểm tra qua giao diện công khai, với kết quả kỳ vọng từ yêu cầu/contract. Ghi mock/fixture được dùng và giới hạn của chúng. Nếu không thể thêm test hồi quy, ghi lý do và bằng chứng thay thế. Mở rộng bộ test khi sửa state/component dùng chung hoặc khi phát hiện ảnh hưởng ngoài phạm vi ban đầu.

### Thay đổi luồng nghiệp vụ

Chạy thử luồng bị ảnh hưởng từ trạng thái đầu tới kết quả quan sát được. Liệt kê từng bước, kết quả kỳ vọng/thực tế và loại môi trường. Kiểm tra nhánh lỗi, hủy, thử lại hoặc gửi lặp khi thay đổi chạm tới chúng.

Ví dụ phạm vi cần tách rõ: tạo đơn → nhận ID từ server → mở thanh toán → đọc lại trạng thái; kết nối nút → nhận xác nhận → cấu hình sản phẩm; yêu cầu trả nút → cửa hàng nhận → hoàn cọc. Chỉ đưa các bước thực sự thuộc task vào checklist. Không đồng nhất đặt nhanh qua `deviceId` với đặt hàng vãng lai, gửi yêu cầu trả với đã hoàn tiền, hay đóng trang thanh toán với thanh toán thành công.

Nếu thiếu backend, fixture, cấu hình provider, emulator hoạt động hoặc thiết bị thật, ghi từng bước phụ thuộc là **chưa xác minh**, kèm điều kiện để chạy tiếp. Không dùng timer, mock hoặc phản hồi UI để khẳng định phần cứng/thanh toán thật thành công. Giao dịch thật và xác minh danh tính thật cần phạm vi được người dùng cho phép; ưu tiên môi trường kiểm thử cô lập.

## Lệnh và thư mục chạy

Tất cả lệnh dưới đây chạy tại root repo `D:\Doan\Mobile`, không chạy trong `android/` hoặc thư mục test. `<...>` là giá trị cần thay, không phải đối số nguyên văn. Đây là hướng dẫn lệnh, **không phải kết quả đã chạy thành công**.

| Mục đích | Lệnh | Căn cứ / điều kiện |
| --- | --- | --- |
| Chuẩn bị dependency | `flutter pub get` | `pubspec.yaml`, `pubspec.lock`; cần SDK và quyền truy cập nguồn dependency nếu cache chưa đủ |
| Lint và type analysis | `flutter analyze --no-pub` | `analysis_options.yaml`; không có lệnh typecheck riêng |
| Test liên quan | `flutter test --no-pub <test-path> [<test-path> ...]` | `test/`, dependency `flutter_test`; chọn file thật theo thay đổi |
| Bộ test mặc định | `flutter test --no-pub` | Bộ `test/`; không thay thế các suite riêng bên dưới |
| Coverage khi cần | `flutter test --no-pub --coverage --reporter expanded` | Lệnh coverage có trong `AUDIT_HANDOFF.md`; coverage không thay thế kiểm tra hành vi |
| Audit yêu cầu | `flutter test --no-pub audit_tests/capstone_requirements_test.dart audit_tests/provisioning_requirements_test.dart --reporter expanded` | Assertions yêu cầu riêng; lịch sử có lỗi, cần ghi kết quả hiện tại trung thực |
| Liệt kê target | `flutter devices` | Chọn ID thiết bị thực tế, không mặc định emulator đang online |
| Build Android debug | `flutter build apk --debug --no-pub` | Lệnh Flutter cho target `android/`; cần Android SDK/toolchain, Java phù hợp cấu hình JVM 17 |
| Chạy theo script repo | `.\run-local.ps1 -Device <device-id>` | `run-local.ps1` yêu cầu `goong.local.json`, chuyển cwd về root và gọi `flutter run` |
| Chạy với API local rõ ràng | `flutter run -d <device-id> --dart-define-from-file=goong.local.json --dart-define=API_BASE_URL=<local-api-url>` | `lib/services/api_config.dart`; backend phải được khởi động riêng và truy cập được từ target |
| Smoke HTTP local trên Android | `flutter test --no-pub integration_test/local_mobile_test.dart -d <device-id> --dart-define-from-file=<local-fixture-config.json>` | File config cục bộ phải chứa các define được mô tả bên dưới; chưa có bằng chứng chạy thành công trong lần thiết lập harness |

Các lệnh Flutter chuẩn được chọn từ cấu trúc package/target; chúng không phải script CI đã được kiểm chứng. Đọc manifest và cấu hình hiện tại trước khi dùng. Với thay đổi chỉ tài liệu, kiểm tra nội dung, đường dẫn và diff; không cần chạy test/build ứng dụng.

## Điều kiện môi trường

- Dart SDK phải thỏa `pubspec.yaml` (hiện `^3.11.5`), Flutter phải tương thích. Chỉ dùng `--no-pub` khi dependencies đã resolve và phù hợp manifest/lockfile; nếu chưa, chạy `flutter pub get` và kiểm tra thay đổi lockfile.
- `run-local.ps1` không khởi động backend. API mặc định trong `api_config.dart` trỏ tới dịch vụ remote; truyền URL local rõ ràng khi chạy kiểm thử tích hợp. Không in nội dung `.env`, token hoặc khóa trong `goong.local.json` vào báo cáo.
- `integration_test/local_mobile_test.dart` cần backend cô lập đã seed và các define `API_BASE_URL`, `AUDIT_ACCESS_TOKEN`, `AUDIT_DEVICE_NAME`, `AUDIT_ORDER_CODE`. Test chỉ chấp nhận host `127.0.0.1`, `localhost`, `10.0.2.2`. Với emulator Android, dùng địa chỉ host phù hợp hoặc thiết lập `adb reverse` đúng cổng trước khi chạy. File fixture chứa token phải nằm ở vị trí cục bộ được ignore; không commit hoặc đính kèm nội dung bí mật.
- Test dưới `test/` có thể dùng HTTP mock dù tên chứa `integration`; đọc setup trước khi kết luận. `integration_test/` cần target phù hợp. Provisioning BLE/Wi-Fi thật cần phần cứng và ACK thật.
- Google/OAuth, Firebase/FCM và Didit có điều kiện tích hợp riêng trong `F13_SETUP.md`. Windows có runner nhưng không mặc định hỗ trợ đầy đủ các plugin/tính năng Android. Chưa có target web/iOS hoặc backend source được xác định trong checkout này.

## Ghi bằng chứng vào task BMAD

BMAD là nơi duy nhất theo dõi task. Resolve cấu hình bằng `uv run _bmad/scripts/resolve_config.py --project-root D:/Doan/Mobile`; dùng đường dẫn `modules.bmm.implementation_artifacts` sau khi thay `{project-root}`. Hiện là `_bmad-ouput/implementation-artifacts/`.

Ghi kế hoạch kiểm tra và kết quả thực tế vào phần `Verification` của spec/story đang xử lý; thêm diễn biến vào `Implementation Notes` nếu cần. Giữ nguyên lịch sử và nội dung intent đã chốt. Cập nhật `sprint-status.yaml` hiện có theo quy tắc BMAD, không tự tạo story key. Vị trí BMAD và bản ghi đầu tiên UI-001 đã được người dùng cho phép; standalone spec dùng status frontmatter, không cần tạo sprint giả hoặc tracker song song.

Mỗi lượt ghi đủ:

```text
Thời điểm / người hoặc agent chạy:
Revision và phạm vi working tree đang kiểm tra:
Môi trường: Flutter/Dart, target, backend local/mock, fixture (không có secret)
Lệnh chính xác đã che secret và thư mục chạy:
Kết quả: ĐẠT | KHÔNG ĐẠT | CHƯA XÁC MINH
Exit code / số test đạt-lỗi / diagnostics:
UI: viewport, text scale, bàn phím, thao tác/animation đã quan sát
Luồng nghiệp vụ: từng bước + kỳ vọng + thực tế + trạng thái
Bằng chứng: đường dẫn log/ảnh/video và phạm vi chúng chứng minh
Phần chưa xác minh: nguyên nhân, điều kiện chạy tiếp
Review: kết quả review tích hợp BMAD; kiểm tra lại sau sửa nếu có
Retro: đề xuất cải thiện harness từ bằng chứng của lượt này
```

Lệnh tìm thấy trong cấu hình, lệnh chưa chạy và kết quả lịch sử phải được ghi riêng với kết quả của working tree hiện tại. Build thành công với test thất bại không phải toàn bộ task đạt. Không đổi assertion nghiệp vụ chỉ để làm xanh baseline, không đánh dấu bước chưa chạy là đạt. Báo cáo cuối nêu task path, kết quả thực tế và giới hạn còn lại.

## Baseline 15/11/2026 — trước sửa ứng dụng

Root chạy: `D:\Doan\Mobile`. Nhánh: `ThanhNguyen120105/feat/mobile-remaining-updates`. HEAD: `c898ac2567ceaea01eb27bc8e47e3248ed4c73d3`, kèm nhiều thay đổi/untracked có trước; kết quả này thuộc working tree, không chỉ thuộc HEAD. Flutter 3.47.7 stable, Dart 3.13.5 theo metadata SDK local.

- `flutter analyze --no-pub`: **KHÔNG ĐẠT**, exit 1, 167,8 giây; 0 error, 1 warning, 2 info. Warning unused `_showAssignProductSheet` tại `lib/screens/home_screen.dart:290`; info thiếu ngoặc if tại `lib/services/goong_service.dart:24`; relative import tại `test/order_product_image_test.dart:2`. Log: `audit/harness-2026-11-15/analyze-elevated.log`.
- `flutter test --no-pub --reporter expanded`: **KHÔNG ĐẠT**, exit 1, 1 phút 39 giây; **523 đạt / 12 lỗi**. Log: `audit/harness-2026-11-15/test-elevated.log`. Các lỗi hiện hữu trước sửa app, chưa chẩn đoán nguyên nhân trong đợt dựng khung:
  - `centralized_state_test.dart`: cập nhật sản phẩm và notify; quản lý active/history orders; cập nhật thiết bị phản ánh lên UI (3).
  - `devices_api_integration_test.dart`: hiển thị thiết bị từ provider (1).
  - `logout_flow_test.dart`: xác nhận logout, thu hồi token, điều hướng LoginScreen (1).
  - `sample_a_screens_test.dart`: bộ lọc thiết bị; mở tracking/history/detail của đơn hàng (2).
  - `splash_screen_test.dart`: điều hướng DashboardScreen với token hợp lệ (1).
  - `notification_routing_test.dart`: ORDER_CREATED, ORDER_STATUS_CHANGED, orderId hợp lệ, debounce click liên tiếp (4).
- Lần chạy analyze/test đầu trong sandbox không sinh output, đã dừng và chạy lại với quyền truy cập SDK/cache ngoài workspace. Không tính các lần bị dừng là pass hoặc lỗi ứng dụng.
- Chưa chạy build APK, `audit_tests/`, test trên thiết bị, backend local, thanh toán thật hoặc kiểm tra UI runtime trong đợt dựng khung. UI-001 chưa có dữ kiện tái hiện; các bước UI và nghiệp vụ liên quan là **CHƯA XÁC MINH**.
- Evidence local (gitignored): `audit/harness-2026-11-15/` chứa trạng thái Git đầu lượt, HEAD, hash nguồn ban đầu, danh sách file HS đã gỡ, log và exit code. Tóm tắt kết quả giữ trong tài liệu này để vẫn đọc được khi không có log local.
- Đối chiếu SHA-256 sau kiểm tra: toàn bộ file đã snapshot trong lib/test/integration_test/audit_tests/android/windows/assets (loại cache/build), cùng pubspec.yaml, pubspec.lock, analysis_options.yaml giữ nguyên. `git diff --check` không có lỗi khoảng trắng; có cảnh báo chuẩn hóa LF/CRLF. Không commit/push.
