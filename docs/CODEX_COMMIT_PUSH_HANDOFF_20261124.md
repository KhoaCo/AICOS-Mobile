# Bàn giao cho Codex: commit và push (24/11/2026)

Người dùng muốn **Codex** commit và push. Claude chưa commit/push gì; file này liệt kê chính xác phần cần đưa vào Git và phần phải loại ra. Trạng thái đọc lúc 24/11 sau T0–T3.

Quy tắc chung: chỉ stage đúng file trong danh sách; không `git add -A`; không `reset --hard`/`clean`/stash; không merge PR #50; không đưa `.env`, APK, log, dump, khóa, file DPAPI vào Git; không sửa checksum/migration. Cảnh báo `LF will be replaced by CRLF` là bình thường, đừng format lại cả file.

## 1. Mobile — `D:\ki9\sep490\Sep490\AICOS-Mobile`

Remote `https://github.com/KhoaCo/AICOS-Mobile.git`, nhánh `main`, HEAD `bbf5596` (= `origin/main` lúc kiểm tra). Mobile trước đây được push thẳng `main` (fast-forward); giữ cách này trừ khi người dùng bảo khác.

### Kiểm tra trước khi commit

```powershell
git fetch origin
git rev-parse --short HEAD origin/main   # phải vẫn là bbf5596, nếu khác thì dừng và rebase/hỏi người dùng
flutter analyze                           # kỳ vọng 0 issues
flutter test --dart-define=AICOS_MAIN_API=false   # chạy ĐẦY ĐỦ một lần: các thay đổi hôm nay chưa chạy full suite
```

Kết quả đã biết (không phải full suite sau các thay đổi hôm nay): analyzer 0 issues; 48 test liên quan PASS (`session_discount_test`, `table_crud_command_recovery_test` 14, `table_crud_ui_safety_test`, `main_table_menu_test`, `session_estimate_document_test`, `login_error_toggle_test`). Mốc lịch sử trước hôm nay: 762 PASS / 10 SKIP.

### Commit A — sửa lỗi đăng nhập (`Duplicate keys`)

- `lib/widgets/login/login_form_card.dart`
- `test/login_error_toggle_test.dart` (mới)

Gợi ý: `fix(mobile): avoid duplicate error keys when the login error toggles quickly`

### Commit B — CRUD hủy/giảm giá, phục hồi, chọn nhanh, gỡ giảm giá

- `lib/repositories/main_operations_repository.dart`, `main_order_cancellation_repository.dart`, `main_session_discount_repository.dart`
- `lib/screens/main_order_cancellation_screen.dart`, `main_session_discount_screen.dart`, `main_table_detail_screen.dart`, `session_bill_detail_screen.dart`
- `lib/widgets/billing/session_discount_form.dart`, `lib/widgets/table_detail/main_table_action_handler.dart`
- `lib/widgets/common/` (thư mục mới, `crud_operation_pop_scope.dart`)
- `test/session_discount_test.dart`, `test/session_estimate_document_test.dart`
- `test/table_crud_command_recovery_test.dart`, `test/table_crud_ui_safety_test.dart`, `test/table_crud_live_stack_test.dart` (mới)

Gợi ý: `feat(mobile): harden cancellation and discount recovery, add quick picks and remove-discount action`

Lưu ý: `test/table_crud_live_stack_test.dart` là fixture mà runner Backend `--crud` gọi qua `AICOS_MOBILE_WORKSPACE`; sau khi push, clone sạch của Mobile mới chạy được E2E đó.

### Commit C — tài liệu

- Sửa: `docs/IMPLEMENTATION_LOG.md`, `docs/README.md`, `docs/SAFE_ORDER_CANCELLATION.md`, `docs/SESSION_MANUAL_DISCOUNT.md`, `docs/TABLE_CRUD_RECOVERY.md`, `docs/TABLE_DETAIL_OPERATIONS_STATUS.md`
- Mới: `docs/CLAUDE_COMPLETION_HANDOFF_PLAN.md`, `CLAUDE_T0_BASELINE_20261124.md`, `CLAUDE_T1_SOURCE_SYNC_20261124.md`, `CLAUDE_T2_DEVICE_ACCEPTANCE_20261124.md`, `CLAUDE_T3_APP_KILL_RECOVERY_20261124.md`, `CLAUDE_MANUAL_DISCOUNT_AUDIT_20261124.md`, `CODEX_COMMIT_PUSH_HANDOFF_20261124.md`, `TABLE_CRUD_COMPLETION.md`, `TABLE_CRUD_LOCAL_RUNTIME.md`, `TABLE_CRUD_LOCAL_SQL_GATE.md`, `TABLE_CRUD_MOBILE_UX_VALIDATION.md`

Gợi ý: `docs: record CRUD recovery, device acceptance, discount audit and handoff plans`

Trước khi stage, quét nhanh nội dung staged tìm mật khẩu/khóa/token cố định:

```powershell
git diff --cached | Select-String -Pattern 'password\s*[:=]\s*["''][^"'']{6,}|apikey|api_key|secret\s*[:=]|BEGIN (RSA|PRIVATE)'
```

(Các tài liệu có nhắc tên biến môi trường và đường dẫn backup, nhưng không chứa giá trị bí mật; mật khẩu TEST không còn tồn tại.)

## 2. Backend — worktree `C:\Users\ASUS\AppData\Local\Temp\aicos-payment-main-integration-20261119`

Remote `https://github.com/KushinoAkira/AICOS-BE.git`, nhánh `be/payment-main-integration-20261119`, HEAD `ba68a28` (= remote và `refs/pull/50/head`). **PR #50 giữ mở, không merge, không push `main`.**

### Commit duy nhất (harness test E2E)

- `scripts/tests/session-billing-stack.mjs`, `scripts/tests/session-billing-stack-flow.mjs`, `scripts/tests/table-crud-flow.mjs`

Thay đổi: preflight báo thiếu workspace/fixture Mobile hoặc Flutter SDK trước khi tạo Docker (exit 2); chế độ `--crud --device-hold` dựng stack TEST disposable, tạo 5 bàn TEST, giữ tối đa 90 phút cho máy thật (dừng bằng file `STOP`); không ghi đè file bằng chứng E2E trong chế độ này.

Gợi ý: `test(e2e): preflight the Mobile workspace and add a device-hold mode to the CRUD stack runner`

Kiểm tra trước khi commit:

```powershell
node --check scripts/tests/session-billing-stack.mjs
node --check scripts/tests/session-billing-stack-flow.mjs
node --check scripts/tests/table-crud-flow.mjs
$env:AICOS_MOBILE_WORKSPACE = 'D:\does\not\exist'; node scripts/tests/session-billing-stack.mjs --crud   # kỳ vọng exit 2 (PREFLIGHT FAIL), không tạo container
```

### Commit thứ hai (sửa smoke test CI) — thêm sau khi chẩn đoán PR #50

- `scripts/smoke-docker.sh`

Lý do: check "Compose stack smoke test" của PR #50 fail ở bước "paying the wrong amount is refused" (mong `422`, nhận `403`). PR thêm `CashActorFilter` (commit `694aca0`, chưa có trên `main`): trước khi thu tiền mặt, Backend đọc lại `/auth/me` và từ chối (`403 cashier.actor_changed`) thu ngân còn phải đổi mật khẩu lần đầu. Script smoke tạo thu ngân và đăng nhập thẳng, không đổi mật khẩu (0 lần gọi `change-password`), nên 6 lần thu tiền mặt trong script đều bị chặn trước khi kiểm số tiền. Script không được cập nhật theo luật mới (lần sửa cuối `e10c499` có trước `694aca0`). Sửa: sau khi đăng nhập thu ngân, gọi `change-password` (kỳ vọng 204) rồi đăng nhập lại để lấy token mới. Mật khẩu mới = mật khẩu cũ + `-Changed1!` (đạt chính sách).

Đã kiểm: `bash -n` OK. **Chưa chạy được** script (cần cả stack compose của CI). Có thể các bước phía sau còn lệch luật khác mà log chưa lộ ra vì script dừng ở lỗi đầu tiên. Gợi ý: `test(ci): make the compose smoke test follow the cashier precheck`. Sau khi push, xem kết quả check "Compose stack smoke test" trên GitHub; không merge PR #50 khi check này chưa xanh.

### Phải LOẠI RA (WIP payOS có từ trước, người dùng muốn giữ riêng)

`docs/PAYOS_STAFF_PAYMENTS.md`, `scripts/Save-PayOsLocalCredentials.ps1`, `docs/PAYOS_LIVE_SETUP_PROGRESS.md`, `scripts/Start-PayOsLocalTunnel.ps1`. Không stage, không commit, không stash.

### Chọn nhánh đích — cần người dùng quyết

Push thẳng nhánh `be/payment-main-integration-20261119` sẽ **thêm commit vào PR #50** (PR đang mở, từng FAIL check Dependency Review do cấu hình repo, không liên quan thay đổi này). Mặc định an toàn: tạo nhánh mới từ HEAD (ví dụ `be/e2e-device-hold-20261124`) và push nhánh đó, để PR #50 giữ nguyên. Chỉ push vào nhánh PR nếu người dùng nói rõ.

## 3. Không đụng

- `D:\ki9\sep490\Sep490\AICOS-BE` (nhánh `be/cashier-dashboard-migration-review`, 58 mục WIP Item Transfer V2/Barista) và `AICOS-BE-local`: không commit, không copy đè.
- Mọi thao tác Docker/DB/flag đã làm hôm nay (S01, Reporting, dispatcher) nằm ngoài Git; bản backup ở `D:\ki9\sep490\backups\` không được thêm vào repo.

## 4. Sau khi push

Ghi lại SHA từng commit và URL nhánh vào `docs/IMPLEMENTATION_LOG.md` (một dòng), rồi commit riêng nếu cần. Báo lại kết quả `git ls-remote` đối chiếu SHA remote. Không tự tạo hay merge PR nếu người dùng chưa yêu cầu.
