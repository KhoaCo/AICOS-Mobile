# Bàn giao cho Codex: commit và push phần còn lại (cập nhật 24/11/2026, sau T10)

> **HOÀN TẤT (24/11/2026, Claude đối chiếu bằng `git`/GitHub API chỉ đọc).** Mobile `main` = `caa42bd` (`7452427` no-charge close + seating link, `caa42bd` docs), đã push. Backend: nhánh `be/e2e-device-hold-20261124` `0f52ff8` (gồm `c4b7b37`, `a378d19`, và commit T10 + seating link) → PR #51 và PR #50 đều **đã merge vào `main`** lúc 13:47 UTC (`514ef53`), theo yêu cầu của người dùng. Nội dung bên dưới là bản bàn giao gốc, giữ để tra cứu.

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

## Codex — kết quả kiểm tra trước khi push T7 (24/11)

- Mobile: formatter 0 thay đổi, analyzer 0 issues; full suite **810 PASS / 10 SKIP / 0 FAIL**. Source đã tách thành `fe5de46` (H), `d45f44a` (menu/số khách), `e2d8993` (refresh scope); tài liệu là commit riêng cuối đợt, push fast-forward lên `main`.
- Backend: I = `c20a77e34665a5cd451c92f7abe0a64e98655422`, nhánh mới **`be/line-cancel-publish-20261124`** từ `origin/main` `514ef53`. Regression build/test trên worktree riêng: **796 PASS / 69 SKIP / 0 FAIL**. Worktree riêng tránh trộn T5 đang sửa đồng thời, chỉ chứa 22 file T7; không sửa tay snapshot hoặc apply migration.
- Không đưa payOS/T5 vào đợt T7; các file và hunk ngoài phạm vi được giữ nguyên local. Không push nhánh đã merge, không push Backend main, không tạo PR. Kết quả push và SHA remote được đối chiếu bằng `git ls-remote` sau commit tài liệu.

## Đợt bổ sung 24/11: T7 hủy bớt món (bàn giao gốc)

Mobile (`main`, sau `caa42bd`) — Commit H:
- Mới: `lib/models/order_line_cancellation.dart`, `lib/repositories/main_order_line_cancellation_repository.dart`, `lib/screens/main_order_line_cancellation_screen.dart`, `test/order_line_cancellation_test.dart`, `docs/CLAUDE_T7_ITEM_CANCEL_OPTIONS_20261124.md`
- Sửa: `lib/models/order_cancellation.dart`, `lib/repositories/main_operations_repository.dart`, `lib/screens/main_order_cancellation_screen.dart`, và docs `README.md`, `IMPLEMENTATION_LOG.md`, `CODEX_COMMIT_PUSH_HANDOFF_20261124.md`
- Bổ sung sau khi thử máy thật (nối menu "Hủy bớt món" + sửa "Gọi thêm món" báo 0 khách): sửa `lib/models/main_operations.dart`, `lib/screens/create_order_screen.dart`, `lib/screens/main_table_detail_screen.dart`, `lib/screens/table_detail_screen.dart`, `lib/widgets/table_detail/order_round_card.dart`, `lib/widgets/table_detail/table_orders_section.dart`; mới `test/order_menu_wiring_test.dart`. Toàn bộ test Mobile đã biết: **809 PASS / 10 SKIP / 0 FAIL**. Có thể tách thành commit riêng: `fix(mobile): reuse the open session's guest count when adding a round`.
- Sửa màn đỏ `_dependents.isEmpty` khi cài đè app: sửa `lib/widgets/serving/operational_refresh_scope.dart`, mới `test/operational_refresh_scope_deactivated_test.dart` (file test cũ `operational_refresh_scope_test.dart` không đổi). Toàn bộ test Mobile đã biết: **810 PASS / 10 SKIP / 0 FAIL**. Có thể tách commit: `fix(mobile): ignore operational refresh requests while the scope is deactivated`.
- **KHÔNG thuộc T7, không stage cùng:** `docs/CLAUDE_REAL_PAYOS_PAYMENT_PLAN.md` (có sẵn từ lượt khác).
- Kiểm tra: `flutter analyze` (0 issue), `flutter test --dart-define=AICOS_MAIN_API=false` (đã biết 806 PASS / 10 SKIP / 0 FAIL). Gợi ý: `feat(mobile): cancel part of an order before the Bar accepts it`.

Backend — Commit I. Nhánh `be/e2e-device-hold-20261124` **đã merge vào `main`** (PR #51/#50) nên hãy tạo nhánh mới từ `origin/main` (ví dụ `be/line-cancel-20261124`) và mang các thay đổi chưa commit sang; không push thêm vào nhánh đã merge; không tạo/merge PR nếu người dùng chưa bảo.
- Mới: `src/Services/Ordering/AICOS.Ordering.Api/Features/OrderCancellation/LineCancellationEndpoints.cs`, `src/Services/Ordering/AICOS.Ordering.Api/Persistence/Migrations/20261124140123_OrderingLineCancellation.cs` + `.Designer.cs`, `src/Services/KitchenOperations/AICOS.KitchenOperations.Api/Persistence/Migrations/20261124140131_KitchenLineCancellation.cs` + `.Designer.cs`, `tests/AICOS.Services.IntegrationTests/LineCancellationTests.cs`
- Sửa: `src/BuildingBlocks/AICOS.Contracts/Orders/OrderCancellation.cs`, Kitchen `Domain/Entities/KitchenTicket.cs`, `Features/OrderCancellation/KitchenCancellationEndpoints.cs`, `KitchenCancellationReceipt.cs`, `Persistence/Migrations/KitchenOperationsDbContextModelSnapshot.cs`; Ordering `Domain/Entities/Order.cs`, `OrderItem.cs`, `Features/OrderCancellation/OrderCancellationDispatcher.cs`, `OrderCancellationEndpoints.cs`, `OrderCancellationOperation.cs`, `OrderCancellationRules.cs`, `Features/Orders/OrderSupport.cs`, `Persistence/Migrations/OrderingDbContextModelSnapshot.cs`, `Program.cs`, `appsettings.json`; `tests/AICOS.Services.IntegrationTests/SessionBillHarness.cs`
- Vẫn loại ra 4 file payOS. Không sửa snapshot EF bằng tay, không áp migration vào DB nào.
- Hai bản sửa sau khi thử máy thật cũng nằm trong các file trên: `KitchenTicket.cs` (`NoteKey`, so khớp ghi chú không phụ thuộc thứ tự), `OrderCancellationRules.cs` + hai file endpoint (`RejectionBlocks`), và test trong `LineCancellationTests.cs`.
- Trước khi commit: `dotnet test tests/AICOS.Services.IntegrationTests` (đã biết **796 PASS / 69 SKIP / 0 FAIL**). Gợi ý: `feat(ordering): cancel lines of an unaccepted order through the durable cancellation protocol, behind a default-off flag`.

## Trạng thái chạy thật (ngoài Git, chỉ để biết)

Docker local đang chạy ảnh T10 (`aicos-main/order:nocharge-20261124-2401be4d`, `aicos-main/payment:nocharge-20261124-2401be4d`) với `SessionNoChargeClose__Enabled=true` trên Ordering; S01 đã đóng bằng tính năng này (xem T10 mục 5c). Ảnh này build từ cây làm việc chưa commit; sau khi commit F, nếu muốn ảnh khớp commit thì build lại từ commit đó.

## Không đụng

- `D:\ki9\sep490\Sep490\AICOS-BE` (nhánh `be/cashier-dashboard-migration-review`, WIP Item Transfer V2/Barista) và `AICOS-BE-local`: không commit, không copy đè.
- Mọi thao tác Docker/DB/flag đã làm hôm nay nằm ngoài Git; bản backup ở `D:\ki9\sep490\backups\` không được thêm vào repo.

## Sau khi push

Ghi SHA từng commit và URL nhánh vào `docs/IMPLEMENTATION_LOG.md` (một dòng), commit riêng nếu cần. Báo lại kết quả `git ls-remote` đối chiếu SHA remote. Không tự tạo hay merge PR nếu người dùng chưa yêu cầu.
