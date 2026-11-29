# Điểm vào chung của harness

Áp dụng cho yêu cầu triển khai trong SmartOrder Mobile. Đây là hướng dẫn điều phối cho coding agent, không phải daemon tự chạy ngoài phiên. Đọc yêu cầu mới nhất và phạm vi được phép trước khi chọn nhánh. Yêu cầu chỉ lập kế hoạch dừng trước sửa app, chạy build và review diff ứng dụng.

## 1. Tiếp nhận và định tuyến

Áp dụng lightweight gate trong `AGENTS.md` trước. Nếu đạt, thực hiện luồng siêu ngắn ở mục 3 và không resolve BMAD config. Nếu không đạt, đọc trạng thái Git, code/test liên quan và task BMAD đang có. Giữ thay đổi sẵn có; chỉ tiếp tục task cũ khi khớp yêu cầu hiện tại. Resolve config bằng `_bmad/scripts/resolve_config.py`; dùng output paths thực tế, không tạo tracker song song. Trước khi Build tạo hoặc tái sử dụng task, giữ nhánh đã chọn, lý do, phạm vi, điều kiện hoàn tất, câu hỏi và bằng chứng chẩn đoán trong ngữ cảnh phiên; ghi chúng vào task ngay khi Build xác lập task đó. Không tạo tracker tạm hoặc task song song chỉ để vượt khoảng thời gian trước Build.

| Dấu hiệu | Nhánh | Thứ tự |
| --- | --- | --- |
| Đạt toàn bộ lightweight gate trong `AGENTS.md` | Siêu ngắn | Kiểm tra phạm vi → sửa tối thiểu → một check hẹp → bàn giao ngắn |
| Thay đổi nhỏ nhưng có hành vi, regression coverage hoặc rủi ro vượt lightweight gate | Build ngắn | Tiêu chí nghiệm thu → `bmad-build` lập spec/task và triển khai |
| Lỗi có biểu hiện nhưng chưa biết nguyên nhân | Chẩn đoán | `diagnosing-bugs` → cập nhật bằng chứng/kế hoạch trong task → `bmad-build` → regression test phù hợp |
| Nhiều khả năng độc lập, nhiều story hoặc hợp đồng liên tầng chưa rõ | Lập kế hoạch lớn | PRD/spec → kiến trúc/UX cần thiết → epic/story → readiness/sprint → build story sẵn sàng |

Không đo độ lớn chỉ bằng số câu trong prompt. Nếu điều tra một lỗi nhỏ phát hiện thay đổi nghiệp vụ lớn, cập nhật nhánh và nêu lý do; hỏi khi điều đó mở rộng phạm vi người dùng đã giao.

## 2. Skill và cách kích hoạt đã đối chiếu

Căn cứ BMAD 6.12.4 đang cài. Mỗi tên dưới đây tương ứng `.agents/skills/<tên>/SKILL.md`; đọc file entry trước khi gọi, rồi đọc đầy đủ các bước nó chỉ tới. Các ví dụ là prompt cho skill, không phải lệnh shell.

| Skill | Intent/input truyền vào | Đầu ra và lưu ý |
| --- | --- | --- |
| `bmad-prd` | Create/Update; yêu cầu, tài liệu hiện có; Fast path | PRD và memlog; chỉ tạo/bổ sung khi yêu cầu chưa được tài liệu hóa đủ |
| `bmad-spec` | Create/Update; nguồn yêu cầu và slug ổn định | Spec folder: `SPEC.md`, `.memlog.md`, companions. Skill là writer duy nhất cho kernel; không tự patch SPEC.md |
| `bmad-architecture` | Create/Update; spec, code và ràng buộc; Fast path | Architecture spine cho quyết định cần thống nhất giữa các story |
| `bmad-ux` | Yêu cầu UI và luồng tương tác của tính năng | Đọc entry và thực hiện khi thiếu UX contract cần cho epic planning |
| `bmad-create-epics-and-stories` | PRD, architecture, UX contract khi có UI | `epics.md` với Epic N / Story N.M, yêu cầu và tiêu chí chấp nhận |
| `bmad-sprint-planning` | Intent `sprint-planning`, các epic files | Readiness gate rồi sinh/merge `sprint-status.yaml`; giữ trạng thái hiện có |
| `bmad-build` | Story key + epic source, hoặc đường dẫn spec hiện có | Spec triển khai, code, verification và review tích hợp |

`bmad-build` phải chạy renderer đúng entry: `uv run --no-cache "{project-root}/_bmad/scripts/render_skill.py" --project-root "{project-root}" --skill "{project-root}/.agents/skills/bmad-build"`, đọc workflow snapshot được trả về. Không render mọi skill bằng cùng lệnh: các skill planning ở bảng trên có activation riêng.

Không dùng `bmad-spec` Story Breakdown cho nhánh tự điều phối: phiên bản này chỉ cho phép phần đó ở interactive mode, headless bỏ qua. Dùng `bmad-create-epics-and-stories` để phân rã và sprint planning để theo dõi; không sinh thêm `stories.yaml` làm hàng đợi thứ hai. `bmad-build-auto` là một iteration unattended, bắt buộc subagents; không dùng làm bộ điều phối nhiều story mặc định.

Người dùng đã yêu cầu tự điều phối và chỉ hỏi quyết định quan trọng: chọn chế độ **BMAD planning Fast path** khi skill planning cung cấp, tự tiếp tục các menu `C`/xác nhận cơ học khi nội dung không đổi phạm vi; ghi rõ đây là quyền tiếp tục theo yêu cầu thường trực, không giả mạo câu trả lời của người dùng. Thuật ngữ này không phải luồng `lightweight` của harness. Không tự trả lời câu hỏi về quyền khách vãng lai, thanh toán, dữ liệu cá nhân hoặc mở rộng backend. Permission của môi trường và chỉ thị cấp cao vẫn áp dụng.

## 3. Luồng siêu ngắn, Build ngắn và chẩn đoán

Luồng siêu ngắn chỉ tồn tại để xử lý thay đổi cơ học có rủi ro thấp. Dùng đúng gate trong `AGENTS.md`; không nới gate chỉ vì diff dự kiến ngắn. Thứ tự bắt buộc:

1. Xác nhận file đích và thay đổi sẵn có; nêu `lightweight` bằng một câu.
2. Sửa tối thiểu, không mở rộng sang cleanup lân cận.
3. Chạy check hẹp nhất chứng minh thay đổi: đọc/diff/link check cho tài liệu, formatter/linter đích cho cấu hình, hoặc test đã có nhắm đúng phần bị chạm.
4. Báo phần đã đổi, check và giới hạn trong vài câu.

Luồng này không tạo task/spec BMAD, không render Build, không dùng subagent/review nhiều lớp/retro, và không chạy analyzer toàn repo, full test hoặc APK build nếu người dùng không yêu cầu. Nếu xuất hiện nhánh runtime mới, cần test mới, nguyên nhân lỗi chưa rõ, hợp đồng hoặc dữ liệu dùng chung, file thứ tư, hay quyết định người dùng sẽ nhận thấy, dừng luồng siêu ngắn và định tuyến lại. Không tính phần điều tra ở luồng siêu ngắn là bằng chứng chẩn đoán hoàn chỉnh.

Build ngắn ghi Given/When/Then, ranh giới thay đổi và check cần chạy ngay trong spec của Build; không ép tạo PRD/epic/sprint cho một widget. Với bug chưa rõ nguyên nhân, đọc `diagnosing-bugs` trước sửa: quan sát lỗi → tái hiện → thu hẹp → giả thuyết/bằng chứng. Cập nhật phần kế hoạch của cùng task; chuyển sang Build khi có đủ dữ kiện, không đoán nguyên nhân khi chưa tái hiện.

Dùng `tdd` ở bước triển khai khi có hành vi cần regression coverage; chứng minh red/green khi làm được. Đọc `verification.md` trước lựa chọn test. Chẩn đoán có thể dùng test hoặc instrumentation khi người dùng cho phép triển khai; trong dry-run chỉ lập kế hoạch tái hiện.

## 4. Luồng lớn và hợp đồng giữa các artifact

1. Tái sử dụng yêu cầu đã chốt. Chỉ bổ sung PRD còn thiếu bằng `bmad-prd`; dùng `bmad-spec` để tạo/cập nhật kernel từ cùng nguồn, cùng quyết định đã ghi. Không sao chép rồi cho các tài liệu phát triển độc lập.
2. `bmad-architecture` chốt ranh giới cần thiết giữa các phần triển khai. Với UI, bổ sung UX contract bằng `bmad-ux` nếu thiếu. Giữ các quyết định kiến trúc của repo trừ khi yêu cầu buộc đổi.
3. Truyền đường dẫn thật của PRD, spec, spine và UX cho `bmad-create-epics-and-stories`. Skill cũ tìm theo tên/path trong planning_artifacts trong khi spec/spine mới có thể nằm trong spec folder: chỉ rõ mapping input, kiểm tra nội dung và prerequisite thay vì tạo bản sao giả để thỏa glob.
4. Trong từng story của `epics.md`, ghi ID ổn định, tiêu chí Given/When/Then, `Depends on` bằng story ID, phụ thuộc ngoài repo và bằng chứng mở khóa. Đây là trường mô tả của harness trong Markdown, không phải field YAML BMAD tự hiểu. Story không phụ thuộc story tương lai trong cùng epic; sắp thứ tự topo, phát hiện chu trình trước dispatch.
5. Chạy `bmad-sprint-planning` intent sprint-planning. Chỉ sinh/dispatch theo gate PASS; CONCERNS/FAIL phải có xử lý cụ thể, không coi tài liệu tồn tại là đủ. Nếu toàn feature chưa đủ đầu vào, tiếp tục phần lập kế hoạch độc lập; chỉ tách phạm vi build nhỏ hơn khi nó đã được yêu cầu cho phép và có gate riêng đạt.
6. Dùng keys do sprint planner sinh. Truyền cho `bmad-build` đúng key, mục epic/story và tài liệu đầu vào để tạo spec triển khai. Không tự tạo file story rỗng: sprint generator có thể coi sự hiện diện của file là ready-for-dev, nên dispatcher vẫn phải kiểm tra nội dung và blocker.

## 5. Vòng điều phối story

Thực hiện tuần tự để tránh xung đột trên working tree dùng chung:

1. Đọc lại trạng thái và dependency từ task BMAD. Story sẵn sàng khi phạm vi/AC rõ, không còn quyết định quan trọng, input có thật, dependency đã hoàn tất với bằng chứng, môi trường đủ cho phần việc được phép. Chọn story topo đầu tiên; không chỉ dựa vào nhãn ready-for-dev.
2. Gọi `bmad-build` cho story đó. Giữ một vòng triển khai và review tích hợp; đưa `verification.md` vào context story. Nếu working tree có thay đổi sẵn có, tạo review input chỉ từ file/diff thuộc task và các file untracked do task tạo; không cho reviewer quét toàn working tree. Không tự commit/push dù bước Present của Build mặc định đề nghị commit.
3. Sau mỗi story, ghi lệnh/cwd/kết quả, test red-green nếu có, các bước UI/nghiệp vụ đã thử, diff được review và giới hạn. Đánh giá lỗi với baseline; lỗi cũ không tự động miễn trừ acceptance criteria mới.
4. Build chuẩn 6.12.4 đặt spec `done` nhưng sprint key `review` ở Present. Chỉ đóng sprint key thành `done` khi review tích hợp có bằng chứng và AC cần thiết đã được xác minh; đây là bước đóng task của harness, không thêm lượt review. Nếu còn AC bắt buộc chưa xác minh, giữ trạng thái chưa hoàn tất phù hợp và ghi blocker, không đánh dấu done vì Build trả về.
5. Khi bị chặn, append vào task/story: lý do, bằng chứng, phụ thuộc, điều kiện mở khóa và phần còn làm được. Sprint schema chỉ có backlog/ready-for-dev/in-progress/review/done: không chèn giá trị `blocked` vào `development_status`. Giữ trạng thái hợp lệ, ghi blocker bằng Markdown trong story hoặc epic nếu chưa có spec.
6. Loại story bị chặn và các story phụ thuộc khỏi lượt chọn. Tiếp tục story độc lập đã đủ điều kiện ngay trong yêu cầu hiện tại; không hỏi “có làm tiếp không”. Mỗi lần chỉ thử lại blocker khi có thông tin/môi trường mới, tránh vòng lặp vô hạn.
7. Dừng khi phạm vi hoàn tất, người dùng yêu cầu dừng, hoặc không còn story sẵn sàng. Khi hết context, lưu task path, trạng thái và story tiếp theo vào cùng task BMAD; không tuyên bố tiếp tục chạy nền. Hỏi gộp các quyết định quan trọng còn thiếu, báo rõ blocker môi trường có thể tự xử lý hay cần người dùng.

Sau đợt thử đáng kể, dùng retro để đề xuất cải thiện môi trường/harness, ghi vào cùng task. Không mở tracker khác và không review lại diff.

## 6. Phạm vi kiểm chứng điểm vào

Xem [routing-examples.md](routing-examples.md) cho các dry-run. Chúng kiểm tra quyết định định tuyến và kế hoạch dispatch; không chứng minh skill planning/build đã thực thi toàn trình.
