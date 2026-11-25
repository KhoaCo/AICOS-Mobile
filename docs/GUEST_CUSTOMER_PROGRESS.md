# AICOS Guest/Customer Mobile — Tiến độ G0–G9

Kế hoạch: `docs/CLAUDE_GUEST_CUSTOMER_MOBILE_PLAN.md`. Phạm vi: **UI + Demo Mode** trong `AICOS-Mobile`. Không sửa Backend/database/Gradle, không migration/deploy/commit/push.

Quy ước kết quả: PASS / FAIL / SKIP / NOT RUN. Mọi PASS dưới đây chỉ là bằng chứng **Demo/client** (analyzer, unit, widget); không phải Backend E2E, camera thật, push thật, AI thật hay thanh toán ngân hàng thật.

## Bảng tiến độ

| Task | Trạng thái | Ghi chú |
| --- | --- | --- |
| G0 — Audit/baseline | DONE | Mục 1. Baseline analyzer 0 issue, test 872 PASS / 10 SKIP (chạy 25/11/2026 trước khi sửa) |
| G1 — Shell/design | DONE | Mục 2 |
| G2 — Home/Menu | DONE | Mục 3 |
| G3 — QR/session/cart | DONE | Mục 4 |
| G4 — Indoor Map | DONE | Mục 5 / log G4 |
| G5 — Orders/Session Bill | DONE | Đơn hàng Đang xử lý/Lịch sử, một tạm tính/phiên; **không có thanh toán trên app** (báo nhân viên, thu ngân thu tại quầy); trang Đặt món thành công; Demo driver "Thu ngân thanh toán tại quầy" |
| G6 — Notifications | DONE | Scope phiên/tài khoản, dedup, deep link an toàn |
| G7 — Customer | DONE | Demo login/logout giữ giỏ/phiên, voucher/lịch sử/sinh nhật, gợi ý fixture |
| G8 — Kiểm thử/ảnh | DONE (có giới hạn) | 1057 PASS / 10 SKIP; đã thao tác tay trên trình duyệt (web build), chưa chạy thiết bị thật |
| G9 — Backend mapping | DONE (tài liệu) | `docs/GUEST_CUSTOMER_BACKEND_MAPPING.md`, chưa tích hợp |

## 1. G0 — Audit/baseline

**WIP giữ nguyên (không revert/stage):** payOS bank QR, hóa đơn K80, Hủy QR, chuyển khoản, T5 Cup… Danh sách `git status` trước khi sửa được lưu ở thư mục ghi chú phiên (`wip_status_before_G0.txt`). Task chỉ chạm thêm 3 file chung có sẵn (xem bảng dưới); file WIP khác không bị sửa.

**Baseline (trước khi sửa code):** `flutter analyze` → *No issues found*; `flutter test --dart-define=AICOS_MAIN_API=false` → **872 PASS / 10 SKIP**. (Không dùng số 810/796 cũ.)

| Hạng mục | Tái sử dụng | Thiếu / làm mới | Cần duyệt (gate) |
| --- | --- | --- | --- |
| Theme/logo | `AppTheme`, `AppColors`, `AicosLogo` (đúng asset `aicos_logo.jpg`) | — | — |
| Menu/option | `Product`, `CartItem`, `ProductCustomizationSheet`, `normalizeVietnamese`, `formatVnd`, `shortId`, `MockProductRepository` (8 món gốc) | Thêm 5 món Demo, giỏ/draft riêng cho khách | — |
| Navigation | `AppRouter`, `AppRoutes` (thêm `/guest`) | Shell 6 tab riêng (`CustomerBottomNavigation`) — không đổi 5-tab Staff | — |
| State | pattern `ChangeNotifier` | Hub + 5 controller khách, repo Demo có state riêng | — |
| Identity | — | Identity Customer riêng (không sửa `MainIdentity.isSupportedStaff`) | Contract token/ownership (G9) |
| QR | `qr_flutter` (tạo QR) | Fixture QR có nhãn; **không có** dependency quét camera | **BLOCKED:** camera thật cần plugin + quyền camera được duyệt |
| Map | — | Model layout theo branch/floor, tọa độ chuẩn hóa | **BLOCKED:** contract layout/version do Manager cung cấp |
| Thanh toán | — | Demo driver giả lập xác nhận (có nhãn) | **BLOCKED:** QR legacy PayFirst vs SessionBilling (G9) |
| Realtime | — | Event stream Demo (dedup/out-of-order) | **BLOCKED:** push/FCM, auth, reconnect |

File chung có sẵn bị sửa tối thiểu: `lib/navigation/app_router.dart` (route `/guest`), `lib/screens/login_screen.dart` (nút “Tiếp tục với tư cách khách”), `lib/widgets/create_order/product_customization_sheet.dart` (cờ `restoringDraft` để nút hiển thị “Thêm vào giỏ” thay vì “Lưu thay đổi” khi khôi phục lựa chọn sau quét QR).

## 2. G1 — Shell/design

Xem `docs/IMPLEMENTATION_LOG.md` (mục Guest/Customer G1–G3) cho danh sách file, test và ảnh.

## 3. G2 — Home/Menu

Xem `docs/IMPLEMENTATION_LOG.md`.

## 4. G3 — QR/session/cart

Xem `docs/IMPLEMENTATION_LOG.md`.

## 5. G4 — Indoor Map

Xem `docs/IMPLEMENTATION_LOG.md` (mục G4). Phần Manager layout/API là BLOCKED chờ contract.

## 6. Đồng bộ Backend (kế hoạch R0–R9)

| Task | Trạng thái | Ghi chú |
| --- | --- | --- |
| R0 — Baseline/readiness | DONE (chỉ đọc) | [GUEST_CUSTOMER_R0_BASELINE_AND_R1_SCOPE.md](GUEST_CUSTOMER_R0_BASELINE_AND_R1_SCOPE.md): analyzer 0, 1056 PASS / 10 SKIP, Main-isolation 3 PASS; BE main `514ef53`; runtime NOT RUN (Docker tắt) |
| R1 — Branch/menu thật (browse-only) | DONE (client, chưa E2E) | Gate A đã duyệt; `MainCustomerRepository`, capability, danh mục động, ảnh data URL; test contract + responsive; Gateway thật NOT RUN |
| R2–R9 | Chưa bắt đầu | Phụ thuộc P0-A/B/C/D và các Gate B–F |
