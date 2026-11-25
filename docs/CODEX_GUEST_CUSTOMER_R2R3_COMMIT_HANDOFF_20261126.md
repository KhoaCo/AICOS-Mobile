# Bàn giao Codex — Guest/Customer Gate C/D/E + R2/R3 (26/11/2026)

Claude **không** commit/push. Công việc nằm ở **hai worktree riêng** (không lẫn WIP payOS/K80/T5/unit-billing trong hai cây chính) và một số file docs ở repo Mobile chính. Nếu worktree tạm bị dọn, dùng các patch dự phòng (mục 6).

Tóm tắt: khách quét QR bàn bằng camera, dùng **giỏ chung theo bàn** trên server, đặt món **idempotent** (không đặt trùng, không mất giỏ khi mất phản hồi), đơn **vào Bar ngay** (khách không thanh toán, thu ngân thu theo Bill phiên). Đã chạy thật trên điện thoại OPPO + Backend cô lập (PostgreSQL/Redis thật). **Backend thật chưa được triển khai gì cả** (công tắc mặc định tắt, migration chưa áp ở đâu).

## 1. Backend — worktree `C:\Users\ASUS\AppData\Local\Temp\aicos-guest-qr-gate-c-20261125`

Nhánh `be/guest-qr-gate-c-20261125`, tách từ `origin/main` (514ef53). Chỉ 10 file, **không** đụng 58 file WIP trong cây `AICOS-BE` chính (nhánh `be/cashier-dashboard-migration-review`).

| File | Ý nghĩa |
| --- | --- |
| `Features/Qr/QrCart.cs` | `UpsertAsync` (đặt số lượng tuyệt đối), bản ghi "đang checkout" (`SavePendingAsync/GetPendingAsync/ClearPendingAsync`, TTL 30 phút, bỏ qua bản ghi hỏng), `QrCartPricing.VersionOf` + trường `version` của giỏ, `RestoreAsync` an toàn với null |
| `Features/Qr/QrCheckoutIdempotency.cs` (mới) | khóa `Idempotency-Key` 8–80 ký tự, lưu băm có kèm phiên vào `Order.IdempotencyKey` (`qr:` + 32 hex), tra theo khóa, `QrOperationNotFoundException` |
| `Features/Qr/QrOrderEndpoints.cs` | `GET /qr/capabilities`, `PUT /qr/cart/items` (upsert), `GET /qr/orders/by-key/{key}`, checkout nhận `Idempotency-Key` + `cartVersion` (409 `qr.cart_changed`, 409 `qr.request_key_conflict`, replay 200 + `Idempotent-Replay`), công tắc `QrOrdering:GuestBillLater` |
| `Domain/Entities/Order.cs`, `Persistence/OrderingDbContext.cs` | cột `GuestBillLater`; `PayFirst = có phiên && không CashierId && !GuestBillLater`; `MarkGuestBillLater()` |
| `Persistence/Migrations/20261125135904_OrderingGuestBillLater*.cs` + `OrderingDbContextModelSnapshot.cs` | **một cột** `ordering.orders.guest_bill_later boolean NOT NULL DEFAULT false` (additive, snapshot +6 dòng) |
| `tests/.../QrIdempotentCheckoutTests.cs` (16+4), `QrGuestBillLaterTests.cs` (4) | test HTTP EF InMemory |

Hành vi **không đổi** khi client không gửi key/version và khi `QrOrdering:GuestBillLater` tắt (mặc định tắt): đơn QR của khách vẫn là `PayFirst`, 29 test `QrOrderTests` cũ vẫn xanh.

Gợi ý commit (Backend):
1. `feat(ordering): replay-safe table QR checkout, cart version, order lookup by key` — `QrCart.cs`, `QrCheckoutIdempotency.cs`, `QrOrderEndpoints.cs` (trừ công tắc nếu muốn tách), `QrIdempotentCheckoutTests.cs`.
2. `feat(ordering): guest orders can be paid with the session bill (feature switch, off by default)` — `Order.cs`, `OrderingDbContext.cs`, migration + snapshot, `QrGuestBillLaterTests.cs`, phần công tắc/`capabilities.guestBillLater` trong `QrOrderEndpoints.cs`.

Kiểm tra: `dotnet test tests/AICOS.Services.IntegrationTests/AICOS.Services.IntegrationTests.csproj` → **794 PASS / 69 SKIP / 0 FAIL** (cả bộ). Riêng QR: `--filter "FullyQualifiedName~Qr"` → 53 PASS.

## 2. Mobile — worktree `C:\Users\ASUS\AppData\Local\Temp\aicos-mobile-guest-r2r3-20261125`

Nhánh `mobile/guest-r2-r3-20261125`, tách từ `origin/main` (a020f4e = R1). 31 file thay đổi.

| Nhóm | File |
| --- | --- |
| Gate D (native + thư viện) | `pubspec.yaml` (+`mobile_scanner: ^7.5.0`), `pubspec.lock`, `android/app/src/main/AndroidManifest.xml` (CAMERA + `uses-feature` không bắt buộc), `ios/Runner/Info.plist` (`NSCameraUsageDescription`), 4 file `generated_plugin*` Linux/macOS do `flutter pub add` sinh ra |
| Quét QR (R2) | `lib/repositories/customer/table_qr_content.dart` (mới), `lib/screens/customer/qr_scanner_page.dart` (mới), `customer_scan_tab.dart`, `customer_hub.dart` (`scanLauncher`), `customer_menu_tab.dart` |
| Repository + mô hình (R2/R3) | `main_customer_repository.dart`, `main_customer_mappers.dart` (mới), `customer_repository.dart`, `demo_customer_repository.dart`, `customer_models.dart` (`SharedCart`, `placeLabel`, `QrFailure.orderingClosed`, `CustomerApiException.code`) |
| Giỏ chung + giao diện (R3) | `customer_order_controller.dart`, `customer_context_controller.dart`, `customer_cart_panel.dart`, `customer_product_flow.dart`, `customer_orders_tab.dart`, `customer_table_banner.dart`, `customer_info_sheets.dart` |
| Sửa lỗi build `origin/main` | `lib/utils/display_formatters.dart` (+`hourMinute`) |
| Test | `table_qr_content_test` (4), `main_table_ordering_repository_test` (28), `table_ordering_flow_test` (18), `table_ordering_ui_test` (11), `table_ordering_fixtures.dart`; cập nhật `main_browse_flow_test`, `main_customer_repository_test`, `customer_browse_order_flow_test` |
| Test trực tiếp (opt-in) | `test_live/guest_live_test.dart` — chỉ chạy khi có `--dart-define=GE_BASE/GE_TENANT/GE_QR_A`, **chỉ dùng với stack cô lập** |

Gợi ý commit (Mobile):
1. `fix(mobile): add hourMinute formatter used by the guest order screens` — chỉ `display_formatters.dart` (xem cảnh báo 3.1).
2. `feat(mobile): guest scans the table QR, shared table cart and replay-safe ordering` — phần còn lại (kèm `pubspec.*`, native, test).

Kiểm tra: `flutter analyze` → 0 lỗi; `flutter test --dart-define=AICOS_MAIN_API=false` → **1107 PASS / 10 SKIP / 0 FAIL**; `flutter test test/customer/customer_main_mode_test.dart --dart-define=AICOS_MAIN_API=true` → 3 PASS. Nếu stack cô lập đang chạy: lệnh `test_live` ở đầu file `guest_live_test.dart`.

## 3. Điểm dễ xung đột / cần chú ý khi commit

1. **`origin/main` Mobile hiện không build được**: code khách đã commit (`customer_orders_tab.dart`, `order_status_widgets.dart`) dùng `hourMinute`, nhưng hàm này chỉ có trong thay đổi **chưa commit** của `lib/utils/display_formatters.dart` ở cây chính (cùng `shortId`, `shortTxnRef` của luồng payOS). Nhánh Mobile ở trên thêm **đúng** đoạn `hourMinute` (giống hệt WIP, cùng vị trí sau `mainTime`). Khi nhánh vào `main`, WIP ở cây chính sẽ trùng hunk này: gộp bình thường, giữ `shortId`/`shortTxnRef` của người kia. Nên commit sửa lỗi build này **trước/độc lập**.
2. **`pubspec.yaml`/`pubspec.lock` ở cây Mobile chính đã có WIP** (`qr: ^3.0.2` của payOS). Nhánh Mobile chỉ thêm `mobile_scanner`. Hai thay đổi nằm kề nhau → có thể conflict dòng; giữ **cả hai** dependency, rồi chạy `flutter pub get` và để lock tự cập nhật (không sửa tay `pubspec.lock`).
3. **File dùng chung với Staff:** `display_formatters.dart` (mục 1). Không đụng `bill_payment_screen`, `widgets/billing/*` v.v.
4. **`docs/IMPLEMENTATION_LOG.md` lẫn WIP** của payOS/T5: dùng `git add -p`; các mục của Guest nằm ở **đầu file** (các tiêu đề "Guest/Customer: Gate D + R2/R3", "Gate E", "Gate C phía Backend", "brief Backend", "đề xuất quyết định Gate B/C", "R1: kiểm tra payload trên Gateway thật"); phần còn lại là WIP khác.
5. **Migration Backend:** chỉ commit file, **không áp** lên database đang dùng. Gate F (rollout) chưa duyệt. Bật `QrOrdering:GuestBillLater` ở môi trường thật cần duyệt riêng và test Payments (mục 4).
6. `git add -N` trong hai worktree chỉ đánh dấu "intent to add" để xuất patch; `git add` bình thường là được.
7. CRLF/LF: Git sẽ cảnh báo, bình thường trong repo này (`* text=auto`).

## 4. Chưa kiểm chứng (đừng coi là đã xong)

- **Payments/thu ngân:** thu Bill phiên cho đơn `guest_bill_later`, hủy đơn, giảm giá, đóng phiên với đơn này **chưa chạy** (stack cô lập không có Payments). Khi công tắc bật, các luồng dùng `PayFirst` (giảm giá `SetSessionManualDiscount`, quy tắc hủy `OrderCancellationRules`, guard hủy ở `OrderEndpoints`) sẽ coi đơn khách như đơn POS — cần test nhiều dịch vụ trước khi bật.
- **Đồng thời trên PostgreSQL thật:** đã chứng minh 8 request song song cùng key → 1 đơn và khác key → 1 đơn (trên stack cô lập), nhưng chưa có chỉ mục unique cho `(TenantId, TableSessionId, IdempotencyKey)`; hiện dựa vào khóa advisory theo bàn. Khách chưa đăng nhập có `CustomerId` null nên chỉ mục unique sẵn có không chặn trùng.
- **Crash thật** giữa lấy giỏ và lưu đơn: mới mô phỏng trạng thái sau crash (bản ghi pending + giỏ trống), chưa kill process.
- **Unit-billing / `transfer.legacy_session`:** chỉ có trong WIP của cây `AICOS-BE` chính, **không** có trong `origin/main`. Quyết định B3 (khách không đặt khi phiên của nhân viên) chưa áp dụng được trên main; xem `docs/BACKEND_BRIEF_GUEST_QR_ORDERING_GATE_C_20261125.md` mục 2.
- Thời gian thực (SignalR), thông báo, đăng nhập khách, bản đồ vẫn "chưa khả dụng". Token phiên bàn chỉ lưu trong bộ nhớ.
- Thiết bị: chỉ OPPO CPH2333; iOS chỉ thêm khóa mô tả quyền camera, chưa chạy.

## 5. Docs ở repo Mobile chính (`D:\ki9\sep490\Sep490\AICOS-Mobile`)

Đã sửa/mới, chưa commit — chỉ các file này là của Guest:

| File | Ghi chú |
| --- | --- |
| `docs/IMPLEMENTATION_LOG.md` | `git add -p`, chỉ các mục Guest ở đầu file (mục 3.4) |
| `docs/GUEST_CUSTOMER_PROGRESS.md` | bảng Gate B/C/D/E, R1–R3 |
| `docs/BACKEND_BRIEF_GUEST_QR_ORDERING_GATE_C_20261125.md` | brief cho người phụ trách Backend (đã đính chính theo `origin/main`) |
| `docs/GUEST_CUSTOMER_GATE_B_C_DECISION_PROPOSAL.md` | quyết định Gate B (đã duyệt) + yêu cầu Gate C |
| `docs/CODEX_GUEST_CUSTOMER_R1_COMMIT_HANDOFF_20261125.md` | bàn giao R1 (đã commit mã R1; file này vẫn untracked) và file bàn giao này |
| `docs/screenshots/guest-customer/README.md` + `r1-real/` (5 ảnh) | ảnh R1 trên Gateway thật |

**Không** stage: `docs/README.md`, `docs/CODEX_COMMIT_PUSH_HANDOFF_20261124.md`, `docs/PAYOS_STAFF_INTEGRATION.md`, `docs/REAL_PAYOS_*`, `docs/CLAUDE_REAL_PAYOS_PAYMENT_PLAN.md`, `docs/CLAUDE_T5_*` (WIP khác).

## 6. Patch dự phòng + công cụ chạy lại (thư mục ghi chú phiên, ngoài repo)

`C:\Users\ASUS\AppData\Local\Claude-Data\claude_pzs8sxrjxfjjc\side-session-notes\local_974046ef-d067-45b7-b89a-d0178eade1c4\`
- `be-guest-qr-gate-c-20261125.patch` (áp lên `origin/main` Backend), `mobile-guest-r2-r3-20261126.patch` (áp lên `origin/main` Mobile, không gồm `pubspec.lock`: chạy `flutter pub get`).
- `gate-e/`: `make_env.js` (secret ngẫu nhiên, **không** kèm giá trị), `overlay.yml` (PostgreSQL + Redis cô lập, cổng 15434/16381), `start-services.ps1` (5 dịch vụ + Gateway 18090 trên máy), `e2e.mjs` (10 kịch bản Gate C; `GE_GATEWAY=18090` để đi qua Gateway), `prep_tables.mjs` (tạo bàn có QR thật). Đường dẫn trong script trỏ về thư mục scratchpad của phiên; sửa lại khi chạy ở nơi khác.

## 7. Trạng thái môi trường khi bàn giao

- Đã **dừng** toàn bộ stack cô lập (5 dịch vụ, Gateway, trang QR) và hai container `aicos-ge-postgres`, `aicos-ge-redis` (dừng, **không xóa**, volume còn). `aicos-main` (cổng 8081) không bị đụng và vẫn chạy.
- Điện thoại OPPO đang cài bản Main của nhánh Mobile (trỏ `127.0.0.1:18090`, mã thương hiệu `ge-c93c27bc`) → **không dùng được** khi stack cô lập đã tắt; cài lại bản từ `scripts\run-local.ps1` để quay lại Backend dev thường. Máy còn đăng nhập thu ngân (Nguyễn Thùy Linh) do lần chạy R1 (cú bấm nhầm đã báo người dùng).
- Hai worktree nằm trong `%TEMP%` (có thể bị dọn); sau khi commit xong có thể `git worktree remove` hai thư mục đó.


## 8. Codex publication validation (26/11/2026)

Actual rerun results: Mobile 1107 PASS / 10 SKIP, analyzer 0; Main isolation 3 PASS. Clean hotfix prefix: analyzer 0 and 236 customer tests PASS. Backend 798 PASS / 69 SKIP; clean core-prefix QR filter 68 PASS / 2 SKIP. Initial interrupted runs are not used as PASS evidence. Only the formatter hotfix is on main; R2/R3 remain on the named feature branches. Migration/rollout/test_live were not executed. See the Guest/Customer Codex entry in IMPLEMENTATION_LOG.md for source SHAs and limitations.
