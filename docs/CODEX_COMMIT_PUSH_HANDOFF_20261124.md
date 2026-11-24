# Bàn giao cho Codex: commit và push phần còn lại (cập nhật 24/11/2026, sau T10)

Người dùng muốn **Codex** commit và push; Claude không commit/push. File này liệt kê chính xác phần còn lại, đọc từ `git status` lúc 24/11 sau khi T10 đã triển khai và chạy thật.

Quy tắc chung: chỉ stage đúng file trong danh sách; không `git add -A`; không `reset --hard`/`clean`/stash; không merge PR #50; không đưa `.env`, APK, log, dump, khóa, file DPAPI vào Git; không sửa checksum/migration. Cảnh báo `LF will be replaced by CRLF` là bình thường, đừng format lại cả file.

## Đã xong (không làm lại)

- Mobile: `main` = `origin/main` = `d4a5508` (3 commit: sửa `Duplicate keys` đăng nhập, CRUD hủy/giảm giá + chọn nhanh + gỡ giảm giá, tài liệu). Đã push.
- Backend: nhánh `be/e2e-device-hold-20261124` (từ `ba68a28`) có 2 commit local: `c4b7b37` (runner E2E preflight + `--device-hold`) và `a378d19` (sửa `scripts/smoke-docker.sh`). **Chưa thấy trên remote** (`git branch -r --contains HEAD` rỗng lúc kiểm tra) nên cần push nhánh này. PR #50 giữ mở, không merge.

## Còn lại: Mobile — `D:\ki9\sep490\Sep490\AICOS-Mobile`, nhánh `main`

Kiểm tra trước khi commit:

```powershell
git fetch origin
git rev-parse --short HEAD origin/main   # phải là d4a5508; khác thì dừng và hỏi người dùng
flutter analyze                           # kỳ vọng 0 issues
flutter test --dart-define=AICOS_MAIN_API=false   # chạy đầy đủ một lần
```

Đã biết: analyzer 0 issues; **full suite 779 PASS / 10 SKIP / 0 FAIL** (chạy sau T10, xem `CLAUDE_T12_CLOSEOUT_20261124.md`). Chạy lại một lần nếu cây làm việc đã đổi.

### Commit D — T10 "Đóng phiên không thu tiền" (Mobile)

- Mới: `lib/models/session_no_charge_close.dart`, `lib/widgets/billing/no_charge_close_card.dart`, `test/session_no_charge_close_test.dart`
- Sửa: `lib/repositories/main_operations_repository.dart`, `lib/screens/session_bill_detail_screen.dart`

Gợi ý: `feat(mobile): add a no-charge close card for fully cancelled sessions`

### Commit D2 — T8 phương án A, "liên kết chỗ ngồi" (Mobile)

- Mới: `lib/models/seating_link.dart`, `lib/widgets/table_detail/seating_link_sheet.dart`, `test/seating_link_test.dart`
- Sửa: `lib/widgets/table_detail/main_table_action_handler.dart`, `lib/widgets/table_detail/main_table_action_notice.dart`, `lib/screens/main_table_detail_screen.dart`, `test/main_table_menu_test.dart`
- **`lib/repositories/main_operations_repository.dart` có cả hunk của T10 (Commit D) lẫn T8-A.** Cách đơn giản: gộp D và D2 thành một commit (`feat(mobile): add no-charge close and table seating link`), hoặc dùng `git add -p` để tách hunk.

Gợi ý nếu tách: `feat(mobile): link tables seated together while keeping separate bills`. Kết quả đã biết: analyzer 0 issues, toàn bộ test **788 PASS / 10 SKIP / 0 FAIL**.

### Commit E — tài liệu

- Mới: `docs/CLAUDE_T10_NO_CHARGE_CLOSE_20261124.md`, `docs/CLAUDE_T12_CLOSEOUT_20261124.md`, `docs/CLAUDE_T8_TABLE_MERGE_OPTIONS_20261124.md`, và `docs/CLAUDE_T4_RUNTIME_PARITY_20261124.md` nếu `git status` vẫn báo chưa theo dõi
- Sửa: `docs/CLAUDE_T2_DEVICE_ACCEPTANCE_20261124.md`, `docs/CODEX_COMMIT_PUSH_HANDOFF_20261124.md` (file này), `docs/IMPLEMENTATION_LOG.md`, `docs/README.md`

Gợi ý: `docs: record T4 runtime parity and T10 no-charge close rollout`

Trước khi stage, quét nội dung staged tìm bí mật cố định:

```powershell
git diff --cached | Select-String -Pattern 'password\s*[:=]\s*["''][^"'']{6,}|apikey|api_key|secret\s*[:=]|BEGIN (RSA|PRIVATE)'
```

## Còn lại: Backend — worktree `C:\Users\ASUS\AppData\Local\Temp\aicos-payment-main-integration-20261119`

Đang ở nhánh `be/e2e-device-hold-20261124`. Giữ nhánh này, **không** đẩy vào nhánh PR #50 trừ khi người dùng nói rõ.

### Commit F — T10 (source + test, cờ `SessionNoChargeClose:Enabled` mặc định `false`)

- Mới: `src/BuildingBlocks/AICOS.Contracts/Billing/SessionNoCharge.cs`, `src/Services/Ordering/AICOS.Ordering.Api/Features/SessionBilling/SessionNoChargeEndpoints.cs`, `tests/AICOS.Services.IntegrationTests/SessionNoChargeCloseTests.cs`
- Sửa: `src/Services/Ordering/AICOS.Ordering.Api/Features/SessionBilling/BillSettlementClient.cs`, `src/Services/Ordering/AICOS.Ordering.Api/Program.cs`, `src/Services/Ordering/AICOS.Ordering.Api/appsettings.json`, `src/Services/Payments/AICOS.Payments.Api/Features/SessionBilling/SessionBillEndpoints.cs`, `tests/AICOS.Services.IntegrationTests/SessionBillHarness.cs`

Trước khi commit: `dotnet test tests/AICOS.Services.IntegrationTests` (đã biết 764 PASS / 69 SKIP / 0 FAIL). Gợi ý: `feat(billing): close a fully cancelled session without charge behind a default-off flag`.

Sau đó push nhánh `be/e2e-device-hold-20261124` (gồm 3 commit: runner, smoke, T10). Sau push xem check "Compose stack smoke test" của nhánh/PR; script smoke chưa chạy được ở local nên chưa biết kết quả.

### Commit G — T8 phương án A, liên kết chỗ ngồi (cờ `TableSeatingLink:Enabled` mặc định `false`, migration chưa áp)

- Mới: `src/Services/Ordering/AICOS.Ordering.Api/Features/Qr/SeatingLinkEndpoints.cs`, `src/Services/Ordering/AICOS.Ordering.Api/Persistence/Migrations/20261124114509_OrderingSeatingLink.cs`, `20261124114509_OrderingSeatingLink.Designer.cs`, `tests/AICOS.Services.IntegrationTests/SeatingLinkTests.cs`
- Sửa: `src/Services/Ordering/AICOS.Ordering.Api/Domain/TableSession.cs`, `Persistence/OrderingDbContext.cs`, `Persistence/Migrations/OrderingDbContextModelSnapshot.cs`
- **Dùng chung với Commit F (T10), có hunk của cả hai**: `Program.cs`, `appsettings.json`, `tests/AICOS.Services.IntegrationTests/SessionBillHarness.cs`. Cách đơn giản: gộp F và G thành một commit (`feat(ordering): no-charge session close and table seating link, both behind default-off flags`), hoặc dùng `git add -p`.
- Snapshot EF có thể kèm thay đổi thứ tự khối `OrderBasketItem` và dấu BOM đầu file do công cụ sinh; không sửa tay. Không áp migration vào database nào (xem mục 6 của `CLAUDE_T8_TABLE_MERGE_OPTIONS_20261124.md`).
- Trước khi commit: `dotnet test tests/AICOS.Services.IntegrationTests` (đã biết **774 PASS / 69 SKIP / 0 FAIL**, gồm 10 test `SeatingLinkTests` và 8 test T10).

### Phải LOẠI RA (WIP payOS có từ trước, người dùng muốn giữ riêng)

`docs/PAYOS_STAFF_PAYMENTS.md`, `scripts/Save-PayOsLocalCredentials.ps1`, `docs/PAYOS_LIVE_SETUP_PROGRESS.md`, `scripts/Start-PayOsLocalTunnel.ps1`. Không stage, không commit, không stash.

## Trạng thái chạy thật (ngoài Git, chỉ để biết)

Docker local đang chạy ảnh T10 (`aicos-main/order:nocharge-20261124-2401be4d`, `aicos-main/payment:nocharge-20261124-2401be4d`) với `SessionNoChargeClose__Enabled=true` trên Ordering; S01 đã đóng bằng tính năng này (xem T10 mục 5c). Ảnh này build từ cây làm việc chưa commit; sau khi commit F, nếu muốn ảnh khớp commit thì build lại từ commit đó.

## Không đụng

- `D:\ki9\sep490\Sep490\AICOS-BE` (nhánh `be/cashier-dashboard-migration-review`, WIP Item Transfer V2/Barista) và `AICOS-BE-local`: không commit, không copy đè.
- Mọi thao tác Docker/DB/flag đã làm hôm nay nằm ngoài Git; bản backup ở `D:\ki9\sep490\backups\` không được thêm vào repo.

## Sau khi push

Ghi SHA từng commit và URL nhánh vào `docs/IMPLEMENTATION_LOG.md` (một dòng), commit riêng nếu cần. Báo lại kết quả `git ls-remote` đối chiếu SHA remote. Không tự tạo hay merge PR nếu người dùng chưa yêu cầu.
