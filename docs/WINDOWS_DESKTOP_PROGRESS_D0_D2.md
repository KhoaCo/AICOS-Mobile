# AICOS — Windows Cashier/Barista: tiến độ D0–D2

Ngày: 01/12/2026. Nhánh làm việc: `feature/windows-cashier-barista` (worktree sạch từ `origin/main` cc8c97a). **Chưa commit/push, chưa deploy, không đụng database, aicos-main hay container.**

Kế hoạch giao việc: `CLAUDE_WINDOWS_CASHIER_BARISTA_IMPLEMENTATION_PLAN_20261201.md` (đang là tệp chưa theo dõi trong cây chính của người dùng, không chép vào nhánh này). Kế hoạch nền: [WINDOWS_CASHIER_BARISTA_MIGRATION_PLAN.md](WINDOWS_CASHIER_BARISTA_MIGRATION_PLAN.md).

## Tóm tắt trạng thái

| Task | Trạng thái | Bằng chứng |
| --- | --- | --- |
| D0 Baseline/mapping | **DONE** | Mục 1–2 dưới đây |
| D1 Windows runner | **DONE**: runner đã sinh; toolchain C++ đã cài; **debug và release build PASS**, release mở được cửa sổ thật | Mục 3 |
| D2 Shell/Auth/Responsive | **DONE trên widget test**; màn đăng nhập đã chụp trên cửa sổ Windows thật (125% DPI); **hai workspace chưa thao tác tay trên Windows** | Mục 4–5 |
| D3 Barista/KDS thật | **DONE ở mức code + test với API giả**; chưa chạy trên Backend thật (không thao tác dữ liệu aicos-main) | Mục 7 |
| D4a Thu ngân thật: đọc (dashboard + bàn + bill) | **DONE ở mức code + test với API giả**; chưa chạy trên Backend thật | Mục 8 |
| D4b-1 Gọi món thật tại bàn | **DONE ở mức code + test với API giả**; chưa chạy trên Backend thật, chưa gửi đơn thật | Mục 9 |
| D4b-2a Thu tiền mặt + ca thu ngân | **DONE ở mức code + test với API giả**; **tắt mặc định** (cờ build); chưa thu tiền thật, chưa chứng minh recovery trên Windows thật | Mục 11 |
| D5a Recovery qua khởi động lại (tiền mặt, ca, đơn) | **DONE ở mức code + test với API giả**; chưa chứng minh trên Windows thật (kill tiến trình, sleep/wake, ghi tệp thật) | Mục 12 |
| D5b Realtime, nối lại, polling dự phòng, sleep/wake | **DONE ở mức code + test với kênh giả và đồng hồ giả**; chưa nối SignalR thật tới Backend, chưa thử Windows sleep/wake thật | Mục 13 |
| D4b-2b Thu QR payOS + chuyển khoản | **DONE ở mức code + test với API giả**; **tắt mặc định** cùng cờ thu tiền; chưa thử với payOS thật | Mục 14 |
| D6 Preview K80, in qua Backend, đóng gói | **DONE ở mức code + test; bundle chạy được từ thư mục sạch trên máy này**; **chưa có máy in thật**, chưa thử máy Windows sạch | Mục 15 |
| Đơn mang về (tạo đơn, danh sách, thu tiền mặt/chuyển khoản theo đơn, giao món) | **DONE ở mức code + test với API giả**; thu tiền vẫn sau cờ `AICOS_DESKTOP_PAYMENTS`; **chưa chạy với Backend thật**; QR payOS cho đơn mang về **chưa làm** | Mục 16 |

## 1. D0 — Baseline

- Mobile `origin/main` = `cc8c97a2e0cce0f4a73685c15f367914ad8b09b6` (đã `git fetch`, trùng baseline của kế hoạch). Backend `origin/main` = `128a21d89d206ccbc7c39c60b39378914925065f` (đã fetch, trùng baseline; chỉ đọc, không sửa).
- Cây Mobile chính đang ở nhánh `feature/staff-payos-transfer-wip-20261130` (df4ecd4, snapshot WIP) và có thay đổi chưa commit ở `docs/IMPLEMENTATION_LOG.md`, `macos/Flutter/GeneratedPluginRegistrant.swift`, `pubspec.lock`. **Không đụng vào**; mọi việc nằm trong worktree `%TEMP%\aicos-windows-desktop-20261201`.
- Baseline source không chứng minh image/runtime aicos-main đã cập nhật: không kiểm tra runtime trong lượt này.

### Ma trận tái sử dụng

| Hạng mục | Nguồn có sẵn | Trạng thái cho desktop |
| --- | --- | --- |
| Đăng nhập, chọn chi nhánh, refresh, logout | `MainIdentityRepository` (token chỉ ở bộ nhớ) | **DONE**: `MainDesktopAuth` dùng lại, không sửa |
| Vai trò → workspace | `MainIdentity.canOperateCounter` / `canPrepare` (một `Role` Backend) | **DONE** (D2). Đa-role Cashier + Barista **chưa là contract**; không dùng |
| Menu, giỏ, tùy chọn món | `CreateOrderController`, `ProductCustomizationSheet`, `MockProductRepository` | **DONE** cho Demo (D2). Main: D4 |
| Bàn, đơn Demo | `DemoTableRepository`, `MockOrderRepository` | **DONE** cho Demo (D2) |
| Phiếu pha chế (model) | `BaristaTicket` | **DONE**: Demo KDS dùng đúng model của API |
| Barista Main (danh sách, nhận phiếu, in tem, WholeOrder/CupV1) | `MainBaristaRepository`, `BaristaTicketRepository`, `MainCupServingRepository` | **PARTIAL**: logic có, UI hiện là màn mobile; D3 tách UI desktop |
| Cashier Main (dashboard, ca, bill, tiền mặt, QR, chuyển khoản) | `MainCashierDashboardRepository`, `MainCashierShiftRepository`, `MainSessionBillRepository`, `MainCashPaymentRepository`, … | **PARTIAL**: logic có; D4 |
| Realtime | `SignalRKitchenRefreshChannel` chỉ gọi `JoinPosGroup` | **BLOCKED cho Barista (D5)**: KDS cần `JoinKitchenGroup` (cả hai hàm đều có trong `KitchenHub.cs`), cần adapter riêng |
| In K80 | `CustomerReceiptPrinter` chỉ Android (`MethodChannel`) | **Không dùng trên Windows**; D6 cần adapter mới hoặc preview |
| Quét QR camera | `mobile_scanner` không hỗ trợ Windows | **Đã loại khỏi desktop**: xem mục 3 |
| Role Server/Waiter riêng, chặn role đăng nhập Mobile | Backend chưa có | **Cần duyệt riêng**, không chặn D0–D2 |

## 2. Phạm vi file D0–D2

Mới (không sửa file hiện có nào của Mobile/Guest/Staff, ngoài `.metadata` thêm mục `windows`):

- `windows/` (runner, 15 tệp), `.metadata` (+ mục windows).
- `lib/main_desktop.dart`: entry point.
- `lib/desktop/`: `desktop_layout.dart` (lớp cửa sổ 960/1280), `desktop_auth.dart` (Demo/Main), `desktop_session.dart`, `desktop_workbench.dart`, `desktop_app.dart`, `desktop_kds_controller.dart`, `desktop_pos_controller.dart`, `demo/demo_kitchen.dart`, `screens/desktop_login_screen.dart`, `screens/desktop_shell.dart`.
- `lib/widgets/desktop/`: `desktop_state_views.dart`, `kds_board.dart`, `kds_ticket_tile.dart`, `kds_ticket_detail.dart`, `pos_board.dart`, `pos_table_panel.dart`, `pos_menu_panel.dart`, `pos_cart_panel.dart`.
- `test/desktop/` (241 test).

## 3. D1 — Windows runner và toolchain

- `flutter doctor -v`: Flutter 3.41.9 / Dart 3.11.5. Windows Desktop **ban đầu bị tắt** (`no-enable-windows-desktop`); đã bật bằng `flutter config --enable-windows-desktop` (cấu hình Flutter toàn cục của người dùng, không phải cài đặt công cụ). Không nâng cấp Flutter/Gradle/package.
- **(Đã xử lý, xem cuối mục)** Toolchain Visual Studio thiếu ban đầu: `vswhere` thấy Visual Studio 2022 Community 17.14 và Visual Studio 2026 Community 18.6 (đều chưa có workload) cùng SSMS 22; **không có** `VC.Tools.x86.x64`, workload *Desktop development with C++*, CMake component hay Windows SDK (`C:\Program Files (x86)\Windows Kits\10\Include` không tồn tại). `flutter doctor` báo `Visual Studio - develop Windows apps: incomplete`; `flutter build windows` kết thúc với `Unable to find suitable Visual Studio toolchain` (exit 1).
- Theo kế hoạch D1: **không tự cài** công cụ. Cần người dùng cài **Desktop development with C++** (kèm Windows 10/11 SDK) bằng Visual Studio Installer rồi chạy lại `flutter doctor` và hai lệnh bên dưới.
- Runner: `flutter create --platforms=windows --project-name aicos_mobile --org com.example --no-pub .` trong worktree; `.metadata` chỉ thêm mục `windows` (bản gốc của flutter create làm mất 5 mục nền tảng khác nên đã hoàn nguyên và thêm tay). `pub get` làm đổi 4 tệp đăng ký plugin Linux/macOS: đã hoàn nguyên, không thuộc phạm vi.
- Plugin: `windows/flutter/generated_plugin_registrant.cc` **không đăng ký plugin native nào**; `mobile_scanner` không có bản Windows nên không được nạp. Đồ thị import của `lib/main_desktop.dart` (86 tệp) chỉ phụ thuộc `flutter` và `http`; **không** import màn Customer/Guest, `mobile_scanner`, `CustomerReceiptPrinter`, `MethodChannel` hay `dart:io`.
- **Cập nhật 02/12 — cài toolchain theo yêu cầu của bạn:** cài workload *Desktop development with C++* (kèm Windows SDK 10.0.26100, CMake) vào Visual Studio Community 2022 17.14 bằng `setup.exe modify` chính thức. Hai lần đầu lỗi (một lỗi do tôi dùng sai cờ `--wait`; một do **11 tệp `_package.json` trong `C:ProgramDataMicrosoftVisualStudioPackages` bị hỏng**). Đã **chuyển** (không xóa) 11 thư mục cache hỏng sang `C:ProgramDataMicrosoftVisualStudioPackages_corrupt_20261202`, rồi cài lại: exit 0. `flutter doctor`: không còn vấn đề. Ổ C còn khoảng 7,7 GB.
- `flutter build windows --debug` PASS (`buildwindowsdunnerDebugaicos_mobile.exe`); `--release` PASS (`...Releaseaicos_mobile.exe`, tổng bundle khoảng 29 MB gồm `flutter_windows.dll` và `data`). Cảnh báo MSB8029: worktree nằm trong thư mục Temp nên build tăng dần có thể kém; nên chuyển worktree ra ngoài Temp khi làm tiếp.
- Chạy bản release thật: cửa sổ mở, màn đăng nhập hiển thị đúng, đổi kích thước 1366×768, 1024×768, 800×600, 640×480 (logic) trên màn hình 125% DPI (120 dpi) không lỗi; ảnh lưu ở thư mục ghi chú phiên (`windows-d1-shots-20261202`). **Chưa** chụp hai workspace (cần thao tác nhập liệu trên cửa sổ), chưa kiểm DPI 100/150/200%, chưa thử trên máy không cài Flutter.

Lệnh cần chạy sau khi có toolchain:

```powershell
flutter doctor -v
flutter run -d windows -t lib/main_desktop.dart --dart-define=AICOS_MAIN_API=false
flutter build windows --release -t lib/main_desktop.dart --dart-define=AICOS_MAIN_API=false
```

## 4. D2 — Shell, Auth, Responsive

Hai workspace trong một app. Tài khoản Demo (mật khẩu `123456`): `NV1024` Thu ngân, `PC3001` Pha chế, `QL0001` Quản lý (cả hai). `NV2048` (phục vụ bàn) bị từ chối với lời nhắc dùng điện thoại.

- **Bố cục theo chiều rộng logic**: ≥1280 sidebar + nhiều panel (POS: Bàn | Menu | Giỏ & bill; KDS: 3 cột + chi tiết); 960–1279 thanh điều hướng gọn, POS hai panel (chọn bàn trong hộp thoại), KDS một cột theo tab + chi tiết; <960 một panel, drawer, tab Bàn/Menu/Giỏ, chi tiết phiếu thay danh sách có nút quay lại. Nội dung cuộn; tổng tiền và nút thao tác nằm ở chân panel cố định.
- **Trạng thái nằm trên lớp layout** (`DesktopSession`, `DesktopWorkbench`, controller POS/KDS): đổi kích thước, phóng to, khôi phục không làm mất giỏ, bàn đang chọn, ô tìm kiếm, phiếu đang chọn, bộ lọc.
- **RBAC**: workspace theo vai trò Backend trả về; workspace không được phép không có mục điều hướng và `select()` bị từ chối. Đăng xuất hỏi xác nhận (cảnh báo giỏ chưa gửi) và thu hồi token; phiên hết hạn (`expire`) đưa về đăng nhập kèm lý do, workspace biến mất.
- **Main API và Demo tách biệt**: phiên Main hiện từng workspace là "chưa nối API thật trên Windows" (D3/D4), **không** dùng dữ liệu Demo. Nhãn DEMO/MÁY CHỦ luôn hiển thị.
- **Demo tương tác**: POS chọn bàn (bàn chờ dọn bị chặn), chọn món với tuỳ chọn, chỉnh giỏ, xác nhận rồi gửi đơn đến Bar (một lần, giữ requestId khi lỗi), đơn xuất hiện là phiếu mới trong KDS; thu tiền mặt Demo có xác nhận. KDS tiếp nhận (kiểm tra status/cycle như API, 409 → tải lại + báo), hoàn thành toàn bộ món cần xác nhận, lọc theo bàn, tải lỗi có Thử lại, lỗi sau lần tải đầu giữ danh sách cũ và khóa thao tác đến khi tải lại.
- **Input**: Escape/đóng hộp thoại luôn là "không"; Enter trên danh sách phiếu chỉ chọn; nhấp đúp gửi một request (kiểm bằng `kitchen.accepts == 1` với phản hồi chậm, và gửi đơn hai lần khi đang gửi tạo một đơn). Mọi mục điều hướng và thẻ phiếu/bàn là điều khiển có focus (InkWell/ListTile); thanh cuộn hiện cho danh sách.
- **Chưa làm / không thuộc D2**: API thật cho KDS và POS (D3, D4), SignalR/recovery (D5), in và đóng gói (D6), kiểm tra phím tắt/touch trên thiết bị thật, chụp màn hình Windows.

## 5. Kiểm tra

| Lệnh | Kết quả |
| --- | --- |
| `flutter analyze` (worktree) | **PASS**, 0 issue |
| `flutter test --dart-define=AICOS_MAIN_API=false test/desktop` | **PASS**, 241/241 (88 D0–D2 + 14 D3 + 15 D4a + 18 D4b-1 + 21 D4b-2a + 22 D5a + 19 D5b + 25 D4b-2b + 19 D6) |
| `flutter test --dart-define=AICOS_MAIN_API=false` (toàn bộ) | **PASS**, 1639 PASS / 10 SKIP / 0 FAIL (1398 cũ + 241 mới) |
| `flutter build windows --debug -t lib/main_desktop.dart …` | **FAIL/BLOCKED**: `Unable to find suitable Visual Studio toolchain` |

Ma trận responsive tự động: 5 cỡ cửa sổ (640×480, 1024×768, 1280×720, 1366×768, 1920×1080) × 3 text scale (1.0/1.3/1.6) × (đăng nhập, Cashier, Barista) = 45 ô; mỗi ô không có exception/RenderFlex overflow, nút gửi đơn/tiếp nhận nằm trong cửa sổ. **Đây là widget test, không phải Windows E2E.** Kiểm chứng đột biến: đổi chân giỏ từ `Wrap` sang `Row` làm ô `cashier 640x480 @1.6x` FAIL; bỏ khóa `submitting` làm test gửi đôi FAIL; bỏ khóa busy/loading làm test nhấp đúp KDS FAIL; đã hoàn nguyên.

## 6. Cần duyệt / còn thiếu

1. Cài **Desktop development with C++** + Windows SDK cho Visual Studio 2022 hoặc 2026 để làm xong D1 (build debug/release, chụp ảnh rộng/hẹp, kiểm DPI 100/125/150/200%).
2. Giữ `flutter config --enable-windows-desktop` đã bật, hoặc yêu cầu tắt lại (`flutter config --no-enable-windows-desktop`).
3. Chấp nhận Demo KDS giữ bảng `DemoKitchen` trong bộ nhớ, đơn từ POS tự thành phiếu (không ghi DB).
4. Các quyết định RBAC (role Server/Waiter, chặn role đăng nhập Mobile) vẫn chờ duyệt riêng theo kế hoạch.
5. Chưa commit/push; nhánh `feature/windows-cashier-barista` và worktree tạm chỉ tồn tại trên máy này.

## 7. D3 — Barista/KDS trên API thật

Phiên đăng nhập máy chủ (Main) giờ mở hàng chờ pha chế thật; Demo giữ nguyên. Controller KDS dùng chung cho cả hai qua giao diện `KdsSource`.

- **Tái sử dụng**: `MainBaristaRepository` (hàng chờ), `BaristaTicketRepository` (đọc chi tiết phiếu), `MainOperationsRepository.updateKitchen` (hoàn thành toàn đơn, có kiểm tra capability), `MainCupServingRepository` + `MainCupIntent` (ly). File mới: `lib/desktop/kds_source.dart`, `lib/desktop/main_kds_source.dart`; `DemoKdsSource` nằm trong `demo/demo_kitchen.dart`.
- **Đọc không ghi**: mở hàng chờ hoặc chọn phiếu chỉ gọi GET. Danh sách không có món; món/ghi chú/ly đọc khi chọn phiếu.
- **Tiếp nhận**: POST `/kitchen/barista/tickets/{id}/accept` với `Idempotency-Key` và `expectedStatus`/`expectedRemakeCount` đúng như màn hình đã đọc. Một yêu cầu = một key + một body, giữ đến khi có phản hồi.
- **Mất ACK**: lệnh thành `uncertain`; **mọi lệnh khác bị khóa**, hiện nút "Gửi lại đúng yêu cầu cũ" (cùng key, cùng body). Danh sách vẫn được đọc lại. Test chứng minh chỉ có 2 POST cùng key.
- **409/4xx**: báo lý do, đọc lại danh sách, không còn gì pending, lần sau gửi yêu cầu mới. **401** gọi `onExpired` → về màn đăng nhập.
- **Hoàn thành toàn đơn** (WholeOrder): PUT có điều kiện, không ghi đè khi phiếu đã đổi (409). Phiếu CupV1 không hoàn thành cả đơn; có panel từng ly: Bắt đầu/Hoàn thành ly kèm `expectedVersion`, `Idempotency-Key`, giữ intent khi mất ACK; chỉ khi đã tiếp nhận, không bị khóa phục hồi và Backend báo `eligibleForBar`.
- **Khóa**: phiếu đang xác minh hủy hoặc bị khóa phục hồi không nhận/pha. Quá 30 phiếu: banner "Tải thêm", không âm thầm cắt.
- **Phát hiện lỗi có sẵn**: `BaristaTicketRepository.retry()` gọi `refresh()` ngay sau khi bị 409, mà `refresh()` xóa `error`, nên màn mobile mất thông báo 409 (trạng thái vẫn đúng). Desktop gửi lệnh nhận phiếu trực tiếp nên không bị. **Chưa sửa mobile** (ngoài phạm vi); nên sửa riêng nếu muốn.
- **Chưa làm trong D3**: in tem/phiếu và xem trước, lịch sử, thống kê theo bàn, giải quyết ly quá hạn của quản lý, SignalR `JoinKitchenGroup` (D5). Các thao tác đó vẫn nằm ở app điện thoại.
- **Chưa kiểm tra trên Backend thật**: toàn bộ bằng API giả ghi lại từng request ghi (`test/desktop/desktop_main_kds_test.dart`, 14 test, gồm 4 widget test qua `DesktopApp`). Cần stack cô lập hoặc người duyệt trước khi thử nhận/hoàn thành phiếu thật.

## 8. D4a — Thu ngân trên API thật: Trang chủ và Bàn (chỉ đọc)

Phiên máy chủ có quyền quầy (Cashier, BranchManager, BrandAdmin) mở workspace Thu ngân thật, **chỉ đọc**. Demo giữ nguyên POS Demo.

- **Trang chủ**: dùng lại `CashierDashboardController` + `MainCashierDashboardRepository` của app điện thoại (không viết lại). Ca của bạn (chỉ hiển thị; mở/kết ca chưa có), khoản thu đã xác nhận (reuse `CashierPaymentSummary`), Bill cần xử lý (reuse `CashierPendingBills`, "Tải thêm" khi còn phiên chưa kiểm), hoạt động gần đây (reuse `CashierRecentActivity`). Chạm Bill chờ mở bàn đó ở mục Bàn.
- **Bàn**: sơ đồ bàn theo khu (`floor-plan`) + phiên đang mở (`qr/sessions`): trạng thái, "Xin bill", số tiền theo phiên. Chọn bàn đọc Bill tổng hợp của phiên (`GET /payments/bills?sessionId=`): món, tuỳ chọn, mã đơn, tạm tính/giảm/thuế/phí/tổng, trạng thái (Chưa thanh toán / Đang chờ QR / Cần đối soát / Đã thanh toán), cờ giảm giá chờ duyệt và hủy đơn đang xác minh. Bill không khớp phiên/chi nhánh/bàn bị từ chối ("chưa được xác minh").
- **Không có ghi**: không tạo Bill, đơn, thanh toán hay ca. Test xác nhận mọi request là GET.
- **Lỗi/trạng thái**: tải lỗi có Thử lại; 404/503 → "Backend chưa cung cấp"; 403 → không đủ quyền; 401 → về đăng nhập; bàn không có phiên, phiên chưa có món (`billing.empty`), bàn ngừng phục vụ đều có lời giải thích; không bịa số liệu khi chưa mở ca.
- **Responsive**: rộng: sơ đồ + chi tiết 400px; vừa: 340px; hẹp: chi tiết thay sơ đồ có nút quay lại. Bàn đang chọn giữ qua đổi kích thước (test 3 cỡ × 2 text scale).
- **Chưa làm**: gọi món, thanh toán tiền mặt/QR/chuyển khoản, mở/kết ca, chuyển bàn, hủy món, giảm giá, đơn mang về/đặt trước, in bill (D4b trở đi). Test: `test/desktop/desktop_cashier_main_test.dart` (15 test); chưa chạy trên Backend thật.

## 9. D4b-1 — Gọi món thật tại bàn

Trong workspace Thu ngân (phiên máy chủ), chi tiết bàn có nút **Gọi món cho bàn này / Gọi thêm món**; mục **Gọi món** gồm menu thật của chi nhánh và giỏ hàng. **Chưa gửi đơn thật nào**: toàn bộ kiểm bằng API giả.

- **Tái sử dụng**: `MainProductCatalogRepository` (menu + danh mục + tuỳ chọn của Backend), `CreateOrderController` (giỏ, tìm kiếm, kiểm tra số lượng), `ProductCustomizationSheet`, `OrderRequestIdentity`, `MainOperationsRepository.submitCart` (có kiểm tra capability `counterIdempotency`, `counterTableSessions`, `expectedTableSession`). File mới: `desktop_order_controller.dart`, `order_cart_panel.dart`, `cashier_order_view.dart`; `PosMenuPanel` và `PosCartLine` dùng chung với Demo.
- **Đơn DineIn**: bàn chưa có phiên → mở phiên mới (không gửi `expectedSessionId`); bàn đang có phiên → gọi thêm kèm `expectedSessionId` (Backend từ chối nếu phiên đã đổi). Giá lấy từ Backend; client không tự tính lại.
- **Một giỏ = một Idempotency-Key**: giỏ không đổi giữ nguyên key. Bàn đang chọn, giỏ, tab đang xem giữ qua đổi kích thước.
- **Mất phản hồi** (không có mã HTTP, 5xx, 408, 429): đơn có thể đã được lưu. Giỏ **bị khóa** (không thêm, bớt, đổi số khách, đổi bàn); chỉ có ba lối: *Gửi lại đúng đơn cũ* (cùng key, cùng món, cùng bàn/phiên; test chứng minh Backend chỉ có một đơn), *Kiểm tra bill của bàn* (mở bàn để đọc bill), hoặc *bỏ khóa* sau khi hỏi xác nhận (cảnh báo có thể tạo đơn thứ hai).
- **Từ chối rõ ràng** (4xx): giữ giỏ, giải thích (409: bàn/phiên đã đổi), không còn gì pending. 401: về màn đăng nhập.
- **Chặn**: không gửi khi chưa chọn bàn hoặc giỏ trống; bàn ngừng phục vụ không có nút gọi món; giỏ của bàn A không bị chuyển sang bàn B nếu chưa xác nhận xóa; đơn chờ xác minh không cho gọi bàn khác. Gửi đơn luôn có hộp thoại xác nhận (Escape/Quay lại là không).
- **Sau khi lưu**: thông báo mã đơn thật, xóa giỏ, đọc lại sơ đồ bàn và bill.
- **Phát hiện khi làm**: nút "Gọi món" ở cuối chi tiết bàn bị che trong cửa sổ thấp (640×480, chữ 1.6×); đã chuyển lên đầu panel.
- **Chưa làm**: đơn mang về (Takeaway), sửa/hủy món sau khi gửi, chuyển bàn, giảm giá, in phiếu; thanh toán (D4b-2).
- **Test**: `test/desktop/desktop_order_main_test.dart` (18 test) và `cashier_api_fake.dart`; đã kiểm chứng đột biến: bỏ khóa giỏ làm test đỏ, đổi key khi gửi lại làm test đỏ.

## 10. Lưu ý trước khi commit

- Giữa phiên làm việc, 12 tệp runner không đổi (`windows/flutter/CMakeLists.txt`, `windows/runner/CMakeLists.txt`, `flutter_window.*`, `win32_window.*`, `utils.*`, `resource.h`, `runner.exe.manifest`, `app_icon.ico`, `windows/.gitignore`) **biến mất khỏi worktree** (không rõ nguyên nhân; build báo `does not contain a CMakeLists.txt`). Đã sinh lại bằng `flutter create --platforms=windows --project-name aicos_mobile --org com.example --no-pub .` (chỉ tạo tệp thiếu, không ghi đè tệp đã sửa) rồi build release PASS. **Trước khi commit phải kiểm `windows/` đủ tệp** và `git diff .metadata` chỉ thêm 3 dòng mục windows.
- `flutter pub get`/`analyze` làm đổi 4 tệp đăng ký plugin Linux/macOS mỗi lần chạy; đã hoàn nguyên bằng `git checkout -- linux macos` trong worktree này. Đừng đưa chúng vào commit.
- Worktree nằm trong thư mục Temp (cảnh báo MSB8029): nên chuyển ra ngoài Temp khi tiếp tục.
- `scripts/Build-WindowsBundle.ps1` tạo `dist/` (đã có trong `.gitignore`); không commit `dist/`, `build/`, `windows/flutter/ephemeral`.

## 11. D4b-2a — Thu tiền mặt trên Bill bàn và ca thu ngân

**Tắt mặc định.** Kế hoạch yêu cầu chưa cho vận hành thu tiền trên desktop khi chưa chứng minh recovery. Cờ build `--dart-define=AICOS_DESKTOP_PAYMENTS=true` (`MainBackendConfig.desktopPayments`) mới bật thu tiền mặt và mở/kết ca; bản mặc định chỉ hiện "chưa được bật, dùng app điện thoại". **Chưa thu đồng nào thật**: toàn bộ kiểm bằng API giả.

- **Tái sử dụng**: `MainSessionBillRepository` (`collectCash`, `retryUncertain`, `hasUncertainRequest`, `refresh`), `MainCashPrecheckRepository`, `MainCashierShiftRepository` (`open`/`close`/`retry`, key + body giữ đến khi có phản hồi). Mới: `desktop_payment_controller.dart`, `money_dialogs.dart`, `bill_payment_section.dart` (`BillPaymentStatus` cuộn cùng bill, `BillCollectButton` ghim dưới).
- **Thu tiền mặt một bill bàn** (một Bill tổng hợp theo phiên, không thu riêng từng đơn): (1) kiểm ca mới bằng `cash-precheck` (chưa mở ca → hộp thoại dẫn đến Mở ca, không gửi gì); (2) hộp thoại số tiền: khách đưa ≥ tổng và ≤ 100.000.000đ, hiện tiền thối, **phải tick "Tôi đã nhận đủ tiền mặt"**, Enter/Escape/Quay lại không xác nhận; (3) đọc lại bill ngay trước khi gửi, **nếu fingerprint hoặc tổng đã đổi thì không thu** (có món mới) và báo; (4) POST `/payments/bills/{id}/payments/cash` với Idempotency-Key, `fingerprint`, `amountTendered`, `confirmReceived`. Backend vẫn tự kiểm lại ca, tổng và két.
- **Chỉ thu khi `bill.canCollect`**: bill đã trả, cần đối soát, có QR đang chờ, giảm giá chờ duyệt, đang xác minh hủy đơn đều hiện lý do và không có nút thu.
- **Mất phản hồi**: yêu cầu giữ nguyên (key + body); nút thu **biến mất**, lệnh thu khác bị chặn kể cả sau khi đổi bàn rồi quay lại; chỉ có *Gửi lại đúng yêu cầu cũ* (cùng key; test: 2 POST cùng key, Backend ghi tiền một lần) hoặc *Kiểm tra bill* (Backend nói đã trả thì không thu lại, không gửi lệnh nào). Từ chối rõ ràng (400/403/409/422): giải thích, không pending; 404 và lỗi mạng/5xx vẫn coi là chưa rõ. 401: về đăng nhập.
- **Ca thu ngân**: Trang chủ có Mở ca (tiền đầu ca, ghi chú) và Kết ca (hiện tiền mặt dự kiến, nhập tiền kiểm đếm, hiện chênh lệch; gửi kèm version của ca); mất phản hồi → chỉ *Gửi lại đúng yêu cầu ca cũ* (cùng key); 409 báo ca đã đổi.
- **Bố cục**: chi tiết bàn chuyển thành vùng cuộn + chân ghim chứa "Gọi món" và "Thu tiền mặt" nên luôn thấy ở cửa sổ thấp.
- **Chưa làm**: thu QR/payOS và chuyển khoản, hủy QR, in hóa đơn, lịch sử giao dịch, đóng phiên bàn, đơn mang về, hoàn tiền (BLOCKED theo kế hoạch). **Recovery qua khởi động lại: xem mục 12** (đã có sổ yêu cầu chưa xác minh).
- **Test**: `test/desktop/desktop_payment_main_test.dart` (21 test, gồm ma trận cửa sổ × text scale). Đã kiểm chứng đột biến: bỏ kiểm fingerprint → test đỏ; không ẩn nút thu khi chưa rõ kết quả → test đỏ.

## 12. D5a — Recovery qua khởi động lại (sổ yêu cầu chưa xác minh)

Mục tiêu theo kế hoạch: một yêu cầu tiền/đơn/ca đã gửi mà chưa rõ kết quả phải **sống sót qua mất mạng, crash và khởi động lại**, được đối chiếu với Backend trước khi gửi lại, và **không bao giờ tự phát lại** khi mở app.

- **Sổ (`lib/desktop/recovery_journal.dart`)**: ghi **trước khi gửi** (write-ahead); chỉ xóa khi Backend trả lời dứt khoát. Nếu không ghi được sổ (đĩa lỗi) thì **không gửi** yêu cầu. Mỗi mục: loại (thu tiền mặt / đơn / mở ca / kết ca), nhân viên, chi nhánh, đối tượng (phiên bàn / bàn / ca), nhãn, đường dẫn, **Idempotency-Key**, nội dung gửi, thời điểm, và (tiền mặt) fingerprint bill đã xác nhận. **Không chứa mật khẩu, access token hay refresh token**; mã QR của bàn cũng không ghi (đọc lại từ sơ đồ bàn khi gửi lại).
- **Lưu trữ**: `%LOCALAPPDATA%\AICOS\desktop\pending-commands.json` (thư mục hồ sơ của người dùng Windows hiện tại), ghi vào tệp tạm rồi đổi tên đè (không bao giờ để lại nửa tệp), có checksum. Tệp hỏng/cắt cụt/sai checksum được **đổi tên sang `.corrupt-<thời điểm>`** và hiện cảnh báo "không biết yêu cầu nào còn dang dở, kiểm tra bill/ca/đơn bằng tay". **Chưa mã hóa bằng DPAPI** (nội dung chỉ là mã nghiệp vụ và số tiền; mã hóa cần FFI Windows, để D6 nếu bạn yêu cầu).
- **Sau khi mở lại app**: chỉ **đọc** sổ. Banner "Có yêu cầu chưa xác minh từ lần chạy trước" liệt kê yêu cầu của đúng nhân viên + chi nhánh đang đăng nhập (yêu cầu của người/chi nhánh khác được giữ nguyên và chỉ đếm). Mỗi yêu cầu có: **Kiểm tra với Backend** (chỉ GET), **Gửi lại đúng yêu cầu cũ** (cùng key, cùng body), **Bỏ (đã kiểm tra)** có hộp thoại cảnh báo.
- **Cách kiểm tra theo loại**: tiền mặt → đọc bill: đã PAID thì xóa mục, không thu lại; bill đã đổi (fingerprint khác) và chưa trả → mục bị đánh dấu *không còn dùng được* (ẩn nút gửi lại, chỉ cho bỏ); bill y nguyên chưa trả → cho gửi lại đúng yêu cầu cũ. Mở ca → có ca OPEN của bạn thì đã có hiệu lực. Kết ca → ca đó đã CLOSED thì đã có hiệu lực. **Đơn** → Backend không tra được theo mã yêu cầu nên chỉ hướng dẫn mở bill của bàn (nút "Mở bàn xem bill") rồi gửi lại hoặc bỏ.
- **Chặn trùng**: còn mục tiền mặt của phiên → không thu thêm phiên đó; còn mục ca → không mở/kết ca mới; còn mục đơn của bàn → không gọi món mới cho bàn đó (kể cả khi mục đến từ lần chạy trước).
- **Hết phiên đăng nhập (401) giữa lúc gửi** giữ nguyên mục (chưa biết kết quả); lần đăng nhập sau thấy nó trong banner. Từ chối rõ ràng (400/403/409/422) thì xóa mục.
- **Rủi ro còn lại, cần Backend xác nhận**: gửi lại *đơn* sau thời gian dài chỉ an toàn nếu Backend giữ khóa idempotency đủ lâu; chưa kiểm tra TTL khóa này. Banner cảnh báo mục quá 24 giờ.
- **Chưa làm**: lệnh nhận phiếu/ly của Barista chưa vào sổ (đọc lại phiếu cho biết sự thật, lệnh có điều kiện trạng thái nên rủi ro thấp); SignalR `JoinKitchenGroup`, nối lại, sleep/wake, polling dự phòng (D5b); kiểm chứng trên Windows thật bằng cách kill tiến trình giữa lúc gửi.
- **Test**: `test/desktop/desktop_recovery_test.dart` (22 test: sổ, tệp thật, khởi động lại cho tiền mặt/đơn/ca, banner, cỡ cửa sổ). Đột biến đã chứng minh: tự gửi lại khi mở app → test đỏ; bỏ ghi sổ trước khi gửi → test đỏ.

## 13. D5b — Realtime, nối lại, polling dự phòng, sleep/wake

SignalR chỉ là **gợi ý**; REST luôn là sự thật. Mọi thứ ở mục này **chỉ đọc**: không gửi lệnh, không phát lại lệnh nào sau khi nối lại hay thức dậy.

- **Hai kênh đúng vai trò**: màn Pha chế gọi `JoinKitchenGroup` (sự kiện `ReceiveKitchenTicket`, `TicketStatusChanged`, `OrderReadyForPickup`, `CupStickersPrinted`); màn Thu ngân gọi `JoinPosGroup` (`TicketStatusChanged`, `OrderReadyForPickup`, `PaymentSucceeded`, `TableBillRequested`). Tên hàm và sự kiện lấy từ `KitchenHub.cs` và `IKitchenNotifier.cs`; Backend tự kiểm vai trò. Transport: `SignalRRealtimeLink` qua gateway (`/hubs/kitchen`), dùng token của chính người dùng, nối lại tự động (0/2/5/10/30 giây) và **vào lại nhóm** sau mỗi lần nối lại rồi báo gợi ý để đọc bù.
- **`RealtimeCoordinator`** (một cho mỗi workspace): gộp một chuỗi gợi ý (300 ms) thành **một lần đọc**, biết sự kiện nào vừa đến; mỗi lúc chỉ một lần đọc chạy, gợi ý đến trong lúc đó được đọc một lần nữa sau đó; đọc lỗi chỉ ghi nhận, không dừng gì.
- **Polling dự phòng luôn chạy**: 60 giây một lần khi đang trực tiếp, 15 giây một lần khi mất kết nối (kể cả khi không có kết nối trực tiếp).
- **Nối lại có lùi thời gian**: 2 → 5 → 10 → 30 giây; kết nối bị đóng ở phía máy chủ cũng được nối lại.
- **Cửa sổ**: mất tiêu điểm (`inactive`) **không đổi gì** (màn hình vẫn ở trước mặt thu ngân); thu nhỏ/ẩn (`hidden`/`paused`) **dừng** kết nối và polling; quay lại (`resumed`) nối lại, vào lại nhóm và đọc ngay.
- **Sleep/wake**: Windows không báo thức dậy cho app, nên một nhịp đồng hồ đến muộn hơn 20 giây được coi là vừa thức dậy: bỏ socket cũ, nối mới, đọc ngay.
- **Đọc im lặng** (`refreshLive`): không vòng quay, không banner lỗi, không đổi phiếu/bàn đang chọn; đọc lỗi thì giữ nguyên màn hình. KDS bỏ qua lần đọc khi đang có lệnh hoặc đang tải thủ công. Thu ngân thay sơ đồ bàn, phiên và bill của bàn đang chọn khi đọc thành công; dashboard (nhấp nháy khi tải) chỉ đọc lại khi có `PaymentSucceeded`/`TableBillRequested` và đang ở Trang chủ.
- **Chỉ báo kết nối**: "Trực tiếp / Đang nối… / Ngoại tuyến · tự tải lại / Tạm dừng", kèm giờ lần đọc thành công gần nhất và cảnh báo lần đọc gần nhất lỗi, để màn hình cũ không thể giả làm màn hình hiện tại.
- **Sổ khôi phục không bị đụng**: nối lại, thức dậy và gợi ý chỉ đọc; test xác nhận yêu cầu tiền đang chờ vẫn là một POST và vẫn nằm trong sổ.
- **Chưa làm**: lệnh nhận phiếu/ly vào sổ khôi phục; thử bằng SignalR thật tới gateway; Windows sleep/wake thật; đường dẫn `/hubs/kitchen` cấu hình riêng nếu gateway đổi.
- **Test**: `test/desktop/desktop_realtime_test.dart` (19 test): gộp gợi ý, nhịp polling, lùi thời gian nối lại, vòng đời cửa sổ, wake, một lần đọc một lúc, đọc lỗi; KDS đọc im lặng; Thu ngân theo gợi ý, không gửi gì, 401 về đăng nhập. Đột biến đã chứng minh: bỏ phát hiện wake → test đỏ; bỏ tạm dừng khi thu nhỏ → test đỏ.

## 14. D4b-2b — Thu bằng QR payOS và chuyển khoản

Cùng cờ `AICOS_DESKTOP_PAYMENTS` (mặc định tắt). **Chưa tạo QR hay nhận tiền thật nào**: toàn bộ kiểm bằng API giả. Đều đi qua sổ khôi phục của D5a (ghi trước khi gửi, gửi lại nguyên văn, kiểm tra bằng đọc bill, không tự phát lại).

- **Chuyển khoản (xác nhận thủ công)**: nút *Chuyển khoản* mở hộp thoại: số tiền cần nhận, QR tài khoản cố định của chi nhánh kèm nội dung (`GET /payments/staff/transfer-qr`, chỉ vẽ khi là VietQR tĩnh hợp lệ; khách tự nhập số tiền), ô số tiền đã vào tài khoản (≥ tổng), và **phải tick "Tôi đã thấy đủ tiền vào tài khoản trong app ngân hàng"**. Đọc lại bill (fingerprint/tổng phải khớp) rồi POST `/payments/bills/{id}/payments/transfer` với Idempotency-Key. Không kiểm ca (không có két).
- **QR payOS**: nút *Tạo QR payOS* chỉ có khi Backend báo `qrAvailable`; hỏi xác nhận (QR đang chờ chặn tiền mặt/chuyển khoản/QR khác cho đến khi khách trả hoặc hủy); POST `.../payments/qr` với `providerCode` do Backend nêu.
- **Hiển thị QR**: chỉ vẽ **mã ngân hàng (VietQR) do Backend trả về** khi nó hợp lệ, đúng số tiền, còn hạn (`verifiedBankQr`). **Không bao giờ vẽ đường dẫn trang thanh toán thành QR ngân hàng** (khác app điện thoại hiện vẽ kèm cảnh báo); thiếu mã ngân hàng thì ghi rõ và không vẽ. QR hết hạn: không vẽ, báo hết hạn, bill vẫn bị QR giữ cho đến khi hủy. Nhà cung cấp thử nghiệm (Mock) được gắn nhãn "QR thử nghiệm, không phải tiền thật" và không vẽ mã ngân hàng.
- **Chỉ Backend xác nhận**: màn hình hỏi Backend (Backend hỏi payOS) mỗi 5 giây khi đang xem bill có QR chờ (dừng khi chuyển bàn, thu nhỏ cửa sổ hoặc rời); nút *Đối soát với payOS* hỏi ngay. Bill chỉ hiện "đã thanh toán" khi Backend trả về đã thanh toán; rời màn hình không hủy QR.
- **Hủy QR**: hỏi xác nhận, Backend kiểm tra với payOS; nếu payOS báo đã có tiền hoặc chưa xác nhận hủy thì giữ QR và báo lý do; hủy xong các cách thu khác hiện lại.
- **Mất phản hồi / khởi động lại**: mỗi lệnh (tiền mặt, chuyển khoản, tạo QR) là một mục sổ cho phiên bàn; còn mục thì mọi lệnh thanh toán khác của bàn đó bị chặn. *Kiểm tra bill*: đã PAID → xóa mục; với tạo QR, bill đã có QR chờ → xóa mục và dùng QR đó, không tạo lại; bill đổi và chưa có giao dịch → mục vô hiệu; bill y nguyên → cho gửi lại đúng yêu cầu cũ.
- **Phát hiện khi làm**: `QrImageView` trong hộp thoại làm `AlertDialog` lỗi layout (không đo được kích thước); hộp thoại vẽ QR trong khung cố định 200×200.
- **Chưa làm**: hoàn tiền (BLOCKED theo kế hoạch), in hóa đơn/biên lai, lịch sử giao dịch, đóng phiên bàn, đơn mang về, phân bổ QR vào ca (không tự phân bổ, đúng kế hoạch).
- **Test**: `test/desktop/desktop_qr_transfer_test.dart` (25 test): chuyển khoản, QR (tạo, hiển thị, hết hạn, thử nghiệm, polling, đối soát, hủy, bị từ chối), mất phản hồi, khởi động lại, ghi sổ lỗi, cỡ cửa sổ × chữ 1.6. Đột biến đã chứng minh: vẽ đường dẫn thanh toán thành QR → test đỏ; bỏ yêu cầu tick "đã thấy tiền" → test đỏ.

## 15. D6 — Preview K80, in phiếu/tem qua Backend, đóng gói

### 15.1 Biên lai K80 (xem trước, sao chép, in)

- Tái sử dụng `SessionEstimateDocument`, `SessionPaidInvoiceDocument`, `CustomerReceipt`, `CustomerReceiptPaper` (xem trước đúng khổ K80) và `loadReceiptStore`. Chi tiết bàn có nút **Xem tạm tính K80** (bill chưa trả) / **Xem hóa đơn K80** (bill đã trả); chạy cả khi thu tiền đang tắt vì chỉ đọc.
- **Hóa đơn đã trả** dựng từ bằng chứng thanh toán Backend trả về (`GET /payments/bills/{id}/invoice`, phải PAID, đúng phiên/chi nhánh). **Tạm tính** mang QR ngân hàng của Backend nếu có (chỉ khi hợp lệ, đúng tổng), nếu không thì QR cố định của chi nhánh; mỗi phiếu một QR.
- Mỗi lần sao chép hoặc in đều **đọc lại bill trước**, nên thứ ra khỏi màn hình là thứ Backend nói lúc đó. Xem trước, sao chép, in **không** tạo thanh toán, QR, print job và không đổi trạng thái bill.
- **Adapter in là một giao diện** (`DesktopReceiptPrinter`); mặc định `UnavailableReceiptPrinter`: bấm *In* báo "bản này chưa có adapter in K80 trên Windows nên chưa in gì". Kết quả chỉ có hai loại, **không loại nào nghĩa là giấy đã ra**: `unavailable` và `handedOff` ("đã chuyển, chưa xác nhận giấy đã in, kiểm tra tại máy in"). `CustomerReceiptPrinter` (Android) không được gọi trên Windows.
- **Đánh giá phương án máy in thật (chưa thử, chưa có máy)**: (a) hộp thoại in/PDF của Windows qua gói `printing`: thêm phụ thuộc mới, kết quả phụ thuộc driver K80; (b) ESC/POS thô qua hàng đợi spooler (FFI `winspool`): cần bộ dựng ESC/POS và quản lý cắt giấy/QR; (c) máy in mạng cổng 9100 bằng `dart:io` socket: không cần plugin, cần IP và ESC/POS; (d) cổng COM ảo USB. Hóa đơn hiện chỉ có dạng HTML cho hộp thoại in Android, nên (b)(c)(d) cần thêm bộ dựng ESC/POS từ cùng `CustomerReceipt`. Nên chốt sau khi biết **model máy in** và có máy để thử; đến lúc đó mọi trạng thái in ghi **NOT TESTED**.

### 15.2 Phiếu pha chế và tem ly qua Backend

- Phiếu ở màn Pha chế có mục **In phiếu và tem**: danh sách print job đúng trạng thái Backend báo (đã xác minh in / đang chờ / chưa xác minh / thất bại, nhãn MOCK, "chưa cấu hình máy in"), **Xem trước** (đọc `print-jobs/{id}/preview`, dùng lại `BaristaPrintPreview`), **In tem dán ly** (chọn món và số bản bằng `BaristaLabelsSheet`) và **In lại phiếu**.
- **Backend in và ghi audit; ứng dụng chỉ gửi lệnh**, không nhúng machine key. Lệnh tem/in lại dùng chung cơ chế với tiếp nhận phiếu: một Idempotency-Key + một body giữ đến khi có phản hồi; mất phản hồi khóa mọi lệnh khác và chỉ cho gửi lại đúng yêu cầu cũ. Thông báo luôn ghi "chưa xác nhận giấy đã in"; ứng dụng không bao giờ tự đánh dấu job đã in.
- Chỉ phiếu đã tiếp nhận, không khóa phục hồi, không đang xác minh hủy mới in được. **In lại** bị tắt với job đang chờ/đang in; job chưa xác minh kết quả cần xác nhận rủi ro ("có thể tạo thêm một bản đã in") và gửi `confirmUnknownRisk`.
- Demo không có print job (mục không hiện).
- **Phát hiện khi làm**: thêm nút K80 làm chân ghim của chi tiết bàn quá cao ở cửa sổ 640×480 chữ 1.6× (tràn 37 px, bắt được bằng ma trận cửa sổ); chân ghim giờ cao tối đa 30% màn hình và cuộn riêng.

### 15.3 Đóng gói (`scripts/Build-WindowsBundle.ps1`)

- Lệnh: `.\scripts\Build-WindowsBundle.ps1 -Demo` hoặc `-Gateway http://máy-chủ:8081 [-EnablePayments] -Zip`. Các bước: build release; chép **cả** thư mục Release (exe, `flutter_windows.dll`, `data/`) vào `dist/aicos-counter-<phiên bản>[-demo]/`; thêm `vcruntime140.dll`, `vcruntime140_1.dll`, `msvcp140.dll` lấy từ thư mục redist của Visual Studio (triển khai kèm ứng dụng, không cần cài Visual C++ Redistributable); quét phụ thuộc bằng `dumpbin`; ghi `SHA256SUMS.txt` và `README-BUNDLE.txt`; tùy chọn nén zip; rồi chạy thử từ một **bản sao tạm** với môi trường tối thiểu (PATH chỉ có thư mục hệ thống Windows, không có Flutter/Dart/Visual Studio).
- **Kết quả trên máy này (02/12/2026)**: PASS. Bản `-Demo` 29,8 MB (zip 12,4 MB). Mọi DLL phụ thuộc của `aicos_mobile.exe` và `flutter_windows.dll` nằm trong thư mục hoặc là DLL hệ thống/api-ms-win (không thiếu cái nào); cửa sổ "AICOS Quầy" mở và sống đủ 6 giây từ bản sao tạm. Không ký số, không installer, không phát hành, không deploy. `dist/` đã thêm vào `.gitignore` (không commit bản build).
- **NOT TESTED**: một máy Windows **sạch thật** (không có Visual Studio/Flutter và có thể thiếu runtime: máy này vẫn có runtime hệ thống nên không chứng minh được việc thiếu); DPI 100/125/150/200% (chỉ 125%); chạy bundle chế độ máy chủ với gateway thật; ký số/SmartScreen; cập nhật phiên bản. Cần một máy hoặc VM Windows sạch để nghiệm thu.

### 15.4 Hồi quy và nghiệm thu (chưa phải toàn bộ ma trận E2E)

| Hạng mục (kế hoạch mục 8) | Trạng thái |
| --- | --- |
| Responsive, RBAC, điều hướng, focus/nhập liệu, giữ trạng thái khi resize, lỗi kết nối | **PASS** (widget test: 5 cỡ cửa sổ × chữ 1.0/1.3/1.6; không phải E2E Windows) |
| Windows debug/release thực tế; ảnh hai workspace rộng/hẹp | build **PASS**, cửa sổ mở, đã chụp màn đăng nhập ở 4 cỡ (125% DPI); **chưa chụp hai workspace** |
| Hai Barista cùng nhận phiếu; version/cycle cũ 409; retry không lặp | **PARTIAL**: 409 và retry cùng key PASS với API giả; **hai máy thật chưa chạy** |
| Hai Cashier cùng thanh toán; precheck cũ; mất ACK; restart | **PARTIAL**: precheck, mất ACK, khôi phục sau restart PASS với API giả; **hai máy thật chưa chạy** |
| QR Pending/Confirmed/Failed, callback trễ/trùng, phục hồi attempt | **PARTIAL**: với API giả; chưa payOS thật |
| Bill PAID còn món chưa phục vụ không được đóng phiên | **PARTIAL**: nút *Kết thúc phiên* chỉ bật khi Backend trả `close-eligibility.canClose` (mục 17); kiểm bằng API giả, chưa Backend thật |
| Đơn mang về: thu tiền mặt/chuyển khoản, mất ACK, restart, giao món | **PARTIAL**: với API giả (mục 16); chưa Backend thật |
| SignalR reconnect/rejoin, polling, REST catch-up, sleep/wake | **PARTIAL**: kênh giả + đồng hồ giả; chưa SignalR/sleep-wake thật |
| Guest/Customer và Staff Mobile không bị phá | **PASS** (toàn bộ 1398 test hiện có vẫn đạt) |
| HTTP E2E trên PostgreSQL/Redis/Gateway cô lập | **NOT RUN** |
| Web FE | **NOT TESTED** (không có source) |

### 15.5 Điều kiện chuyển hẳn sang desktop (kế hoạch mục 9): chưa đạt

Chưa đạt: hai workspace dùng thử trên Windows thật với dữ liệu thật; bằng chứng E2E recovery; bundle chạy trên máy đích sạch và máy in thật (hoặc quyết định không in); phương án order/serve trên Staff Mobile; duyệt riêng việc bỏ Cashier/Barista khỏi Mobile; duyệt rollout/cờ/database.

## 16. Đơn mang về trên Windows

### 16.1 Phạm vi

- Mục mới **Mang về** trong workspace Cashier (giữa *Bàn* và *Gọi món*): danh sách đơn mang về của chi nhánh (`GET /api/v1/orders/?type=Takeaway`, 30 đơn gần nhất), tóm tắt (`GET /orders/staff/takeaway-summary`: đang xử lý / sẵn sàng), chi tiết một đơn (món, số tiền, tên nhận hàng, trạng thái, đối soát `GET /payments/orders/{id}/settlement`). Lọc *Đang xử lý* (mặc định) / *Tất cả*. Làm mới nhẹ theo tín hiệu realtime/polling khi đang ở mục này.
- **Tạo đơn mang về**: nút *Tạo đơn mang về* (ở danh sách) hoặc *Đơn mang về* (ở giỏ khi chưa chọn bàn). Cần **tên khách nhận hàng** (1–60 ký tự; ghi vào ghi chú `Tên nhận hàng: <tên>` như bản Mobile). Body: `type: Takeaway`, không bàn, không phiên, `Idempotency-Key` theo giỏ (cùng `OrderRequestIdentity`: giỏ không đổi → cùng key). Sau khi lưu: giỏ và tên được xóa cho khách kế tiếp.
- **Thu tiền theo đơn** (không có Bill/phiên bàn): *Thu tiền mặt* và *Xác nhận chuyển khoản* → `POST /api/v1/payments/transactions/cash|transfer` với `{orderId, branchId, amount, amountTendered}` + `Idempotency-Key`. Trước khi gửi: tiền mặt phải qua **cash-precheck** (cần ca mở; chuyển khoản không cần ca); rồi dùng lại `MainCashPaymentRepository.prepare` (hợp đồng Backend, vai trò quầy, đơn còn thu được, chưa có giao dịch chờ/đã ghi, đối soát *AwaitingPayment*); số tiền vừa đọc phải bằng số đang hiện. Hộp thoại dùng lại hộp thoại tiền mặt/chuyển khoản của bàn (phải tick "đã nhận đủ", Enter/Esc không xác nhận). Kết quả chỉ được tin khi phản hồi khớp: `MainCashReceipt` kiểm tra id, mã tham chiếu, trạng thái Succeeded, phương thức, đơn, chi nhánh, thu ngân, số tiền, tiền thối.
- **Giao món**: nút *Giao món* khi `order.canDeliver` (đơn WholeOrder, Ready, chưa giao), có hộp xác nhận → `POST /orders/{id}/deliver`; sau đó **luôn đọc lại đơn**. Mất phản hồi: nếu đọc lại thấy đã giao thì báo "đã giao (phản hồi bị mất)", nếu chưa thì báo chưa ghi nhận và giữ nút.

### 16.2 An toàn tiền và khôi phục (cùng cơ chế sổ khôi phục)

- Thêm `PendingKind.takeawayCash` và `takeawayTransfer` (chủ thể = id đơn). **Ghi sổ trước, gửi sau**: nếu không ghi được sổ thì không gửi. Còn mục chưa có phản hồi thì đơn đó **không thể thu thêm** (nút thu ẩn, khối đỏ "chưa biết tiền đã được ghi nhận hay chưa").
- Lỗi chắc chắn (400/403/409/422): xóa mục, báo lý do, đọc lại đơn. Mọi trường hợp khác — mất mạng, 5xx, hết thời gian, **hoặc phản hồi không khớp yêu cầu** — giữ mục (có thể tiền đã ghi). Không bao giờ tự gửi lại.
- Ba lối ra, như tiền ở bàn: *Kiểm tra với Backend* (chỉ đọc đơn: **đã Paid** → xóa mục, "không thu lại"; **đơn đã hủy/không còn thu được** → mục vô hiệu, ẩn nút gửi lại; còn Unpaid → cho gửi lại đúng yêu cầu cũ), *Gửi lại đúng yêu cầu cũ* (cùng key + cùng body, Backend chỉ ghi một lần), *Bỏ (đã kiểm tra)* sau xác nhận. Sau khi khởi động lại, mục hiện ở khung khôi phục ("Mở đơn mang về" để xem), không tự gửi.
- Đơn mang về chưa có phản hồi cũng nằm trong sổ (`PendingKind.order`, chủ thể `takeaway`, body `Takeaway`): sau khởi động lại *Gửi lại đúng yêu cầu cũ* gửi nguyên body (không cần bàn); còn mục thì không tạo đơn mang về mới.
- Sổ không chứa mật khẩu/token (đã kiểm tra bằng test như phần tiền bàn).

### 16.3 Test (`test/desktop/desktop_takeaway_test.dart`, 42 test)

Danh sách/tóm tắt/lọc/lỗi đọc/đối soát thiếu; chi tiết khi tắt thu tiền; tạo đơn (tên, giới hạn 60 ký tự, body Takeaway, giỏ bàn chỉ bỏ khi đồng ý, mất phản hồi, khởi động lại, đang có đơn chưa xác minh); thu tiền mặt (một lần, key, body, tiền thối, ca bắt buộc), chuyển khoản (không cần ca), số tiền đổi, đơn đã Paid, từ chối 409, mất ACK, không tới Backend, phản hồi sai, khởi động lại, đơn bị hủy, không ghi được sổ, hộp thoại bị bỏ; giao món (điều kiện, mất ACK, không tới, 409, không xác nhận); 5 cỡ cửa sổ × chữ 1.0/1.6; đổi cỡ cửa sổ giữ lựa chọn; Barista không thấy mục. Đột biến đã chứng minh làm test đỏ: bỏ ghi sổ trước khi gửi, bỏ cash-precheck, bỏ so số tiền, coi 409 là chưa xác minh, xóa mục khi phản hồi sai, xóa mục khi mất phản hồi, bắt chuyển khoản qua cash-precheck.

### 16.4 Chưa làm / không kiểm chứng

- **QR payOS cho đơn mang về**: chưa làm (đường thanh toán của đơn mang về là repository và polling riêng với bill bàn); chuyển khoản thủ công không hiện QR tài khoản (chỉ có nhắc nhập đúng số tiền).
- Hủy đơn mang về, hoàn tiền, in biên lai mang về, chuyển đơn: chưa có.
- Không chạy với Backend thật, không có hai máy thật, chưa kiểm tra trường hợp hai thu ngân cùng thu một đơn ngoài hành vi giả lập (Backend phải từ chối giao dịch thứ hai; app chỉ tin phản hồi khớp).
- **Quyết định của chủ dự án (02/12/2026)**: tên khách nhận hàng **bắt buộc** trên Windows (khác Mobile cho để trống); không cho tạo đơn mang về không tên.

## 17. Chi tiết bàn: đơn của phiên, giao món, kết thúc phiên

### 17.1 Chức năng

- **Đơn của phiên** (mục mới trong chi tiết bàn): đọc `GET /api/v1/orders/?tableId=…` và chỉ giữ đơn đúng phiên đang mở của bàn và đúng chi nhánh. Mỗi đơn hiện mã, giờ, trạng thái, thanh toán, các món (số lượng × tên), giờ giao. Đọc lỗi thì bill vẫn hiện (chỉ báo "chưa tải được danh sách đơn").
- **Giao món cho bàn**: nút *Giao món* chỉ hiện với đơn `canDeliver` (WholeOrder, Ready, chưa giao), có hộp xác nhận → `POST /orders/{id}/deliver`, rồi **luôn đọc lại**: mất phản hồi mà đọc lại thấy đã giao thì báo đã ghi nhận; chưa giao thì giữ nút. Đơn **phục vụ từng ly** không có nút ở Windows (ghi chú "dùng điện thoại").
- **Kết thúc phiên**: nút ở chân chi tiết bàn, chỉ hiện khi bill đã trả, **chỉ bật khi Backend trả `canClose: true`** (`GET /orders/qr/sessions/{id}/close-eligibility`). Khi Backend không có câu trả lời này (404) hoặc nói chưa đóng được thì nút tắt và hiện lý do bằng lời của Backend (chưa thanh toán, còn món chưa phục vụ, cần xác minh…). Có hộp xác nhận; dùng lại `MainSessionBillRepository` của Mobile: đọc lại bill + điều kiện, `POST /orders/qr/sessions/{id}/close`, rồi xác minh **cả hai service đã Closed** (bill CLOSED và `/orders/qr/sessions/{id}/bill` Closed). Mất phản hồi: đọc lại và nếu đã đóng thì báo thành công, nếu chưa thì báo "chưa xác nhận", nút vẫn bấm lại được (đóng lại là an toàn, Backend kiểm lại điều kiện). Đóng xong tải lại bàn: phiên biến mất.
- **Không ghi sổ khôi phục** cho hai thao tác này: chúng không chuyển tiền và lặp lại không gây tác dụng phụ (giao đã giao bị Backend từ chối 409; đóng phiên đã đóng được kiểm tra bằng đọc). Quyết định này cần chủ dự án xem lại nếu muốn sổ cho mọi lệnh ghi.

### 17.2 Test (`test/desktop/desktop_session_test.dart`, 27 test)

Danh sách đơn đúng phiên, rỗng, lỗi đọc, từng ly; giao món (xác nhận, bỏ, mất phản hồi, không tới Backend, 409); kết thúc phiên (chưa trả, Backend không có câu trả lời, bị chặn kèm lý do, đóng thành công, bỏ xác nhận, mất phản hồi, không tới Backend rồi bấm lại, 409); 5 cỡ cửa sổ × chữ 1.0/1.6 (bắt được một tràn 9,6 px ở hàng mã đơn và đã sửa). Đột biến làm test đỏ: nút đóng bật bất kể Backend, giao món không cần xác nhận, báo đã đóng khi chưa xác minh, đóng phiên không cần xác nhận.

### 17.3 Còn thiếu ở chi tiết bàn

Tách bill, chuyển bàn và lịch sử chuyển, phục vụ từng ly, lịch sử thanh toán của phiên, tạo bàn trống/dọn bàn. (Hủy cả đơn: mục 18; hủy bớt món và giảm giá: mục 21.) Chưa chạy với Backend thật; không đụng aicos-main/DB, không commit/push.

## 18. Hủy cả đơn của bàn

- Mỗi đơn đang xử lý trong *Đơn của phiên* có nút **Hủy đơn** mở hộp thoại dùng lại `MainOrderCancellationRepository` của Mobile (`GET/POST /orders/{id}/cancellation`, `/retry`): Backend quyết định có hủy được không (Bar chưa nhận); hộp thoại hiện điều kiện, nhận lý do 5–250 ký tự, hỏi xác nhận, gửi `expectedSessionId` + `expectedFingerprint` + lý do với Idempotency-Key.
- **Mất phản hồi**: repository giữ đúng key + body; chỉ được *Kiểm tra / tiếp tục yêu cầu cũ* (gửi lại cùng key hoặc `/retry` theo id), không tạo yêu cầu mới. Đóng hộp thoại khi chưa có phản hồi phải xác nhận; mở lại vẫn thấy yêu cầu cũ (kho `operations` giữ repository). Sau khi khởi động lại, khóa trong bộ nhớ mất nhưng Backend ghi nhận yêu cầu thì `GET` hiện yêu cầu đang hoạt động và tiếp tục bằng id (không tạo thêm); yêu cầu chưa tới Backend thì không có gì được ghi và có thể yêu cầu lại. Vì vậy **không dùng sổ khôi phục riêng** cho thao tác này; giới hạn giống Mobile.
- **Test** (`test/desktop/desktop_cancel_test.dart`, 19 test): yêu cầu đúng body + key, hoàn tất, đơn Bar đã nhận không hủy được, lý do ngắn, bỏ xác nhận, mất phản hồi, không tới Backend, đóng khi chưa có phản hồi, yêu cầu có sẵn ở Backend, 409, 5 cỡ cửa sổ × chữ 1.0/1.6. Đột biến làm test đỏ: bỏ xác nhận, cho lý do ngắn, đóng không hỏi khi chưa có phản hồi. (Đột biến "hiện form khi chưa có phản hồi" không làm test đỏ vì repository đã xóa `view` trong lúc chờ: lớp chặn thừa.)
- **Chưa làm**: hủy bớt món (giữ đơn), hủy đơn đã thanh toán/hoàn tiền (BLOCKED), giảm giá, tách bill, chuyển bàn. Chưa thử trên Backend thật.

## 19. Hóa đơn, Ca thu ngân, Thông báo (chỉ đọc)

Ba mục mới trong workspace Cashier, cùng bố cục danh sách + chi tiết (hẹp: một khung kèm nút quay lại; chọn lựa giữ khi đổi cỡ cửa sổ), làm mới nhẹ theo tín hiệu realtime khi đang ở mục đó. **Chỉ đọc**: không có thao tác ghi nào ở đây.

- **Hóa đơn** (`DesktopOrdersController`): mọi đơn của chi nhánh, lọc *Tất cả / Tại bàn / Mang về* (gửi `type` cho Backend), tìm theo mã đơn hoặc bàn trong các đơn đã tải, phân trang 30 đơn + *Tải thêm đơn cũ hơn* (`offset`). Chi tiết: món, tạm tính/giảm giá/thành tiền, đối soát (`settlement`), nhân viên, và **giao dịch của đơn** (`GET /payments/transactions/?orderId`; đọc lỗi thì đơn vẫn hiện). Đơn tại bàn nói rõ thanh toán nằm ở hóa đơn phiên.
- **Ca thu ngân** (`DesktopShiftsController`, dùng `MainCashierShiftRepository`): lịch sử ca (lọc đang mở/đã kết, tối đa 100) và chi tiết một ca: tiền đầu ca, đã thu, dự kiến, kiểm đếm, chênh lệch, giao dịch trong ca (bill phiên bàn / đơn hàng, phục hồi đối soát). Mở/kết ca vẫn ở Trang chủ.
- **Thông báo** (`DesktopNotificationsController`): 30 thông báo mới nhất của Backend (`GET /customers/staff/notifications`), chọn để xem đầy đủ. Backend chưa có "đã đọc" nên không có nút đánh dấu.
- **Thanh mục** của Cashier (Trang chủ, Bàn, Gọi món, Mang về, Hóa đơn, Ca thu ngân, Thông báo) giờ **một dòng, cuộn ngang**, không xuống dòng: xuống dòng ở cửa sổ hẹp ăn chiều cao và làm tràn khung gọi món ở 640×480 chữ 1.6× (bắt được bằng ma trận cửa sổ). Gọi món để ngay sau Bàn để mục hay dùng luôn ở bên trái.
- **Sửa khi làm**: danh sách đơn của Backend (`OrderSummary`) **không có ghi chú và không có mã phiên**. Mục Mang về trước đó đọc tên khách từ danh sách nên hiện "Khách lẻ" sai; nay đọc tên từ từng đơn một lần (5 đơn một lượt) và nhớ lại. Fake trong test đã bỏ `note` và `tableSessionId` khỏi danh sách để khớp Backend thật.
- **Không làm**: *Cá nhân / đổi mật khẩu*. Bản Mobile cũng **không có** đổi mật khẩu (chỉ ghi "Vui lòng liên hệ quản lý"), nên đây là tính năng mới cần quyết định riêng (hợp đồng `auth/change-password`, thu hồi phiên). Tên, chi nhánh và nút đăng xuất đã có ở thanh bên.
- **Test**: `desktop_history_test.dart` (19), `desktop_shifts_notifications_test.dart` (20): danh sách, lọc, tìm, phân trang, lỗi, chi tiết, giao dịch lỗi không che đơn/ca, 5 cỡ cửa sổ × chữ 1.0/1.6, đổi cỡ cửa sổ. Đột biến làm test đỏ: bỏ lọc loại đơn, bỏ offset, tắt phân trang, bỏ lọc trạng thái ca, giao dịch ca lỗi che cả ca. Chưa thử trên Backend thật.

## 20. Thư mục `windows/` (runner) bị mất file: cách khôi phục và danh sách phải commit

- **Hiện tượng (đã gặp 3 lần)**: các file runner dạng mẫu của Flutter (`flutter_window.*`, `win32_window.*`, `utils.*`, `resource.h`, `runner.exe.manifest`, `resources/app_icon.ico`, `runner/CMakeLists.txt`, `flutter/CMakeLists.txt`, `windows/.gitignore`) biến mất khỏi worktree, chỉ còn `windows/CMakeLists.txt`, `runner/main.cpp`, `runner/Runner.rc` và `flutter/generated_plugin*`. Lần gần nhất: thư mục bị đổi lúc 09:00:39 ngày 03/12/2026 (giờ máy). **Chưa rõ nguyên nhân** (không phải `.gitignore`: các file này không bị bỏ qua; không thấy `git stash` còn lại; nhật ký chỉ có một `reset: moving to HEAD`). Vì `windows/` chưa được commit (untracked) nên mọi thao tác dọn thư mục chưa theo dõi đều có thể xóa chúng. **Cách chắc chắn nhất là commit `windows/`.**
- **Khôi phục**: sao lưu `runner/main.cpp`, `runner/Runner.rc`, `windows/CMakeLists.txt` và `.metadata`; chạy `flutter create --platforms=windows --project-name aicos_mobile --org com.example --no-pub .`; so lại ba file đã sao lưu (đã kiểm tra: **không đổi**); chép lại `.metadata` (bản có 3 dòng `windows`); chạy `git checkout -- linux macos` (bốn file đăng ký plugin của linux/macos bị đổi sau mỗi `pub get/analyze/test/build`).
- **Đã làm ngày 03/12/2026**: tạo lại đủ; `windows/` hiện có **18 file** (không tính `flutter/ephemeral`): `.gitignore`, `CMakeLists.txt`, `flutter/{CMakeLists.txt, generated_plugin_registrant.cc, generated_plugin_registrant.h, generated_plugins.cmake}`, `runner/{CMakeLists.txt, Runner.rc, flutter_window.cpp, flutter_window.h, main.cpp, resource.h, runner.exe.manifest, utils.cpp, utils.h, win32_window.cpp, win32_window.h, resources/app_icon.ico}`. Bản sao lưu ngoài worktree: `%LOCALAPPDATA%\AICOS\private-backups\windows-runner-20261203` (18 file + `dot-metadata`).
- **Build lại sau khi khôi phục**: `scripts/Build-WindowsBundle.ps1 -Gateway http://127.0.0.1:8081 -EnablePayments -OutDir dist\verify-runner` PASS (31,3 MB, cửa sổ "AICOS Quầy" mở và sống 6 giây từ bản sao tạm với môi trường tối thiểu); `flutter analyze` sạch; `flutter test --dart-define=AICOS_MAIN_API=false` 1766 đạt, 10 bỏ qua, 0 lỗi.
- **Danh sách phải có khi commit nhánh `feature/windows-cashier-barista`** (xem thêm mục 10 "Lưu ý trước khi commit"): `windows/` đủ 18 file ở trên; `.metadata` (+3 dòng windows); `.gitignore` (+`/dist/`); `lib/config/main_backend_config.dart`; `lib/desktop/`, `lib/widgets/desktop/`, `lib/main_desktop.dart`; `scripts/Build-WindowsBundle.ps1`; `test/desktop/`; `docs/`. **Không commit** `dist/`, `build/`, `windows/flutter/ephemeral`, và bốn file đăng ký plugin của `linux/`, `macos/`.

## 21. Hủy bớt món (giữ đơn) và giảm giá phiên

- **Hủy bớt món**: trong hộp thoại *Hủy đơn* có nút *Hủy bớt món (giữ lại đơn)*, mở hộp thoại dùng `MainOrderLineCancellationRepository` của Mobile (`GET/POST /orders/{id}/line-cancellation`, tiếp tục bằng `/cancellation/{op}/retry`). Mỗi dòng có nút +/− chọn số ly hủy (0..số ly còn); lý do 5–250 ký tự; xác nhận; gửi `expectedSessionId`, `expectedFingerprint`, lý do và `lines[{itemId, quantity}]` với Idempotency-Key. Hủy hết tất cả ly bị chặn ở màn hình ("dùng Hủy cả đơn"). Backend quyết định có hủy được không (Bar chưa nhận). Mất phản hồi, đóng hộp thoại khi chưa có phản hồi, khởi động lại: cùng quy tắc với mục 18 (chỉ kiểm tra/tiếp tục yêu cầu cũ, không tạo yêu cầu mới, không sổ khôi phục riêng).
- **Giảm giá phiên**: nút *Giảm giá* ở chân chi tiết bàn (khi bill chưa trả) mở hộp thoại dùng `MainSessionDiscountRepository` và **chính form của điện thoại** (`SessionDiscountForm`: số tiền hoặc phần trăm, chọn nhanh mức giảm và lý do, gỡ giảm giá = mức 0): `GET/PUT /orders/qr/sessions/{id}/manual-discount` với `expectedFingerprint` + `expectedRevision` + chế độ + giá trị + lý do + Idempotency-Key. Số tiền hiện luôn là số Backend đọc lại; Backend từ chối (có khuyến mãi, chờ chuyển bàn, đã khóa/đã trả) thì hiện lý do và không có form. Mất phản hồi: *Xác minh yêu cầu cũ* gửi lại cùng key + body (một revision). Đóng khi form chưa lưu hoặc yêu cầu chưa có phản hồi đều hỏi lại.
- **Test**: `desktop_lines_test.dart` (18) và `desktop_discount_test.dart` (21): yêu cầu đúng body + key, bớt một ly và đơn giữ lại một ly, chặn hủy hết/không chọn/lý do ngắn, bỏ xác nhận, mất phản hồi, không tới Backend, 409, đóng khi dang dở, Backend từ chối giảm giá, bill đã trả không có nút, gỡ giảm giá, 5 cỡ cửa sổ × chữ 1.0/1.6. Đột biến làm test đỏ: bỏ xác nhận (cả hai), cho hủy hết ly, cho không chọn ly, đóng không hỏi khi dang dở (cả hai), không hiện nút xác minh. Hai test cũ phải cuộn vì chân ghim có thêm nút *Giảm giá*.
- **Còn thiếu ở chi tiết bàn**: tách bill, chuyển bàn và lịch sử chuyển, phục vụ từng ly, lịch sử thanh toán của phiên. Chưa thử trên Backend thật (hủy bớt món và giảm giá mới được kiểm bằng API giả).

### 21.1 Bố cục lại chi tiết bàn (03-04/12/2026, theo góp ý của chủ dự án)

- Chân ghim cũ (5-6 nút xếp dọc, chiếm nửa khung) được thay bằng bố cục theo thứ tự làm việc của thu ngân: **tiêu đề cố định** (bàn, khu, giờ mở, còn phải thu, "khách xin tính tiền") → **thanh thao tác cố định** (hàng thu tiền: *Thu tiền mặt*, *Chuyển khoản*, *Tạo QR payOS*; hàng nút gọn: *Gọi món/Gọi thêm*, *Giảm giá*, *Tạm tính/Hóa đơn K80*, *Kết thúc phiên*) → **vùng cuộn**: bill, thanh toán, đơn của phiên. Cột chi tiết rộng hơn (480 px khi rộng, 400 px khi vừa).
- Cửa sổ thấp (dưới 560 px, hoặc chữ lớn): tiêu đề, thanh thao tác và nội dung **cuộn chung** một khối (xây hết một lần), để thanh thao tác không bao giờ ép bill ra khỏi khung. Nhãn nút K80 ngắn lại ("Tạm tính K80", "Hóa đơn K80"); test cũ được cập nhật theo.
- Hộp thoại giảm giá rộng hơn (520 px). Khi Backend khóa giảm giá (đã thu, có QR chờ, có khuyến mãi…) hộp thoại hiện lý do của Backend **và** cách mở lại ("hủy QR đang chờ rồi giảm giá"), vì khi bị khóa sẽ không có form chọn mức giảm.

## 22. Giao diện theo mẫu thiết kế của chủ dự án (giai đoạn 1-2)

Mẫu: ảnh chủ dự án gửi 04/12/2026 (thanh bên nâu, lời chào, 4 thẻ số liệu, thao tác nhanh, bảng đơn cần xử lý, biểu đồ theo giờ, hoạt động gần đây).

- **Giai đoạn 1 — khung**: thanh bên nâu đậm (`DesktopColors` ở `lib/desktop/desktop_style.dart`) có thương hiệu, chi nhánh, các không gian làm việc theo quyền (Thu ngân/Pha chế, vẫn có khóa `desktop-nav-*`), **các mục của Cashier làm mục thanh bên** (Trang chủ, Bán hàng, Gọi món, Đơn mang về, Hóa đơn, Ca thu ngân, Thông báo; giữ khóa `cashier-tab-*`; Gọi món và Thông báo có số), thẻ người dùng và Đăng xuất ở chân. **Tiêu đề** mỗi mục: "Xin chào, <tên>!", vai trò · mã ca · tên mục, chip *Đang mở ca / Chưa mở ca* (lấy từ Backend), chip kết nối trực tiếp, nút tải lại, **chuông thông báo** kèm số thông báo chưa đọc. Cửa sổ hẹp (dưới 960 px) giữ các mục dạng chip cuộn ngang phía trên nội dung (thanh bên thành ngăn kéo như trước).
- **Giai đoạn 2 — Trang chủ**: 4 thẻ (*Tiền mặt đã thu*, *Thanh toán QR*, **Tổng thu đã xác nhận** + "Không phải doanh thu thuần", *Giao dịch hôm nay*) từ báo cáo thu của Backend; *Thao tác nhanh* (tạo đơn tại bàn, đơn mang về, tra cứu hóa đơn, quản lý ca); bảng **Đơn hàng cần xử lý** (đơn chưa xong, lọc *Tất cả / Đang pha chế / Chờ phục vụ / Chờ thanh toán* kèm số, bấm một dòng để mở đơn ở mục Hóa đơn); **biểu đồ khoản thu theo giờ** (tiền mặt / QR-khác, từ tối đa 100 giao dịch gần nhất); hoạt động gần đây; bill chờ; khung ca (mở/kết ca) đứng đầu cột trái vì là việc phải làm trước khi nhận tiền mặt.
- **Khác với mẫu, có chủ đích**: nhãn "Tổng thu đã xác nhận" thay "Tổng doanh thu" (Backend ghi rõ khoản thu không phải doanh thu thuần); bỏ "so với cùng kỳ" (Backend không cho so sánh; có thể đọc thêm ngày trước nếu cần); bỏ "Quét QR tại bàn" (Windows không quét QR bàn) và "Ca sáng 08:00–16:00" (lịch ca ở Workforce, đang tắt: hiện mã ca thật); "Hoạt động gần đây" chỉ có sự kiện Backend ghi (thu tiền, kết ca, chuyển bàn).
- **Chưa làm (giai đoạn 3)**: mục *Báo cáo* (thu theo khoảng ngày), *Lịch sử giao dịch*, *Cài đặt* (tài khoản, kết nối, máy in), gộp *Bán hàng* với *Gọi món*; đổi nhãn nhóm "Hóa đơn" / "Đơn hàng".
- **Test**: `desktop_frame_test.dart` (khung, thanh bên/chip, chào, chip ca, chuông, đổi cỡ cửa sổ giữa thanh bên và chip, 5 cỡ × chữ 1.0/1.6) và `desktop_home_test.dart` (4 thẻ và nhãn, lỗi báo cáo, biểu đồ theo giờ và rỗng, bảng đơn: đếm theo bộ lọc, đơn đã xong/đã giao, mở đơn, rỗng, lỗi đọc; thao tác nhanh; 5 cỡ × chữ 1.0/1.6). Đột biến làm test đỏ: tính đơn đã xong là đang xử lý, bộ lọc *Chờ phục vụ* bỏ qua đơn đã giao, gọi tổng thu là doanh thu. Test cũ phải sửa: chip ca xuất hiện hai lần, nút tab nằm ở thanh bên, cuộn trước khi bấm.

## 23. Trang Bán hàng theo mẫu của chủ dự án

Mẫu: ảnh "Bán hàng" chủ dự án gửi 04/12/2026. Mục *Bàn* đổi tên **Sơ đồ bàn** (bản đồ bàn + chi tiết bàn + thanh toán), mục *Gọi món* đổi tên **Bán hàng**.

- **Thanh bàn/phiên**: ô chọn **Bàn** (chỉ bàn nhận được đơn; bàn đang có khách ghi "đang có khách"; đổi bàn khi giỏ có món thì hỏi), chip trạng thái (*Phiên đang mở* / *Bàn trống: sẽ mở phiên mới* / *Mang về* / *Chưa chọn bàn*), **số phiên, giờ mở, thời gian đã qua**, và ba ô cách bắt đầu: *Tạo đơn mới* (bàn trống), *Gọi thêm món* (phiên đang mở), *Đơn mang về* — hai ô đầu theo bàn đã chọn, ô thứ ba là lựa chọn. Tiêu đề "Bán hàng" kèm ghi chú "thanh toán thực hiện ở Sơ đồ bàn".
- **Menu**: lưới ô sản phẩm có vùng ảnh (ảnh của Backend khi có `imageUrl`, nếu không thì biểu tượng món), tên, giá, nút +; số cột theo bề rộng.
- **Đơn hàng của phiên bàn**: tiêu đề + "Bàn S01 · Phiên #…"; giỏ chưa gửi với ảnh, tùy chọn, ghi chú, +/−, giá, xóa; **đơn đã gửi trong phiên** (chọn đơn, các món, **tiến trình**: Đã gửi Barista → Đang pha chế → Đã hoàn tất → Đã phục vụ, hoặc nhãn *Đã hủy*); tạm tính, **Tổng giỏ**; nút **Gửi Barista**, **Xóa giỏ**, **In phiếu tạm tính** (xem trước K80, chỉ khi bàn có phiên và bill), **Quay lại sơ đồ bàn**.
- **Bổ sung theo góp ý "thanh trạng thái chưa đầy đủ"** (23.1): ô chọn đơn **"Đơn #mã"** nằm ở đầu panel (xuống dưới tiêu đề khi chật); thanh tiến trình 4 bước có **đường nối** tô tới bước đã đạt, biểu tượng và **giờ** từng bước lấy từ Backend (gửi = giờ tạo, hoàn tất = `readyAtUtc`, phục vụ = `deliveredAtUtc`; Backend không có giờ bắt đầu pha nên bước "Đang pha chế" không ghi giờ); mỗi dòng giỏ có nút **sửa tùy chọn** (bút chì, dùng lại bảng tùy chọn của Mobile); khối **Tạm tính / Giảm giá (có nút mở hộp giảm giá) / Tổng sau giảm giá** của cả phiên đọc từ bill. Mã nằm ở `sent_order_card.dart` (đơn + thanh tiến trình), `session_totals_card.dart` (tổng phiên), `order_cart_panel.dart` (khung và giỏ). Khi panel thấp (dưới `560 × cỡ chữ` px) phần đầu cuộn cùng nội dung thay vì ghim, nên không đẩy chân panel ra khỏi màn hình.
- **Khác với mẫu, có chủ đích**: không có *Lưu đơn* (Backend không có đơn nháp; giỏ chưa gửi nằm trong ứng dụng), không có ô *mã giảm giá* (giảm giá phiên làm ở Sơ đồ bàn → *Giảm giá* sau khi có bill), không sửa/xóa dòng của đơn **đã gửi** ở trang này (hủy/hủy bớt ở chi tiết bàn). Không có ảnh món nếu Backend không trả `imageUrl`.
- **Responsive**: từ 960 px có tiêu đề + thanh bàn; **thấp hoặc chữ lớn** (vùng dưới `600 × cỡ chữ` px) thì ẩn tiêu đề, thanh bàn gọn (chỉ ô bàn, chip và nút mang về); **rất thấp** thì phần đơn bỏ tiêu đề, chân chỉ còn một hàng (tổng, xóa, gửi) và nút in/quay lại xuống cuối danh sách cuộn; dưới 260 px chiều cao vùng nội dung cuộn. Cửa sổ hẹp (dưới 960 px) giữ Menu/Giỏ dạng tab như trước. Kiểm bằng ma trận 5 cỡ × chữ 1.0/1.6: nút gửi luôn nằm trong cửa sổ.
- **Test**: `desktop_sales_test.dart` (21: tiêu đề, thanh bàn, bàn trống/có khách, bàn không nhận đơn, mang về, đổi bàn có hỏi, đơn đã gửi và 4 bước, đơn hủy, in phiếu/quay lại, ô sản phẩm, ma trận cỡ). Test cũ được cập nhật theo tiêu đề mới ("Đơn hàng của phiên bàn" + dòng phụ "Bàn S03 · Phiên …") và cuộn tới nút trước khi bấm. Đột biến làm test đỏ: đơn "Ready" tính là đang pha, in phiếu khi chưa có bill.
- **Còn lại của mẫu**: *Báo cáo*, *Lịch sử giao dịch*, *Cài đặt*, phân biệt *Đơn hàng* với *Hóa đơn* (mục 22).

## 24. Mục Báo cáo (khoản thu theo khoảng ngày)

Mục mới **Báo cáo** trong thanh bên, giữa *Ca thu ngân* và *Thông báo*. Chỉ đọc, dùng đúng API và kiểm tra dữ liệu của Mobile (`GET /api/v1/reporting/collections`, `CashierCollections`); không có API mới, không ghi gì.

- **Khoảng ngày**: bốn khoảng làm sẵn (*Hôm nay*, *7 ngày*, *30 ngày*, *Tháng này*) và nút chọn ngày (cùng hộp chọn của Mobile). Tối đa **93 ngày** (cả hai đầu); chọn quá thì hiện thông báo đỏ và **không** gửi yêu cầu. Ngày tính theo giờ Việt Nam (UTC+7), không theo múi giờ máy.
- **Số tổng** (của cả khoảng, do Backend tính): *Tổng thu đã xác nhận*, *Tiền mặt*, *QR*, *Khác* (chỉ khi lớn hơn 0), *Số giao dịch*. Gọi là "thu đã xác nhận" vì Backend ghi rõ chỉ số này **không phải doanh thu thuần** (`CONFIRMED_COLLECTIONS_NOT_NET_SALES`).
- **Phương thức** (*Tất cả / Tiền mặt / QR / Khác*): lọc **biểu đồ và danh sách**, không đổi các số tổng. Nhóm *QR* gồm QR, VietQR, Mock, giống cách Mobile chia tổng.
- **Biểu đồ**: một khoảng một ngày vẽ theo giờ, dài hơn vẽ theo ngày (chỉ ngày có thu; cột cao theo ngày cao nhất).
- **Giao dịch đã xác nhận**: mới nhất trước, có giờ, mã tham chiếu rút gọn, phương thức, số tiền.
- **Giới hạn của Backend**: chỉ trả 100 giao dịch gần nhất. Khi khoảng có nhiều hơn, biểu đồ và danh sách được ghi rõ *chỉ tính 100 giao dịch gần nhất*; các số tổng vẫn là của cả khoảng.
- **Lỗi**: Backend chưa bật báo cáo (404/503), không đủ quyền (403), dữ liệu không khớp phạm vi (không hiển thị), hết phiên đăng nhập; có nút *Thử lại*. Làm mới nền thất bại thì giữ báo cáo đang xem.
- **Mã**: `desktop_reports_controller.dart` (khoảng ngày, bộ lọc, các cột; không phụ thuộc giao diện), `cashier_reports_view.dart` (màn hình). Các khóa kiểm thử: `report-total`, `report-bar-<giờ|ngày>`, `report-row-<mã>`, `report-partial`, `report-range-message`.
- **Test**: `desktop_reports_test.dart` (29): giới hạn 93 ngày, khoảng làm sẵn, lọc phương thức, cột theo giờ/ngày, báo cáo một phần, lỗi, câu trả lời cũ đến muộn, 10 cỡ cửa sổ × chữ. Đột biến làm test đỏ: sai giới hạn 93, QR bị tính vào "Khác", giờ tính theo UTC, danh sách đảo thứ tự, không đánh dấu một phần, câu trả lời cũ ghi đè, "7 ngày" thành 8.
- **Chưa làm / chưa kiểm**: chưa thử trên Backend thật; chưa có xuất file hay in báo cáo; *Lịch sử giao dịch* và *Cài đặt* của mẫu chưa làm.

## 25. Mục Lịch sử giao dịch

Mục mới **Lịch sử giao dịch** trong thanh bên, ngay sau *Báo cáo*. Chỉ đọc, **cùng dữ liệu và cùng khoảng ngày với Báo cáo** (`GET /api/v1/reporting/collections`): chọn khoảng ở mục nào thì mục kia cũng đổi theo, nên hai mục không bao giờ lệch nhau.

- **Danh sách**: từng giao dịch đã xác nhận, mới nhất trước, **gom theo ngày Việt Nam** (UTC+7; 23:30 và 00:30 là hai ngày khác nhau) với thứ/ngày, số giao dịch và tổng của ngày. Mỗi dòng: giờ, mã tham chiếu rút gọn, phương thức, số tiền.
- **Tìm kiếm**: theo **mã tham chiếu** (không phân biệt hoa thường) hoặc **số tiền** ("50000", "50.000", "50.000đ" đều tìm ra 50.000đ). Số tiền chỉ được tìm khi nội dung gõ trông như số tiền, để "REF-2" không khớp mọi số tiền có chữ số 2. Cùng bộ lọc phương thức (*Tất cả / Tiền mặt / QR / Khác*) và nút chọn khoảng ngày như Báo cáo (tối đa 93 ngày).
- **Chi tiết**: bấm một dòng để xem số tiền, phương thức, thời gian, trạng thái, mã tham chiếu đầy đủ (chọn được) và mã sự kiện, có nút **Sao chép mã tham chiếu**. Cửa sổ rộng (từ 1280 px) chi tiết nằm bên phải 420 px, vừa (960–1279) 340 px; cửa sổ hẹp thì chi tiết thay danh sách và có nút *Danh sách giao dịch* để quay lại. Giao dịch đang mở tự đóng khi bị lọc mất hoặc khi đổi khoảng ngày.
- **Giới hạn của Backend (nói rõ cho thu ngân)**: chỉ có API khoản thu theo khoảng, **không có tìm kiếm giao dịch toàn chi nhánh**, và mỗi khoảng chỉ trả 100 giao dịch gần nhất. Khi nhiều hơn, thanh thông báo *tx-partial* ghi số giao dịch thật và có nút **Chỉ hôm nay** (chỉ hiện khi đang xem nhiều hơn một ngày). Muốn thấy đủ thì chọn khoảng ngắn hơn. Vì vậy tìm kiếm chỉ tìm trong các giao dịch đang tải. Giao dịch này **chưa liên kết được sang hóa đơn/đơn** (Backend không trả mã hóa đơn trong khoản thu).
- **Mã**: `desktop_reports_controller.dart` (thêm `search`, `selectedId`, `searchedRows`, `selected`, `groupedByDay`; dùng chung với Báo cáo), `cashier_transactions_view.dart` (màn hình), `report_filters.dart` (bộ lọc dùng chung, tách khỏi Báo cáo). Khóa kiểm thử: `tx-search`, `tx-row-<mã>`, `tx-day-<yyyymmdd>`, `tx-summary`, `tx-detail`, `tx-copy`, `tx-back`, `tx-partial`.
- **Test**: `desktop_transactions_test.dart` (25): tìm theo mã/số tiền (kể cả "REF-2" không khớp số tiền), gom ngày qua ranh giới 23:30/00:30, giao dịch đang mở bị đóng khi lọc/đổi khoảng, danh sách + chi tiết + sao chép (bắt clipboard), cửa sổ hẹp có nút quay lại, dùng chung khoảng với Báo cáo, báo cáo một phần với nút *Chỉ hôm nay* (và không hiện khi chỉ một ngày), rỗng, lỗi Backend, 10 cỡ cửa sổ × chữ 1.0/1.6. Đột biến làm test đỏ: tìm số tiền không có điều kiện, ngày tính theo UTC, chi tiết bỏ qua bộ lọc, nút *Chỉ hôm nay* luôn hiện, nút đó đổi thành 7 ngày, nút xóa tìm kiếm không xóa. Một lỗi tìm thấy khi viết test: dòng giao dịch tràn ngang ở 1024×768 chữ 1.6 → mã tham chiếu và phương thức nay xuống dòng khi chật.
- **Chưa làm / chưa kiểm**: chưa thử trên Backend thật; không xuất file; *Cài đặt* của mẫu chưa làm.

## 26. Sơ đồ bàn theo mẫu (bản đồ, chi tiết 3 tab, nút Thanh toán ▾)

Làm theo mô tả bằng chữ của chủ dự án (ảnh mockup không đính kèm được cùng yêu cầu nên chưa đối chiếu từng điểm với ảnh). Không đổi Backend, DB hay `aicos-main`; mọi dữ liệu mới là trường tùy chọn đọc thêm từ API sẵn có.

- **Header**: tiêu đề *Sơ đồ bàn*, tên chi nhánh, 3 thẻ: *Bàn đang mở* (bàn có khách / bàn nhận đơn), *Giao dịch hôm nay* và *Thu đã xác nhận* (từ báo cáo khoản thu hôm nay của Backend, ghi rõ *không phải doanh thu thuần*; lỗi thì hiện "—"). Chip ca, chip kết nối trực tiếp, nút tải lại và chuông vẫn ở thanh tiêu đề chung. Cửa sổ thấp (dưới `700 × cỡ chữ` px) thu 3 thẻ thành một dòng gọn để bàn không bị đẩy xuống dưới màn hình.
- **Bản đồ bàn (trái)**: tab theo từng khu vực (`c.areas`), chú thích 5 màu *Trống / Có khách / Chưa thanh toán / Đã thanh toán / Ngừng phục vụ*, nút chuyển *Sơ đồ / Lưới*. Khu có tọa độ (`positionX/positionY` của bàn, `facilities` của khu — đọc tùy chọn, mục thiếu hoặc không đủ kích thước bị bỏ chứ không đoán) được vẽ thành mặt bằng 2D: mỗi ô tối thiểu 64 px, đủ rộng thì lấp đầy chiều ngang, hẹp thì cuộn ngang; chữ trong bàn co lại (`FittedBox`) nên không bị cắt. **Không bao giờ ẩn bàn**: bàn chưa có tọa độ hoặc trùng ô với bàn khác nằm ở mục *Bàn chưa đặt vị trí* dưới mặt bằng; khu không có bàn nào được đặt thì tự hiện dạng lưới kèm ghi chú. Giữ khóa `cashier-table-<mã>` và dấu *Xin bill* (chip ở dạng lưới, huy hiệu biên lai ở mặt bằng).
- **Trạng thái bàn** (`DesktopCashierController.stateOf`): *Ngừng phục vụ* theo trạng thái bàn; *Trống* khi không có phiên; *Chưa thanh toán* khi phiên còn `due > 0`; *Đã thanh toán* khi bill của phiên đã được đọc là đã thanh toán trong lần chạy này; còn lại *Có khách*. Danh sách phiên của Backend không cho biết đã thanh toán hay chưa, nên một bàn đã trả tiền nhưng chưa được mở xem trong lần chạy này vẫn hiện *Có khách*.
- **Chi tiết bàn (phải)**: tiêu đề bàn + chip trạng thái + khu · số chỗ, giờ mở, **thời gian đã dùng**, còn phải thu; 3 tab *Tổng quan / Chi tiết đơn / Lịch sử thao tác* (chỉ khi bàn có phiên). *Tổng quan*: thẻ từng dòng bill (biểu tượng ly vì bill không có ảnh, tùy chọn, ghi chú, số lượng, trạng thái của đơn chứa dòng đó), cờ của bill (chờ QR, cần đối soát, giảm giá chờ duyệt, đang xác minh hủy đơn), trạng thái thanh toán (`BillPaymentStatus`), khối tổng Bill (tạm tính, giảm giá, thuế, phí, tổng cộng, còn phải thu) và hộp ghi chú quy tắc thanh toán/đóng phiên (kèm lý do Backend chưa cho đóng phiên). Hộp tổng và hộp ghi chú nằm cạnh nhau khi panel đủ rộng (`440 × cỡ chữ` px), nếu không thì xếp dọc. *Chi tiết đơn*: danh sách đơn của phiên với Hủy đơn/Giao món như cũ. *Lịch sử thao tác* (`table_activity.dart`): chỉ gồm bước Backend ghi giờ (mở phiên, khách xin tính tiền, gửi đơn, hoàn tất, giao món, thanh toán), mới nhất trước; giảm giá và hủy đơn không có giờ nên không liệt kê, không bịa log.
- **Cụm nút**: *Tạo đơn / Gọi thêm món*, *Giảm giá*, **Thanh toán ▾** (menu Tiền mặt · số tiền / QR payOS (chỉ khi Backend có kênh QR) / Chuyển khoản), *Xem chi tiết Bill* (hộp thoại chỉ đọc), *In tạm tính K80*, *In hóa đơn K80*, *Đóng phiên* (bật khi bill đã thanh toán **và** Backend cho phép). Ba cách thu giữ nguyên toàn bộ luồng cũ (kiểm ca, xác nhận "đã nhận", nhật ký khôi phục, vân tay bill, cờ `AICOS_DESKTOP_PAYMENTS`); chỉ đổi cách tới chúng: khóa `cashier-collect-cash/-transfer/cashier-create-qr` nay là mục của menu `cashier-pay-menu`. Nút in tạm tính tắt khi đã thanh toán, nút in hóa đơn chỉ bật khi đã thanh toán (khóa `cashier-receipt` / `cashier-invoice`). Các nút nằm trong `Wrap`.
- **Responsive**: từ 1280 px bản đồ + chi tiết 480 px; 960–1279 px chi tiết 380 px; dưới 960 px một khung với nút quay lại. Cao dưới `560 × cỡ chữ` px thì phần đầu, tab, nút và nội dung cuộn chung một khối. Khu vực đang xem, kiểu bản đồ (sơ đồ/lưới), bàn đang chọn và tab con nằm trong controller nên đổi cỡ cửa sổ không mất; chọn bàn khác thì tab về *Tổng quan*, chọn bàn từ nơi khác (trang chủ, thông báo, gọi món) thì bản đồ chuyển sang khu của bàn đó.
- **Mã**: `table_state.dart`, `table_floor_plan.dart`, `table_activity.dart` (không phụ thuộc giao diện); `tables_header.dart`, `table_map_panel.dart`, `table_floor_plan_view.dart`, `table_tile.dart`, `table_detail_panel.dart`, `table_overview_tab.dart`, `table_history_tab.dart`, `table_action_bar.dart`, `bill_summary.dart`, `table_state_style.dart`, `bar_buttons_theme.dart`; `cashier_tables_view.dart` chỉ còn chia bố cục. Model: `MainDiningTable.positionX/Y`, `MainAreaFacility`, `MainTableArea.facilities`, `MainTableSession.billRequestedAt`, `SessionBillPayment.methodLabel` (đều tùy chọn, phía điện thoại không đổi hành vi).
- **Test**: `desktop_tables_test.dart` (73 test cùng các test cũ): mặt bằng (cắt phần lưới dùng, mở rộng theo tiện ích, bàn trùng ô/không tọa độ/tọa độ sai, khu không có tọa độ, Backend cũ), lịch sử, `usageLabel`, header, chú thích, trạng thái từng bàn, tab khu vực, mặt bằng + huy hiệu Xin bill, chuyển lưới, chi tiết 3 tab, cụm nút (chưa/đã thanh toán, menu thanh toán, không có QR, bản không bật thanh toán, đóng phiên), hộp thoại bill, đổi cỡ cửa sổ giữ khu/bàn/tab, và ma trận **5 cỡ × chữ 1.0/1.3/1.6** (không tràn, nút Thanh toán với tới được và menu mở được). Test cũ được sửa theo giao diện mới: bấm bàn kèm cuộn tới bàn (`tapTable`), mục thanh toán mở menu trước (`openPayMenu`), danh sách đơn nằm ở tab *Chi tiết đơn* (`showDetailTab`), nhãn *In tạm tính/hóa đơn K80*, nút *Đóng phiên* luôn có nhưng tắt khi chưa thanh toán. Đột biến làm test đỏ: bàn trùng ô bị ẩn, `due >= 0` tính là chưa thanh toán, lịch sử đảo thứ tự, đóng phiên không cần bill đã trả, tab không về Tổng quan khi đổi bàn, ghi nhớ đã thanh toán đảo. **Một đột biến sống sót**: đếm cả bàn ngừng phục vụ đang có khách vào *Bàn đang mở* (fake không có bàn như vậy).
- **Sửa kèm theo**: báo cáo khoản thu lấy ngày hôm nay theo đồng hồ của controller thay vì đồng hồ máy, nên test không còn đỏ khi chạy sát nửa đêm.
- **Chưa làm / chưa kiểm**: chưa thử trên Backend thật (đặc biệt: API sơ đồ nhân viên có trả `positionX/Y` và `facilities` hay không — nếu không thì mọi khu hiện dạng lưới như trước); chưa so với ảnh mockup; chưa kiểm bằng mắt trên màn hình thật.

## 27. Cài đặt (2026-12-05)

- **Mục đích**: một mục *Cài đặt* ở thanh bên (dạng chip khi cửa sổ hẹp) cho thu ngân xem: ai đang đăng nhập, ứng dụng nối tới đâu, máy in, thu tiền, bản phiên bản. **Không gọi Backend**, không đổi gì; mở mục này không tạo request nào (test kiểm `api.reads` và `api.writes`).
- **Nội dung**: *Tài khoản* (họ tên, vai trò, chi nhánh, màn làm việc, nút Đăng xuất dùng lại hộp xác nhận của khung chính; không có đổi mật khẩu vì bản điện thoại cũng chưa có); *Kết nối* (chế độ máy chủ thật, địa chỉ cổng API, mã đơn vị, trạng thái kết nối trực tiếp, giờ lần tải gần nhất, cảnh báo nếu lần đó lỗi); *Máy in và thu tiền* (máy in K80 — mặc định "Chưa có máy in" và nói rõ chỉ có bản xem trước; khi có máy in thì nhắc rằng lệnh in không chứng minh giấy đã ra; cờ thu tiền bật/tắt; số yêu cầu chờ xác minh của chính người đăng nhập); *Ứng dụng* (tên, phiên bản). Không có token, mật khẩu hay khóa nào trên màn hình (test kiểm).
- **Mã**: `desktop_settings_info.dart` (phiên bản, nhãn địa chỉ máy chủ; lỗi cấu hình URL thì báo "Chưa cấu hình URL API Gateway", không đoán), `cashier_settings_view.dart`, `settings_card.dart`; `CashierSection.settings` có biểu tượng trong `desktop_style.dart`; `CashierMainBoard` nhận `info` và `onSignOut` từ `desktop_shell.dart`. Phiên bản là hằng `DesktopSettingsInfo.appVersion` vì app chưa có plugin đọc phiên bản; một test so nó với `version:` trong `pubspec.yaml` nên quên cập nhật sẽ đỏ.
- **Responsive**: từ ~760 px (nhân theo cỡ chữ) hai cột thẻ, hẹp hơn một cột; giá trị tự xuống dòng, cả trang cuộn.
- **Test**: `desktop_settings_test.dart` (40 test): phiên bản = pubspec, nhãn máy chủ, mục mở không gọi Backend, tài khoản, chế độ, không lộ bí mật, kết nối (không dùng / trực tiếp / giờ lần đọc), máy in (không có / có), thu tiền bật/tắt, yêu cầu chờ (không có / chỉ đếm của người này), đăng xuất (ở lại / xác nhận), ma trận **5 cỡ × chữ 1.0/1.3/1.6**, thẻ không rộng hơn cửa sổ, đổi cỡ cửa sổ giữ mục. Đột biến làm test đỏ: trạng thái kết nối cố định, cờ thu tiền đảo, đếm cả yêu cầu của người khác, máy in luôn "chưa có", phiên bản lệch pubspec, nút đăng xuất vô hiệu, giờ tải luôn "Chưa có". **Một đột biến tương đương**: thẻ rộng 900 px — `Wrap` tự cắt về bề rộng cửa sổ nên không có gì tràn.
- **Chưa làm / chưa kiểm**: chưa kiểm bằng mắt trên máy thật; chưa có máy in thật nên mục máy in chỉ phản ánh "chưa có adapter".

## 28. Sơ đồ bàn: làm lại theo mockup (2026-12-05)

- **Vì sao**: bản ở mục 26 làm theo mô tả bằng chữ nên lệch nhiều so với ảnh mockup. Lần này đã có ảnh `8.webp` và đối chiếu bằng ảnh chụp màn hình dựng từ test (nạp font Be Vietnam Pro và Material Icons) ở 1366×768, 1920×1080, 1100×700 và 800×600.
- **Header toàn chiều ngang** (`tables_header.dart`): tiêu đề + chi nhánh (có biểu tượng vị trí) bên trái, ba thẻ số liệu ở giữa, chip ca / kết nối trực tiếp / tải lại / chuông bên phải. Dòng "Xin chào…" của khung chính nhường chỗ cho header này ở màn Sơ đồ bàn (khi có thanh bên); cửa sổ hẹp vẫn dùng hàng chip phía trên. Từ 1080 px một hàng, hẹp hơn thì tiêu đề + điều khiển rồi các thẻ bên dưới; cửa sổ thấp thì thẻ gọn một dòng.
- **Thẻ bản đồ** (`table_map_panel.dart`): tab khu (chọn = nâu đậm, chữ trắng), chú thích màu và nút Sơ đồ/Lưới nằm cùng một hàng (xuống dòng khi hẹp) và đứng yên trên đầu thẻ trong khi sơ đồ cuộn; cửa sổ thấp hoặc hẹp thì tất cả (kèm header) cuộn một khối.
- **Sơ đồ** (`table_floor_plan_view.dart`): ô tự to ra cho vừa bề rộng thẻ (64–150 px, tỉ lệ 0,86), sơ đồ nằm giữa, có khung phòng; quầy bar/thu ngân, nhà vệ sinh, cầu thang, lối vào là khối có biểu tượng (bar và lối vào viết hoa); khu máy lạnh / ngoài trời / ban công là nền tô màu phía sau bàn, tên khu ghi ở dòng "Khu vực" bên dưới.
- **Ô bàn** (`table_card.dart`, dùng chung cho sơ đồ và lưới, thay `table_tile.dart`): biểu tượng, mã bàn, trạng thái, số tiền còn phải thu (hoặc số chỗ). Màu theo mockup: Trống xanh lá, Có khách cam nhạt, Chưa thanh toán tím nhạt, Đã thanh toán xanh dương, Ngừng phục vụ xám (kèm viền cùng tông). Bàn đang chọn: viền đậm + dấu tick (khóa `table-selected-<mã>`); huy hiệu Xin bill chuyển sang góc trái.
- **Khung chi tiết** (`table_detail_panel.dart`): ô biểu tượng, "Bàn S01", chip trạng thái, khu và số chỗ; "Thời gian mở" và "Thời gian sử dụng" căn phải (xuống dưới khi hẹp); ba tab thành một thanh chia đều, tab chọn nâu đậm (hẹp hoặc chữ lớn thì xuống dòng). Đủ cao (≥ 560 px × cỡ chữ) thì nút thao tác ghim ở đáy khung (tối đa nửa chiều cao, vượt thì tự cuộn) còn tiêu đề, tab, nội dung cuộn ở trên; thấp hơn thì cả khung cuộn một khối, nút nằm sau nội dung.
- **Nút thao tác** (`table_action_bar.dart`): hàng 1 Tạo đơn/Gọi thêm món + Giảm giá; hàng 2 Thanh toán ▾ + Xem chi tiết Bill; hàng 3 In tạm tính + In hóa đơn + Đóng phiên (viền đỏ). Mỗi hàng chia đều bề rộng khi mỗi nút còn ≥ 126 px × cỡ chữ, nếu không thì xếp chồng; nút bị ẩn (không thu được tiền, bill chưa đọc) không để lại ô trống (`BillCollectButton.isShown`).
- **Đơn gom theo mã đơn** (`order_group_card.dart`): tiêu đề "Đơn <mã>", trạng thái đơn lấy từ Backend (màu theo trạng thái), giờ tạo, rồi các dòng (biểu tượng, số lượng × tên, tùy chọn, ghi chú, giá). Đơn chưa đọc được thì chỉ có mã, không đoán trạng thái.
- **Khác mockup vì dữ liệu thật**: mã bàn là mã Backend (S05) chứ không phải "Bàn 05"; bàn thật nằm 2 cột × 7 hàng nên sơ đồ là hai dãy bàn dọc cùng các khối tiện ích Backend trả về, không có cây cảnh; thẻ thứ ba là "Thu đã xác nhận" (không gọi là doanh thu); chú thích có thêm "Ngừng phục vụ".
- **Test**: `desktop_tables_design_test.dart` (31 test): màu từng trạng thái khác nhau, gom đơn, header thay lời chào và trải qua cả hai khung, tab/chú thích/nút chuyển cùng hàng, ô to ra theo cửa sổ và sơ đồ nằm giữa, khu = nền + tên ở dưới, các khối bar/WC/lối vào, dấu tick, thẻ bàn nêu trạng thái và số tiền, ba tab bằng nhau, giờ bên phải, đơn gom theo mã, nút ghim ở đáy theo hàng, bàn trống chỉ có nút cần thiết, và ma trận **5 cỡ × chữ 1.0/1.3/1.6**. Các test cũ được sửa theo giao diện (huy hiệu thay chip "Xin bill", "Thời gian sử dụng", cuộn tới nút Tạo đơn). Đột biến làm test đỏ: màu có khách trùng chưa thanh toán, lời chào không nhường, ô tối đa 104 px, sơ đồ lệch trái, tab không chia đều, mất dấu tick, không gom đơn, nút không ghim, nút không chia hàng, mất dòng "Khu vực". **Một đột biến sống sót**: màu nền riêng của từng loại khu (thuần trang trí).
- **Ảnh chụp từ test**: nhãn trên nút hiện là ô vuông vì font mặc định của nút không nạp được trong test; app thật không bị. Các ảnh nằm ngoài kho (đã xóa khỏi cây mã).
- **Chưa làm / chưa kiểm**: chưa so lại bằng mắt trên app thật sau bản build mới; chưa kiểm API thật có trả `facilities` về app hay không (DB có 31 dòng `table_facilities`, service có chữ `facilities`).

## 29. Sơ đồ bàn: khung chi tiết bàn sửa lại theo hình mẫu

- **Vì sao**: sau khi mở bản `live-session13`, người dùng báo khung chi tiết bàn (Bàn S09) "không giống" hình mẫu `8.webp`. Đối chiếu từng phần với hình và sửa:
  - Đầu khung: thêm nhãn xanh "Phiên đang mở" (có dấu tick) cạnh nhãn trạng thái thanh toán (`table-detail-session`). Hình mẫu chỉ có nhãn phiên; app giữ cả nhãn trạng thái thanh toán vì thu ngân cần biết bàn còn nợ hay chưa.
  - Tab: "Chi tiết đơn (N)", N là số đơn trong Bill.
  - Món: tên in đậm, tùy chọn bên dưới, số lượng "x2" thành cột riêng, giá bên phải; nhãn trạng thái đơn có biểu tượng (pha chế, xong, hủy).
  - Tiền: "Tổng tiền món (N món)", "Giảm giá" kèm biểu tượng nhãn giá, "Tổng Bill phiên bàn" cỡ lớn màu nâu (khóa `bill-total`; `bill-due` vẫn có). Ô ghi chú quy tắc đổi sang nền kem, còn 2 ý (bỏ ý "Bill chờ QR…" vì các nhãn "Đang chờ QR / Giảm giá chờ duyệt / Đang xác minh hủy đơn" đã hiện ngay trên đầu Bill).
  - Nút "Giảm giá" đổi thành "Áp dụng giảm giá" (biểu tượng nhãn giá).
  - Khung chi tiết trên cửa sổ rộng ≥ 1280: rộng 34% trang (480–580px) để ô tiền và ô ghi chú đứng cạnh nhau như hình mẫu; trước đó chúng xếp chồng vì chỉ còn 448px.
  - Thanh công cụ của bản đồ: "Ngừng phục vụ" chỉ hiện trong chú giải khi có bàn ngừng phục vụ, nên bốn màu thường dùng nằm cùng hàng với các tab khu vực như hình mẫu.
- **Cố ý khác hình mẫu**: không có ảnh món (Bill không có ảnh nên giữ biểu tượng ly); mã đơn là mã thật `ORD-…`; giữ nhãn "K80" ở nút in vì máy in là K80; nút "Thanh toán" chỉ hiện khi Backend cho phép thu (đơn đang pha chế thì chưa hiện).
- **Kiểm thử**: thêm 3 test trong `desktop_tables_design_test.dart` (nhãn phiên, số đơn, ô tiền cạnh ô ghi chú, chú giải ẩn "Ngừng phục vụ"); cập nhật 4 file test cũ đổi chữ "Tổng cộng" thành "Tổng Bill phiên bàn". Làm hỏng thử 4 chỗ (đếm đơn, ẩn chú giải, ngưỡng đứng cạnh nhau, chữ tổng) đều bị test bắt.

## 30. Đối chiếu với mã nguồn Backend (chỉ đọc, 2026-12-05)

Không gọi API thật (chưa có token trong phiên làm việc này); đọc `AICOS-BE/src` để xem các màn mới có dựa vào trường không tồn tại không.

- **Đơn tại quầy**: Backend chỉ có `OrderType { DineIn, Takeaway, Delivery }`, không có loại "tại quầy", nên app giữ cách đánh dấu bằng ghi chú (`Đơn tại quầy`, thêm dòng `Tên nhận hàng: …` khi có tên). Ghi chú tối đa 500 ký tự (`Order.NoteMaxLength`), ghi chú của app tối đa khoảng 90: vừa. **Danh sách đơn** (`GET /orders`, `OrderSummary`) **không có `Note`**; **chi tiết đơn** (`GET /orders/{id}`, `OrderResponse`) có. Vì vậy app phải đọc từng đơn mang về một lần để biết đơn nào là "Tại quầy" (đúng như đã làm). Hệ quả: báo cáo/lọc phía Backend không phân biệt được đơn tại quầy với đơn mang về.
- **Sơ đồ mặt bằng**: `GET /floor-plan` trả khu và bàn có `PositionX/PositionY` (0..10000). **Không có `facilities`** (nhà vệ sinh, quầy bar...): mã nguồn Backend không có thực thể hay endpoint nào như vậy. App vẫn đọc `facilities` tùy chọn nên không lỗi, nhưng mặt bằng sẽ chỉ có bàn, không có tiện ích như hình mẫu `8.webp`, cho tới khi Backend bổ sung.
- **Chưa kiểm**: chưa chạy với dữ liệu aicos-main thật; chưa kiểm bằng mắt trên app thật các màn Trang chủ, Bán hàng, Sơ đồ bàn mới.
