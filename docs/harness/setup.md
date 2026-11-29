# SmartOrder Mobile harness — setup và cách dùng

## Workflow và nơi lưu task

`AGENTS.md` chuyển yêu cầu triển khai vào [workflow.md](workflow.md): tự chọn luồng ngắn, chẩn đoán hoặc lập kế hoạch epic/story. Nhánh lớn gọi các skill planning trước, rồi tiếp tục BMAD Build cho từng story sẵn sàng theo phụ thuộc. Pocock bổ trợ chẩn đoán, TDD và retro; không tạo tracker hoặc review diff thứ hai.

Nguồn task duy nhất là `_bmad-ouput/implementation-artifacts/` theo cấu hình hiện tại. `UI-001-small-screen-clipping.md` là standalone spec có `status: draft`; chưa có sprint/epic nên không tạo `sprint-status.yaml` giả. Khi có sprint thật, dùng BMAD Sprint Planning để tạo và quản lý trạng thái theo schema của nó.

## Phiên bản và cài đặt

Đã có BMAD **6.12.4**, target **codex**, theo `_bmad/_config/manifest.yaml` và package npm đã cache trên máy. Giữ nguyên các module sẵn có: core/bmm 6.12.4, bmb v2.2.2, tea v1.27.2, bmad-loop v0.13.2. Không cài lại hay nâng cấp trong đợt chuyển harness này.

Cài core + BMM cho Codex từ root repo trên máy mới:

```powershell
npx bmad-method@6.12.4 install --directory . --modules bmm --tools codex --output-folder _bmad-ouput
```

Đây là lệnh tái cài tối thiểu, không tái tạo toàn bộ module bổ sung. Cú pháp đã đối chiếu `install --help` của CLI 6.12.4 trên máy; chưa chạy lại installer vì repo đã có cấu hình. Dùng override `_bmad/custom/config.toml` khi cần tùy chỉnh bền vững; không sửa file installer-managed để thay chính sách dự án.

Matt Pocock được cài bằng trình `skill-installer` của Codex từ `mattpocock/skills`, dạng bản sao có thể sửa trong `.agents/skills/`, không cài plugin trùng. Các đường dẫn nguồn: `skills/engineering/diagnosing-bugs`, `tdd`, `retro`, `setup-matt-pocock-skills`; phụ thuộc `skills/productivity/writing-for-agents`. Đã tải từ nhánh main ngày 15/11/2026; không có SHA nguồn được lưu ở lần cài đó, nên không tuyên bố bản pin tái lập tuyệt đối.

Lệnh đã dùng (đường dẫn trình cài là riêng máy, đổi theo vị trí Codex trên máy mới):

```powershell
python C:/Users/HP/.codex/skills/.system/skill-installer/scripts/install-skill-from-github.py --repo mattpocock/skills --path skills/engineering/diagnosing-bugs skills/engineering/tdd skills/engineering/retro skills/engineering/setup-matt-pocock-skills --dest D:/Doan/Mobile/.agents/skills
python C:/Users/HP/.codex/skills/.system/skill-installer/scripts/install-skill-from-github.py --repo mattpocock/skills --path skills/productivity/writing-for-agents --dest D:/Doan/Mobile/.agents/skills
```

Các thư mục đã tồn tại thì không chạy lại để ghi đè. Setup của Pocock chưa chạy; việc theo dõi task tiếp tục thuộc BMAD.

## Cách gọi thực tế

Mở phiên mới: `codex -C D:/Doan/Mobile`. Mô tả công việc bình thường để dùng điều phối trong `AGENTS.md`, hoặc gọi tường minh:

```text
$bmad-build _bmad-ouput/implementation-artifacts/UI-001-small-screen-clipping.md
$diagnosing-bugs Chẩn đoán lỗi đã mô tả trong UI-001.
$tdd Viết test hồi quy cho hành vi đã chốt trong UI-001.
$retro Đánh giá môi trường/harness của phiên chạy UI-001; chỉ đề xuất cải thiện.
```

UI-001 còn thiếu dữ kiện; lời gọi build ở trên là cách tiếp tục sau này, không cho phép bỏ qua chỗ trống để tự sửa app. Điểm vào BMAD dùng:

```powershell
uv run --no-cache "D:/Doan/Mobile/_bmad/scripts/render_skill.py" --project-root "D:/Doan/Mobile" --skill "D:/Doan/Mobile/.agents/skills/bmad-build"
```

Renderer tạo snapshot rồi in đường dẫn workflow. Đã chạy thành công và đọc snapshot trong phiên kiểm tra trước; chưa thực thi toàn bộ workflow.

## Bằng chứng nhận diện Codex

Ngày 15/11/2026, Codex CLI 0.169.0-alpha.11.1 mở hai phiên mới ở root repo, sandbox read-only:

- Phiên `01a1df3f-701c-70d0-a6c4-fb1705bbde1f`: catalog có bmad-build, bmad-build-auto, diagnosing-bugs, tdd.
- Phiên `01a1df40-37e3-70a3-9f87-441e182458f5`: `$retro` nạp nội dung skill; đây là skill explicit-only, không xuất hiện trong catalog tự động.
- Các phiên là ephemeral, kết quả được quan sát trong hội thoại; không tuyên bố có transcript bền vững tại repo.
- CLI cảnh báo giới hạn quét skill toàn cục và loại 1.637 skill khỏi context. Các skill mục tiêu trên được xác minh, không suy ra mọi skill đều được nạp.

Các skill HS có thể còn xuất hiện trong context phiên đang mở sau khi xóa file. Mở phiên mới để làm mới catalog. Tự động đi qua toàn bộ harness chưa được kiểm chứng bằng một lần sửa app; UI-001 là lần thử dự kiến.

## Kiểm kê chuyển khỏi HS

Đã gỡ trong đợt này:

- Toàn bộ `.agents/skills/hs-brainstorm/`, `hs-build/`, `hs-design/`, `hs-plan/`, `hs-review/`, `hs-ship/`, `hs-verify/`.
- `.agents/agents/hs-scout.md`, `hs-reviewer.md`, `hs-shipper.md`.
- `.hs.json`, `hs.settings.json`, `skills-lock.json` (lock chỉ chứa sáu entry HS, không có skill khác).
- Hai ignore rule cũ `3.harness/` và `.harness/state/` trong `.gitignore`.

Giữ nguyên tài liệu nghiệp vụ, báo cáo UI/audit và mọi skill BMAD/Pocock. `hs-design` là hướng dẫn Framer/Tailwind chỉ thuộc bộ cũ, không phải tài liệu thiết kế Flutter. Tham chiếu `.harness/pipeline.yaml` trong skill BMAD CI là nền tảng Harness CI khác, nên giữ nguyên. Các file `.claude/`, `.cursor/`, `.kiro/`, `.harness/specs/INDEX.md` đã ở trạng thái deleted trước đợt này; không khôi phục hoặc tính là file vừa gỡ.

Danh sách file gỡ chi tiết và trạng thái Git trước đợt nằm trong `audit/harness-2026-11-15/` (local, gitignored). Kết quả baseline ở [verification.md](verification.md) và được tham chiếu từ task UI-001.
