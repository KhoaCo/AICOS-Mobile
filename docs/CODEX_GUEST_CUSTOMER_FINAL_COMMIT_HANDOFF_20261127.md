# Bàn giao Codex — gói commit cuối cho Guest/Customer + Gate F (27/11/2026)

Claude **không** commit/push. Mọi thứ dưới đây đã chạy và kiểm chứng; chỉ còn việc commit. Gói gồm **4 phần độc lập**, làm theo thứ tự A → B → C → D. Chi tiết từng phần nằm ở các bản bàn giao riêng (liên kết trong mỗi phần).

Tình trạng chung: Backend local `aicos-main` **đang chạy** image Gate F với cờ `QrOrdering__GuestBillLater=true`; người dùng đã thử tay thu ngân, pha chế và khách trên điện thoại OPPO và xác nhận chạy tốt. Việc còn lại là đưa code vào Git.

## A. Backend — nhánh Gate F (repo `D:\ki9\sep490\Sep490\AICOS-BE`)

- Tạo `be/guest-qr-gate-f-20261127` từ **`be/line-cancel-publish-20261124` (`c20a77e`)**. **Không** dùng `origin/main` (thiếu migration `OrderingLineCancellation` đã áp ở DB) và **không** dùng cây WIP `AICOS-BE` hiện tại (nhánh `be/cashier-dashboard-migration-review`, 58 file WIP).
- Cherry-pick `c502939`, `9e11f90` (nhánh `be/guest-qr-gate-c-20261125`) rồi thêm 1 file mới `scripts/Deploy-LocalGuestQr.mjs`.
- Worktree đã dựng sẵn mọi thứ, chưa commit: `C:\Users\ASUS\AppData\Local\Temp\aicos-gatef-check-20261127` (detached tại `c20a77e`, đã áp patch Gate C + script). Có thể tạo nhánh và commit ngay tại đó.
- Kiểm: `dotnet test tests/AICOS.Services.IntegrationTests/AICOS.Services.IntegrationTests.csproj` → **820 PASS / 69 SKIP / 0 FAIL**; `--filter Qr` → 72 PASS; `dotnet ef migrations has-pending-model-changes` → không đổi.
- **Không** chạy `Deploy-LocalGuestQr.mjs` ngoài `--phase plan` (chỉ đọc). Hệ thống local đã được triển khai xong; đừng áp lại migration.
- Chi tiết: `docs/CODEX_GUEST_CUSTOMER_GATE_F_BRANCH_HANDOFF_20261127.md`, kế hoạch/bằng chứng: `docs/GUEST_CUSTOMER_GATE_F_ROLLOUT_PLAN_20261127.md`.

Commit gợi ý: giữ hai commit Gate C, thêm `chore(ordering): local guest-QR rollout script (plan/backup/migrate/deploy/enable/rollback)`.

## B. Mobile — R4 trên nhánh guest (worktree `C:\Users\ASUS\AppData\Local\Temp\aicos-mobile-guest-r2r3-20261125`)

- Nhánh `mobile/guest-r2-r3-20261125`, HEAD `647eec6` (R2/R3 + docs đã commit). **Commit R4 chồng lên đúng nhánh này.**
- 14 file chưa commit (+1126/−7): `lib/services/customer/guest_live_channel.dart` (mới), `lib/models/customer/customer_models.dart`, `lib/repositories/customer/{customer_repository,demo_customer_repository,main_customer_repository}.dart`, `lib/controllers/customer/{customer_context_controller,customer_hub,customer_order_controller}.dart`, `lib/screens/customer/{customer_shell,customer_orders_tab}.dart`, `test/customer/{guest_live_test.dart (mới),table_ordering_fixtures.dart,table_ordering_ui_test.dart}`, `test_live/guest_live_status_test.dart` (mới).
- Cập nhật so với bản bàn giao R4 cũ: chu kỳ đọc an toàn khi kênh sống đã đổi **60 s → 20 s** (kiểm trên hub thật: thu tiền không có tin đẩy, "đã thanh toán" tới sau ~18,8 s); `test_live` có thêm kịch bản polling và vòng đời bàn (thu tiền mặt + đóng phiên).
- Kiểm: `flutter analyze` 0 vấn đề; `flutter test test/customer` → **311 PASS**. 22 test Staff (`login_layout_test` 1, `widget_test` 21) fail **có sẵn từ trước**, cũng fail ở `647eec6` không có R4.
- Chi tiết: `docs/CODEX_GUEST_CUSTOMER_R4_COMMIT_HANDOFF_20261126.md`. Patch dự phòng (áp lên `647eec6`): `mobile-guest-r4-20261126.patch` ở thư mục ghi chú phiên.

Commit gợi ý: `feat(mobile): guest orders update by themselves (SignalR hint + REST resync + polling fallback)`.

## C. Mobile — sửa lỗi Staff (cây chính `D:\ki9\sep490\Sep490\AICOS-Mobile`, nhánh `main`)

Lỗi: bấm back ở màn chi tiết hóa đơn phiên bàn → màn đỏ `MainSessionBillRepository was used after being disposed` (repository bị hủy ngay khi route pop, lúc màn còn dựng lại).

- Sửa **một hunk** trong `lib/repositories/main_session_bill_repository.dart`: ghi đè `addListener` bỏ qua khi `_disposed`. **File này còn nhiều thay đổi chưa commit của luồng thanh toán (chuyển khoản QR, ~112 dòng): dùng `git add -p`, chỉ lấy hunk `addListener`.**
- Test mới (file riêng, untracked): `test/session_bill_disposed_listener_test.dart` (2 test; đã xác nhận fail khi bỏ bản sửa, pass khi có).
- Kiểm: `flutter test test/session_bill_disposed_listener_test.dart test/session_no_charge_close_test.dart test/session_bill_backend_integration_test.dart` → **29 PASS**.
- Ghi ở `docs/IMPLEMENTATION_LOG.md` (mục "2026-11-27 — Staff: sửa màn hình đỏ…").

Commit gợi ý (độc lập với guest): `fix(mobile): ignore listeners on a disposed session bill repository`.

## D. Docs và ảnh của Guest (cây chính, chưa commit)

Chỉ stage các file của Guest. **Tránh xung đột khi hợp nhất nhánh guest vào `main`:** các file `BACKEND_BRIEF_GUEST_QR_ORDERING_GATE_C_20261125.md`, `CODEX_GUEST_CUSTOMER_R1_COMMIT_HANDOFF_20261125.md`, `CODEX_GUEST_CUSTOMER_R2R3_COMMIT_HANDOFF_20261126.md`, `GUEST_CUSTOMER_GATE_B_C_DECISION_PROPOSAL.md` và `screenshots/guest-customer/r1-real/` đang **untracked ở cây chính nhưng đã được commit ở `647eec6` trên nhánh guest** — Git sẽ từ chối hợp nhất ("untracked files would be overwritten"). Cách xử lý đề nghị: commit **bản mới nhất của cây chính** (đã có thêm mục 6b ở brief Backend) lên nhánh guest chồng lên `647eec6`, rồi xóa bản untracked ở cây chính trước khi hợp nhất.

| File | Việc |
| --- | --- |
| `docs/BACKEND_BRIEF_GUEST_QR_ORDERING_GATE_C_20261125.md` | bản cây chính hơn nhánh: thêm **mục 6b** (Backend nên phát `OrderChanged` khi thanh toán đổi) |
| `docs/CODEX_GUEST_CUSTOMER_R4_COMMIT_HANDOFF_20261126.md` | mới |
| `docs/CODEX_GUEST_CUSTOMER_GATE_F_BRANCH_HANDOFF_20261127.md` | mới |
| `docs/GUEST_CUSTOMER_GATE_F_ROLLOUT_PLAN_20261127.md` | mới (kế hoạch + kết quả từng Phase + vòng đời đơn khách) |
| `docs/CODEX_GUEST_CUSTOMER_FINAL_COMMIT_HANDOFF_20261127.md` | mới (file này) |
| `docs/screenshots/guest-customer/r4-real/` | 5 ảnh PNG |
| `docs/GUEST_CUSTOMER_PROGRESS.md` | các dòng R4 và Gate F trong bảng mục 6 |
| `docs/IMPLEMENTATION_LOG.md` | **`git add -p`**: chỉ các mục Guest/Staff-fix ở đầu file ("Staff: sửa màn hình đỏ", "R4 theo dõi đơn thời gian thực"); phần còn lại là WIP của luồng payOS/T5 |
| `docs/screenshots/guest-customer/README.md` | dòng ảnh R4 nếu có (kiểm bằng `git diff`) |

**Không** stage: `docs/README.md`, `docs/CODEX_COMMIT_PUSH_HANDOFF_20261124.md`, `docs/PAYOS_STAFF_INTEGRATION.md`, `docs/REAL_PAYOS_*`, `docs/CLAUDE_REAL_PAYOS_PAYMENT_PLAN.md`, `docs/CLAUDE_T5_*`, và mọi thay đổi `lib/` khác trong cây chính (WIP của luồng khác).

## Khi hợp nhất R2–R4 vào cây chính

- `pubspec.yaml` sẽ xung đột đúng một chỗ (cây chính có `qr: ^3.0.2` do payOS, nhánh guest thêm `mobile_scanner: ^7.5.0`): **giữ cả hai**, chạy `flutter pub get`, để `pubspec.lock` tự cập nhật (đừng sửa tay).
- Đã dựng thử bản tích hợp (cây chính + R2–R4) ở `C:\Users\ASUS\AppData\Local\Temp\aicos-mobile-integration-20261127`: patch áp sạch trừ `pubspec.yaml`; `flutter analyze` 0 vấn đề; 321 test PASS; cài và chạy trên điện thoại. Patch gộp: `mobile-integration-r2-r4-onto-main-wip-20261127.patch` ở thư mục ghi chú phiên. `display_formatters.dart` đã loại khỏi patch (hotfix `hourMinute` có sẵn trong `main`).

## Chưa kiểm chứng / việc còn mở

- Phiên bàn **S04 chưa đóng** trên `aicos-main` (bill `PAID`); người dùng cần bấm Đóng phiên trong app thu ngân.
- Chưa thu **PayOS thật**, ca thu ngân, hoàn tiền, chuyển bàn/tách bill với đơn khách, đổi mạng trên điện thoại, nhiều khách cùng bàn, iOS.
- Backend nên phát `OrderChanged` khi thanh toán đổi (brief mục 6b); hiện Mobile bù bằng đọc bill mỗi 20 s.
- Container Backend giữ làm đường lùi (đã dừng): `aicos-main-order-before-guestqr-cbbcfc77`; không xóa khi chưa có đồng ý.
- Một lệnh kiểm tra đã in nhầm các `MachineKey` (bị cắt ngắn, khóa dev cục bộ) của container Ordering vào log phiên; nếu log có thể chia sẻ thì nên xoay các khóa.

## Trạng thái môi trường khi bàn giao

Docker Desktop đang chạy; `aicos-main` (cổng 8081) chạy ổn; stack cô lập `aicos-ge-*` (Postgres 15434, Redis 16381, dịch vụ .NET 151xx, Gateway 18090, trang QR 18123) cũng đang chạy và có thể tắt bất kỳ lúc nào (`docker stop aicos-ge-postgres aicos-ge-redis` và dừng các tiến trình trong `scratchpad\ge\pids.txt`). Điện thoại OPPO cài bản tích hợp nối `aicos-main`. Các worktree tạm trong `%TEMP%` (`aicos-mobile-guest-r2r3-20261125`, `aicos-mobile-integration-20261127`, `aicos-gatef-check-20261127`) có thể bị dọn; sau khi commit xong thì `git worktree remove`.


## Codex local commit validation (2026-11-27)

This document records the earlier handoff. The current commit pass ran no deployment or migration and did not push or merge. Backend: 820 PASS / 69 SKIP, offline EF model check and plan PASS. Mobile R4: analyzer 0; full Demo 1121 PASS / 10 SKIP (311 customer tests included), commit `94e09a83c7a7e80c712c984cce8ec6107e016f31`. Staff fix: clean-prefix analyzer 0 and 29 PASS, commit `0254c2bd5b4fc7b9edd2f8e278b550a81ed31060` on main. See IMPLEMENTATION_LOG.md for local Backend SHAs and limitations.
