# Bàn giao Codex — Guest/Customer R5: tài khoản thành viên (28/11/2026)

Claude **không** commit/push. R5 nằm trong worktree riêng, chưa commit, chỉ chạm Mobile (không đổi Backend/DB/Gateway/`aicos-main`).

- Worktree: `C:\Users\ASUS\AppData\Local\Temp\aicos-mobile-guest-r5-20261128` (detached tại `cbb5a97` = đầu nhánh `mobile/guest-r2-r3-20261125`). **Commit R5 chồng lên `mobile/guest-r2-r3-20261125`** (hoặc lên `main` sau khi Mobile PR #1 được merge).
- Patch dự phòng (áp lên `cbb5a97`): `mobile-guest-r5-20261128.patch` ở thư mục ghi chú phiên.
- Kế hoạch và quyết định đã duyệt ("Theo khuyến nghị"): `docs/GUEST_CUSTOMER_R5_CONTRACT_AND_PLAN_20261128.md`.

## Làm gì

Khách đăng nhập bằng tài khoản thành viên của Backend, xem hồ sơ (hạng, điểm), sửa hồ sơ, xem "Đơn của tôi" và voucher còn dùng được; đặt món bằng QR khi đã đăng nhập thì đơn gắn thành viên. Quyết định đã duyệt: token **chỉ trong bộ nhớ**; **chưa** có đăng ký trong app; **chưa** đổi điểm lấy voucher; **chưa** xóa dữ liệu; kiểm chứng trên stack cô lập (có thêm CustomerEngagement).

- Đăng nhập = `POST /identity/auth/login` → từ chối nếu vai trò không phải `Customer` (và hủy phiên vừa mở) → `POST /identity/auth/select-brand` với mã thương hiệu của app → đọc `/customers/me`.
- Mọi lời gọi thành viên đi qua `_member`: 401 → làm mới token **một lần** (dùng chung giữa các lời gọi song song), thử lại một lần; refresh bị từ chối → `AccountExpiredEvent` và app đăng xuất, **không đụng** bàn/giỏ.
- Chỉ lời gọi **checkout** mang Bearer của thành viên (cùng `X-Table-Session`); các lời gọi giỏ không mang.
- Customer service không trả lời nhưng Identity vẫn chạy: thành viên vẫn đăng nhập, hạng và điểm hiện "Chưa cập nhật hạng và điểm" (không bao giờ hiện 0 điểm giả), màn tự đọc lại (1, 2, 4, 8, 15 giây) tới khi có. Hồ sơ của thành viên mới do Backend tạo chậm vài giây sau `select-brand`.
- Voucher: chỉ `Active` và chưa hết hạn; tiêu đề dựng từ loại/mức giảm ("Giảm 20.000đ", "Giảm 10%"), không hiện voucher sinh nhật. Lịch sử: bỏ đơn đã hủy, tên chi nhánh tra từ danh sách chi nhánh, thiếu thì "Chưa cập nhật". Gợi ý sản phẩm: rỗng (Backend không có).

## File (15 file, +1855/−38)

| File | Ý nghĩa |
| --- | --- |
| `lib/repositories/customer/main_customer_repository.dart` | đăng nhập, làm mới token, đăng xuất, `refreshIdentity`, `updateProfile`, `vouchers`, `history`, Bearer cho checkout |
| `lib/repositories/customer/main_customer_mappers.dart` | ánh xạ hồ sơ, hạng, voucher, lịch sử đơn |
| `lib/repositories/customer/customer_repository.dart`, `demo_customer_repository.dart` | thêm `logout`, `updateProfile`, `refreshIdentity`, `AccountExpiredEvent`; `tableOrdering()` có `login=true` |
| `lib/models/customer/customer_models.dart` | `CustomerIdentity.detailsKnown` |
| `lib/controllers/customer/customer_context_controller.dart`, `customer_account_controller.dart` | `logout()` đồng bộ + hủy phiên nền, `updateProfile` bất đồng bộ, xử lý `AccountExpiredEvent`, `refreshIdentity`, chống notify sau dispose |
| `lib/screens/customer/customer_profile_tab.dart`, `lib/widgets/customer/customer_profile_edit_sheet.dart` | hạng/điểm chưa biết, tự đọc lại, lỗi lưu hồ sơ hiện ngay trong sheet |
| `test/customer/member_account_test.dart` (mới, 21), `member_account_ui_test.dart` (mới, 28), `table_ordering_fixtures.dart`, `main_customer_repository_test.dart`, `main_table_ordering_repository_test.dart` | máy chủ giả có Identity/Customer/orders-mine; test hợp đồng, token, đăng xuất giữ bàn, UI 8 viewport × 3 cỡ chữ |
| `test_live/member_account_live_test.dart` (mới) | opt-in, chỉ stack cô lập |

Commit gợi ý: `feat(mobile): guest signs in as a member (profile, my orders, vouchers) with in-memory tokens`.

## Lỗi tìm ra khi người dùng thử trên điện thoại (đã sửa)

- "Lịch sử mua hàng" báo chưa có đơn dù DB đã có đơn gắn thành viên: lịch sử và voucher chỉ được tải **một lần lúc đăng nhập**. Sửa: `CustomerAccountController.load(silent:)` (giữ danh sách đang hiện khi đọc lại), màn Lịch sử và Ưu đãi **đọc lại mỗi lần mở** và hỗ trợ kéo để làm mới, và sau khi đặt món thành công (`onOrderPlaced` do hub nối) lịch sử của thành viên tự đọc lại. Màn Ưu đãi không còn ghi "bản Demo là fixture" ở bản thật.
- Test mới: đơn đặt sau khi đăng nhập hiện trong lịch sử không cần đăng nhập lại (controller) và màn Lịch sử đọc lại khi mở (giao diện). Hiện **363** test khách.

## Kiểm chứng

- `flutter analyze` 0 vấn đề; `flutter test test/customer` → **361 PASS** (trong worktree R5); bản tích hợp (cây chính + R2–R5) → 362 PASS kèm test Staff `session_bill_disposed_listener`.
- **Stack cô lập thật** (Identity + CustomerEngagement + Ordering qua Gateway 18090, `test_live/member_account_live_test.dart`): **2/2 PASS** — đăng ký, sai mật khẩu bị từ chối đúng thông báo, đăng nhập (hồ sơ thành viên mới tới sau vài giây: Thành viên, 0 điểm), đặt món bằng QR khi đã đăng nhập → đơn hiện trong "Đơn của tôi", sửa hồ sơ đọc lại đúng, đăng xuất rồi đăng nhập lại vẫn thấy đơn; hợp đồng `refresh` xoay token (token cũ bị từ chối 401, sau `logout` token bị từ chối).
- Stack cô lập cần dịch vụ CustomerEngagement (cổng 15110): `start-services.ps1` ở thư mục ghi chú đã thêm `customer`; chạy lại được. Hạ tầng `aicos-main` không dùng cho R5.

## Phát hiện Backend: điểm không được cộng khi thu theo Bill phiên

Đã kiểm trên stack cô lập: đơn thành viên đã `Completed/Paid` (thu tiền mặt Bill phiên) nhưng điểm vẫn 0, vì luồng Bill phiên không phát `OrderPaidIntegrationEvent` (và thương hiệu thử chưa có `loyalty_rules`). Không phải lỗi Mobile; brief cho Backend: `docs/BACKEND_BRIEF_MEMBER_POINTS_SESSION_BILL_20261128.md` (file mới, stage cùng R5). Kịch bản kiểm: `points_flow.mjs` ở thư mục `gate-e`.

## Chưa kiểm chứng

- Chưa thử trên điện thoại (điện thoại đang rút cáp khi làm bước này); chưa thử trên `aicos-main` (dịch vụ khách của nó đang dừng, và đăng nhập sẽ cần tài khoản thật).
- Hết hạn token ngoài đời thật: mới kiểm bằng máy chủ giả (ép hết hạn) và hợp đồng `refresh` trên stack thật, chưa chờ token thật hết hạn.
- Điểm tích lũy sau thanh toán, đổi điểm lấy voucher, đăng ký trong app, xóa dữ liệu cá nhân, thông báo (R6).

## Lưu ý khi commit

- Không stage `linux/` và `macos/` generated plugin files (Flutter tự sinh khi `pub get`, đã `git checkout --` trong worktree).
- `lib/widgets/billing/cashier_shift_summary.dart` bị `dart format lib` đổi nhầm lúc làm, đã hoàn lại; nếu `git status` thấy nó thì bỏ ra.
- Khi gộp với cây chính: `pubspec.yaml` đã có cả `qr` và `mobile_scanner` ở cây chính hiện tại.

## Codex local commit validation (2026-11-28)

- Local source commit: `3ad7c3269bd7681113b0597cdf2b109ff4506263`; parent `cbb5a97`; exact 19 Dart files, including history/voucher reload and both new regression cases.
- Actual analyzer: 0 issues. Actual test/customer: **362 PASS / 0 SKIP / 0 FAIL**. The source registers 311 baseline + 22 account + 29 UI cases; the two modified baseline cases were renamed, not removed. The earlier 361/363 handoff figures are not the current Codex result.
- linux/, macos/, cashier_shift_summary.dart, pubspec and unrelated payOS/K80/T5 WIP are excluded. No push or deployment; full Flutter suite, test_live and real-device checks were not rerun. Shared documentation hunks are committed separately on the same Guest branch.
