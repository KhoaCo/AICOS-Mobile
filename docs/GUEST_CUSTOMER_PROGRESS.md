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
| R1 — Branch/menu thật (browse-only) | DONE (client, chưa E2E) | Gate A đã duyệt; `MainCustomerRepository`, capability, danh mục động, ảnh data URL; test contract + responsive; đã kiểm payload + UI trên Gateway thật và điện thoại (chỉ đọc), ảnh `screenshots/guest-customer/r1-real/` |
| Gate B | ĐÃ DUYỆT (25/11/2026) | B1-a: đơn Dine-in của khách vào Bar ngay, thu ngân thu theo Bill phiên (không giả `CashierId`); B2-a: giỏ chung theo bàn; B3-a: bàn đang có phiên nhân viên thì khách không đặt được, app báo gọi nhân viên theo mã lỗi rõ ràng. Chi tiết `GUEST_CUSTOMER_GATE_B_C_DECISION_PROPOSAL.md` |
| Gate E | ĐÃ CHẠY (stack cô lập PostgreSQL + Redis thật, 5 dịch vụ trên máy) | 10/10 PASS ở cả hai chế độ công tắc: replay, 8 request song song, crash recovery trên Redis thật, cartVersion, by-key, upsert, Bar thấy đơn khách khi bật. Chưa có Gateway/Payments trong stack. Chi tiết `IMPLEMENTATION_LOG.md` |
| Gate C | CODE + TEST XONG (InMemory 53 PASS; PostgreSQL/Redis thật 10/10; chưa commit) | Worktree BE `be/guest-qr-gate-c-20261125` từ `origin/main`: C0, C3, C4, C5, C6 (không đổi schema) và C1 (cột `Order.GuestBillLater` + migration chưa áp dụng, công tắc `QrOrdering:GuestBillLater` mặc định tắt). C2/B3 không áp dụng trên main; C7 đã có guard (cần bật cờ); C8 mapping lỗi ở Mobile. Chi tiết `IMPLEMENTATION_LOG.md` |
| Gate D | ĐÃ DUYỆT + CHẠY (26/11/2026) | `mobile_scanner`, quyền camera, token phiên trong bộ nhớ, phân tích QR an toàn; camera quét thật trên OPPO |
| R2 — Quét QR + phiên bàn | XONG phía client (stack cô lập, điện thoại thật) | Quét xong vào thẳng Menu, ghi rõ bàn/khu/chi nhánh; chưa chạy trên Backend triển khai thật |
| R3 — Giỏ chung + đặt món idempotent | XONG phía client (stack cô lập) | Giỏ của bàn trên server, `cartVersion`, `Idempotency-Key`, khôi phục theo key; Payments/thu ngân chưa kiểm |
| Kiểm Payments với đơn `GuestBillLater` | XONG (stack cô lập, 7/7 PASS) | Thu tiền mặt Bill phiên, bàn hỗn hợp POS+khách, giảm giá, hủy đơn, đóng phiên, khóa khi đang thu QR; chưa kiểm PayOS thật, ca thu ngân, hoàn tiền, crash thật |
| R4 — Theo dõi đơn thời gian thực | XONG phía client (stack cô lập, chưa commit) | SignalR `/hubs/orders` là gợi ý, app đọc lại Bill qua REST; polling 10 s khi kênh đứt; chip trạng thái ở tab Đơn; làm mới khi app quay lại. 309 test khách PASS; hub thật: trạng thái đổi sau ~0,4–0,7 s. Đã kiểm trên OPPO thật: app mở, nền, khóa màn hình (ảnh `screenshots/guest-customer/r4-real/`); polling trên hub thật 2/2 PASS; vòng đời bàn (thu tiền, đóng phiên) trên hub thật; và **trên `aicos-main` thật (27/11/2026) điện thoại tự đổi trạng thái đơn — người dùng xác nhận**. Chưa kiểm đổi mạng |
| Gate F — đưa Gate C vào `aicos-main` | ĐÃ TRIỂN KHAI LOCAL (27/11/2026, phase 0–5 đều được duyệt và chạy): backup + restore thử, cột `guest_bill_later` đã thêm, `aicos-main-order` chạy image `guestqr-20261127-c20a77e-pe0fcc58`, cờ `QrOrdering__GuestBillLater=true`. Đơn khách đầu tiên (bàn S04) đã đi hết: bếp → giao → hủy QR PayOS → thu tiền mặt → bill PAID, và Staff/khách trên điện thoại chạy tốt (người dùng xác nhận, bản tích hợp). **Còn mở:** phiên S04 chưa đóng; nhánh Backend `be/guest-qr-gate-f-…` chưa commit (Codex); container cũ `…-before-guestqr-cbbcfc77` và `…-before-linecancel2-…` còn giữ; chưa kiểm PayOS thật. Bàn giao: `CODEX_GUEST_CUSTOMER_GATE_F_BRANCH_HANDOFF_20261127.md` | [GUEST_CUSTOMER_GATE_F_ROLLOUT_PLAN_20261127.md](GUEST_CUSTOMER_GATE_F_ROLLOUT_PLAN_20261127.md): nền build là `be/line-cancel-publish-20261124` (c20a77e) + 2 commit Gate C, không phải `origin/main`; kiểm trước: 72 test QR PASS, snapshot khớp, migration chỉ 1 câu `ALTER TABLE`; có backup, smoke cờ tắt, bật cờ riêng, 3 cấp rollback |
| R5 — Tài khoản thành viên | CODE + TEST XONG (28/11/2026, stack cô lập; local commit `3ad7c32`; not pushed; chưa thử trên điện thoại) | Đăng nhập (login + select-brand), hồ sơ/điểm, đơn của tôi, voucher chỉ đọc, đặt món gắn thành viên; token chỉ trong bộ nhớ; 362 test khách PASS; stack cô lập có CustomerEngagement 2/2 PASS. Kế hoạch: [GUEST_CUSTOMER_R5_CONTRACT_AND_PLAN_20261128.md](GUEST_CUSTOMER_R5_CONTRACT_AND_PLAN_20261128.md); bàn giao: `CODEX_GUEST_CUSTOMER_R5_COMMIT_HANDOFF_20261128.md`. Chưa làm: đăng ký trong app, đổi điểm, xóa dữ liệu |
| R6 — Thông báo | XONG, ĐÃ THỬ TRÊN ĐIỆN THOẠI (29/11/2026, stack cô lập; commit local `d9fd11b`; chưa push) | Khách vãng lai: thông báo cục bộ theo trạng thái đơn của bàn (chỉ lưu trên máy); thành viên: hộp thư của máy chủ, đọc/đọc hết có hoàn lại khi bị từ chối; không khuyến mãi, không OS push; 407 test khách PASS; kiểm thử trực tiếp stack cô lập 1/1 PASS. Backend chỉ tạo thông báo Sẵn sàng / Đã thanh toán / Hoàn tất cho thành viên. Bàn giao: `CODEX_GUEST_CUSTOMER_R6_COMMIT_HANDOFF_20261129.md` |
| R7 — Bản đồ + tiện ích | XONG, ĐÃ THỬ STACK CÔ LẬP (29/11/2026; Mobile code commit `1cbac5a` local; not pushed; not deployed to `aicos-main`) | Endpoint công khai `GET /tables/public/branches/{id}/floor-plan` (không lộ QrToken/trạng thái), bảng `table_facilities` (migration chỉ thêm bảng) + API quản lý, app vẽ bàn và tiện ích (WC, bar, thu ngân, cầu thang, lối vào, vùng) trên một lưới; bản thật không nói bàn trống/đang dùng. Backend TableTests 35 PASS; Mobile 1257 PASS / 0 FAIL. Chưa có màn quản lý Web. Bàn giao: `CODEX_GUEST_CUSTOMER_R7_COMMIT_HANDOFF_20261129.md` |
| R8 — Nghiệm thu đầy đủ | ĐÃ CHẠY trên stack cô lập (29/11/2026); phát hiện Backend F1 đã sửa ở nhánh riêng (chưa commit) | Stack dựng từ `main` Backend `63bc8be` (9 dịch vụ gồm Reporting) + app `3f86185`. Live Flutter 8/8 PASS (khách, theo dõi đơn ×3, thành viên ×2, thông báo, bản đồ); `e2e.mjs` 10/10, `payments_e2e.mjs` 7/7; đối soát Đơn/Thanh toán/Bếp/Báo cáo 5/6 lần đầu, **6/6 sau sửa F1** (Báo cáo không ghi nhận doanh thu của thanh toán theo hóa đơn bàn; sửa: Ordering phát `PaymentSucceededEvent` cho từng đơn vừa trả). Báo cáo: [GUEST_CUSTOMER_R8_ACCEPTANCE_REPORT_20261129.md](GUEST_CUSTOMER_R8_ACCEPTANCE_REPORT_20261129.md) |
| R9 — Sẵn sàng rollout | BÁO CÁO XONG; **Phase 0 (backup + thử khôi phục) ĐÃ LÀM, PASS** (29/11/2026, chỉ đọc `aicos-main`); **Phase 1 (bản đồ + tiện ích: image Table + migration thêm bảng) ĐÃ LÀM, PASS**; **Phase 3 (khởi động dịch vụ khách ở `aicos-main`) ĐÃ LÀM, PASS**; **Phase 4 (điện thoại trỏ `aicos-main`) đã làm một phần**: người dùng thấy chi nhánh, bản đồ bàn và 31 tiện ích mẫu trên máy thật và **đã chạy trọn một vòng thật trên bàn S14** (khách + thành viên đặt, bếp, thu tiền mặt một hóa đơn, nhân viên đóng bàn; điểm 3 và 3 thông báo đúng); Phase 2 (sửa doanh thu Báo cáo; trên `aicos-main` Báo cáo thiếu 18 đơn đã trả) chờ Codex commit F1 và duyệt | Hiện trạng `aicos-main` (Table chưa có bảng tiện ích, Customer dừng/0 khách, Báo cáo thiếu 16 đơn đã trả), 1 migration chờ (`table_facilities`, additive), thứ tự rollout 5 phase cần duyệt riêng, rủi ro tồn đọng. Báo cáo: [GUEST_CUSTOMER_R9_ROLLOUT_READINESS_20261129.md](GUEST_CUSTOMER_R9_ROLLOUT_READINESS_20261129.md) |


## Codex local commit validation (2026-11-27)

This document records the earlier handoff. The current commit pass ran no deployment or migration and did not push or merge. Backend: 820 PASS / 69 SKIP, offline EF model check and plan PASS. Mobile R4: analyzer 0; full Demo 1121 PASS / 10 SKIP (311 customer tests included), commit `94e09a83c7a7e80c712c984cce8ec6107e016f31`. Staff fix: clean-prefix analyzer 0 and 29 PASS, commit `0254c2bd5b4fc7b9edd2f8e278b550a81ed31060` on main. See IMPLEMENTATION_LOG.md for local Backend SHAs and limitations.
