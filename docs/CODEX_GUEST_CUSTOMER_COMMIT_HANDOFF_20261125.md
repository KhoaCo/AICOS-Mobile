# Bàn giao Codex — commit phần Guest/Customer Mobile (25/11/2026)

Claude **không** commit/push. Tài liệu này giúp Codex tách commit đúng phần Guest/Customer, không lẫn với WIP payOS / K80 / T5 / chuyển khoản đang có trong cây làm việc.

Repo: `D:\ki9\sep490\Sep490\AICOS-Mobile`, nhánh `main`. Chỉ Mobile; **không có thay đổi Backend, database, Gradle, `pubspec.yaml`/`pubspec.lock`**.

## 1. Phần Guest/Customer cần commit

### Mã nguồn mới (hoàn toàn của Guest/Customer)

| Đường dẫn | Ghi chú |
| --- | --- |
| `lib/models/customer/` | model khách, bản đồ trong nhà |
| `lib/repositories/customer/` | interface + `DemoCustomerRepository`, fixture Demo, `UnavailableCustomerRepository` (Main mode) |
| `lib/controllers/customer/` | hub + controller context/catalog/order/notification/account/map |
| `lib/screens/customer/` | shell 6 tab, các tab, chi tiết đơn, đặt món thành công, bản đồ, voucher, lịch sử… |
| `lib/widgets/customer/` | nav 6 tab, giỏ, thẻ món, bản đồ, sheet… |
| `test/customer/` | 12 file test (controller, luồng widget, responsive, bản đồ, Main-mode isolation, ảnh) |

### File có sẵn bị sửa tối thiểu (chỉ do task này, diff nhỏ)

| File | Thay đổi |
| --- | --- |
| `lib/navigation/app_router.dart` | thêm route `/guest` (+4 dòng) |
| `lib/screens/login_screen.dart` | nút "Tiếp tục với tư cách khách" (+6 dòng) |
| `lib/widgets/create_order/product_customization_sheet.dart` | cờ `restoringDraft` để nút là "Thêm vào giỏ" khi khôi phục lựa chọn sau quét QR (+5/−1) |

Ba file này trước đó **không** nằm trong danh sách WIP nên `git add` nguyên file là an toàn.

### Tài liệu

| File | Ghi chú |
| --- | --- |
| `docs/CLAUDE_GUEST_CUSTOMER_MOBILE_PLAN.md` | kế hoạch G0–G9 (chưa tracked từ trước) |
| `docs/GUEST_CUSTOMER_PROGRESS.md` | bảng tiến độ G0–G9 |
| `docs/GUEST_CUSTOMER_BACKEND_MAPPING.md` | G9, mapping Backend (chỉ tài liệu) |
| `docs/CODEX_GUEST_CUSTOMER_COMMIT_HANDOFF_20261125.md` | file này |
| `docs/screenshots/guest-customer/` | ~52 ảnh (≈8 MB): `G1…G7` (render test), `browser/` (Chrome), `device/` (OPPO thật), `README.md` ghi nguồn. Nếu muốn repo gọn, có thể chỉ commit `README.md` + `device/` + `browser/` và bỏ `G*`; ảnh tái tạo được bằng `AICOS_SCREENSHOT_DIR=<dir> flutter test test/customer/customer_screenshots_test.dart` |

### File **trộn WIP — cần stage từng hunk**

`docs/IMPLEMENTATION_LOG.md` đang có thay đổi của nhiều người (~152 dòng thêm). Phần của Guest/Customer là các mục có tiêu đề bắt đầu bằng:

- `## 2026-11-25 — Kế hoạch Guest/Customer Mobile để bàn giao Claude`
- `## 2026-11-25 — Guest/Customer …` (G0–G3, G4, G5–G9, các mục điều chỉnh: không tự thanh toán / làm lại UI / vẽ lại bản đồ)

Dùng `git add -p docs/IMPLEMENTATION_LOG.md` và chỉ nhận các hunk trên; để nguyên phần payOS/T5 cho commit riêng. Không stage `docs/README.md` (không phải của task này).

## 2. Không được đụng

Các file WIP đang modified/untracked từ trước (payOS bank QR, K80, Hủy QR, chuyển khoản, T5 Cup: `lib/screens/bill_payment_screen.dart`, `lib/widgets/billing/*`, `lib/models/main_*`, `docs/*PAYOS*`, `docs/CLAUDE_T5_*`, `test/payos_*`, v.v.) và `pubspec.*`. Danh sách `git status` trước khi Claude bắt đầu được lưu trong thư mục ghi chú phiên (`wip_status_before_G0.txt`).

## 3. Kiểm tra trước khi commit (đã chạy 25/11/2026)

```powershell
flutter analyze
flutter test --dart-define=AICOS_MAIN_API=false
flutter test test/customer/customer_main_mode_test.dart --dart-define=AICOS_MAIN_API=true
```

Kết quả gần nhất: analyzer **0 issue**; bộ test đầy đủ **1056 PASS / 10 SKIP / 0 FAIL** (baseline 872); test Main-mode isolation 3 PASS ở cả hai cờ; test khách 184 PASS sau lần chỉnh bản đồ cuối. Nếu Codex đổi WIP khác có thể làm số này lệch — chạy lại trước khi push.

## 4. Gợi ý cách tách commit

1. `feat(mobile): guest/customer demo flow` — toàn bộ mã `lib/**/customer/`, 3 file sửa tối thiểu, `test/customer/`.
2. `docs(mobile): guest/customer plan, progress, backend mapping, evidence` — các file docs ở trên + hunk của `IMPLEMENTATION_LOG.md` + `docs/screenshots/guest-customer/`.

Trước khi commit: `git diff --cached --stat` để chắc không có file WIP lọt vào; Git sẽ cảnh báo LF→CRLF (bình thường trong repo này).

## 5. Lưu ý chất lượng / hạn chế đã biết

- Đây là **Demo Mode**: toàn bộ dữ liệu là fixture, không gọi Backend. Ở Main-API mode khu khách chỉ hiện màn "Chưa khả dụng". Camera quét QR, push, bản đồ từ Backend, Main adapter là BLOCKED (xem `GUEST_CUSTOMER_BACKEND_MAPPING.md`).
- Khách **không thanh toán trên app**: chỉ có dòng nhắc báo nhân viên; thu ngân (Demo driver) xác nhận. API yêu cầu/hủy thanh toán trong `CustomerOrderController`/`CustomerRepository` vẫn còn nhưng không có đường vào từ UI (có thể dọn sau).
- Ảnh món dùng emoji trên ô màu vì fixture chưa có ảnh; `Product.imageUrl` đã được hỗ trợ nếu catalog cung cấp.
- Máy OPPO CPH2333 đang cài **bản Demo** (cùng package). Quay lại bản API thật: `powershell -NoProfile -ExecutionPolicy Bypass -File scripts\run-local.ps1 -DeviceId 506e58f8`.
- Thư mục build web tạm và log nằm ngoài repo (`%TEMP%`), không cần commit.
