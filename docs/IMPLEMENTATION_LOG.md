# AICOS-Mobile Implementation Log

## 2026-12-11: Trang "Đăng ký ca" (Lịch làm) trên app Thu ngân, theo dữ liệu thật của Backend

- **Yêu cầu:** thêm trang "Lịch làm & Đăng ký ca" theo ảnh thiết kế (tab, chọn tuần, bảng ca theo ngày, phiếu bên phải).
- **Backend có gì (đọc code `WorkforceScheduling`, gateway `/api/v1/workforce`; Railway trả 401 = có route):** Quản lý xếp ca (`shift-assignments`), nhân viên xác nhận hoặc từ chối (`confirm`, `decline` có lý do), ca làm mẫu (`work-shifts`), ca thay thế (`replacement-shifts`: mở, đăng ký, rút, thu hồi). **Chưa có:** đăng ký nguyện vọng cả tuần ("Muốn làm" / "Có thể làm") rồi gửi Quản lý duyệt, quy tắc 5-8 ca và 40 giờ, đổi ca giữa hai người.
- **Làm:** mục "Đăng ký ca" trong thanh bên. Tab "Lịch làm của tôi": bảng tuần (hàng là ca mẫu của chi nhánh, cột là ngày), mỗi ô là ca Quản lý xếp theo trạng thái, bấm ô để Xác nhận, Xin nghỉ (có lý do) hoặc Nhờ đồng nghiệp nhận ca. Trên bảng là ba số của tuần (số ca, số giờ, ca chờ xác nhận); dưới bảng là khung "Ca đang chọn" (xử lý ca) và khung "Cần bạn xử lý" (ca chờ xác nhận, số ca đang cần người nhận). Đã chụp bản dựng thật ở 1366 và 1024 điểm để bảng vừa chiều ngang, không cụt chữ, không để trống nửa trang. Tab "Đổi ca / Xin nghỉ": ca của tôi đang nhờ người thay (rút yêu cầu) và ca đang cần người (đăng ký, rút đăng ký). Tab "Đăng ký ca tuần tới" nói rõ Backend chưa có, không vẽ biểu mẫu không lưu được. Mọi thao tác gọi Backend rồi đọc lại; lỗi hiện đúng lời Backend.
- **Không làm:** không bịa giới hạn giờ hay số ca (Backend mặc định 48 giờ/tuần, không gửi cho app); không có dữ liệu mẫu trong chế độ Main.
- File: `lib/models/work_schedule.dart`, `lib/repositories/main_workforce_repository.dart`, `lib/desktop/desktop_schedule_controller.dart`, `lib/widgets/desktop/cashier_schedule_view.dart` cùng `schedule_week_grid.dart`, `schedule_side_panel.dart`, `schedule_swap_tab.dart`, `schedule_format.dart`; nối vào `CashierSection.schedule`.
- Test: `test/desktop/desktop_schedule_test.dart` (8 test: trạng thái và số liệu tuần, xác nhận, xin nghỉ cần lý do, ca đã từ chối không còn nút, đăng ký/rút/thu hồi ca thay thế, tab đăng ký tuần không gửi gì, sang tuần sau đọc đúng Thứ Hai đến Chủ Nhật, tài khoản chưa có hồ sơ nhân viên). `cashier_api_fake.dart` thêm `extraRoutes` (5 dòng) để test khai báo route của dịch vụ khác.
- Chưa kiểm trên luồng thật: tài khoản thu ngân thử cần có hồ sơ nhân viên trong `WorkforceScheduling`, và Quản lý cần xếp ca cho tài khoản đó.

## 2026-12-07: Đăng nhập tài khoản còn bị yêu cầu đổi mật khẩu: báo đúng lý do thay vì "Kiểm tra kết nối"

- **Thấy gì:** đăng nhập vào Backend Railway bằng tài khoản của chủ dự án, Trang chủ thu ngân báo "Chưa tải được dữ liệu đã xác minh. Kiểm tra kết nối và thử lại." ở khung doanh thu và thẻ "Ca thu ngân", dù mạng bình thường (chuông thông báo và chấm "Trực tiếp" vẫn chạy).
- **Vì sao (nguyên nhân của lần lỗi đó chưa xác định):** về sau người dùng đăng nhập bằng tài khoản thu ngân seed (`@caphenha.local`) thì dùng bình thường, nên cờ đổi mật khẩu không được xác nhận là nguyên nhân của lần lỗi này. Từ mã thì có một đường dẫn tới đúng triệu chứng đó, và đó là điều thay đổi này xử lý: Identity đặt `mustChangePassword = true` cho mọi tài khoản tạo qua API quản trị (`UserEndpoints.CreateAsync`, `TenantEndpoints.CreateAsync`); script seed Railway tự xóa cờ này cho `@caphenha.local`. Mọi lần đọc của thu ngân và pha chế từ chối tài khoản còn cờ (`authorize()`), nhưng `CashierDashboardController._error` và `DesktopCashierController._failure` chỉ nhận ra lỗi của Backend và giấu lý do của chính app sau câu "kiểm tra kết nối". App Windows chưa có màn đổi mật khẩu (Mobile chỉ ghi "liên hệ quản lý"); Backend có `POST /api/v1/identity/auth/change-password`.
- **Làm:** `MainDesktopAuth` từ chối tài khoản còn cờ ngay lúc đăng nhập (cả bước kiểm tra mật khẩu lẫn bước chọn chi nhánh), thu hồi token và báo `MainDesktopAuth.mustChangePasswordMessage`; hai hàm lỗi trên trả đúng lý do của `AuthenticationException` (lỗi do app tự từ chối, ví dụ tài khoản không được xem chi nhánh này) thay cho câu chung. Lỗi mạng và lỗi Backend giữ nguyên chữ cũ.
- Test: `desktop_auth_test.dart` (tài khoản còn cờ bị từ chối ở cả hai bước với ba vai trò, có thu hồi token), `cashier_dashboard_test.dart` (chi nhánh không được phép: bốn lỗi đều nêu đúng lý do và không gọi Backend). Chưa làm: màn đổi mật khẩu trên Windows.

## 2026-12-07: Biểu tượng app Windows là logo AICOS (không còn logo Flutter)

- **Thấy gì:** cửa sổ, thanh tác vụ và file `aicos_mobile.exe` mang biểu tượng Flutter mặc định (`windows/runner/resources/app_icon.ico` là file mẫu của Flutter).
- **Làm:** thay bằng biểu tượng dựng từ `assets/images/aicos_logo.jpg`: chỉ lấy phần đám mây và tách cà phê (bỏ chữ "AICOS" nhỏ bên dưới vì không đọc được ở 16–48 px), đặt trên nền vuông trắng bo góc để nhìn rõ cả trên thanh tiêu đề sáng lẫn thanh tác vụ tối. File `.ico` có 7 kích thước (16, 24, 32, 48, 64, 128 dạng DIB; 256 dạng PNG). Không đổi tên app, logo trong giao diện hay biểu tượng Android/iOS.

## 2026-12-07: Lỗi `dependency_unavailable` không còn mang chữ "Chi nhánh chưa bật kênh này" ở mọi màn hình

- **Thấy gì:** hai test của Mobile (`table_crud_ui_safety_test`: "cancellation/discount dependency outage is not a feature-disabled error") đỏ trên `main`. Backend trả 503 `dependency_unavailable` (một phụ thuộc của Backend đang hỏng) thì màn hủy đơn và màn giảm giá của bàn phải nói "Backend đang gặp sự cố. Vui lòng thử lại sau." chứ không phải câu về kênh thanh toán.
- **Vì sao:** commit `183f387` (Desktop cashier: clear payment errors) thêm vào bảng lỗi dùng chung `MainBackendClient._message` một dòng `dependency_unavailable` → "Chi nhánh chưa bật kênh này (chuyển khoản hoặc QR payOS cần cấu hình thanh toán)…" để báo kênh chuyển khoản của chi nhánh đang tắt. Dòng đó áp cho mọi màn hình, kể cả hủy đơn, giảm giá và gọi món của khách, nên một sự cố Backend thật bị đọc thành "chưa bật kênh".
- **Làm:** bỏ dòng khỏi bảng dùng chung (503 rơi về câu sự cố chung như mọi lỗi 5xx). `DesktopPaymentController.channelOffText` giữ nguyên câu cũ và chỉ được dùng ở hai chỗ nó đã xử lý riêng mã này: chuyển khoản của bill bàn và của đơn mang về (vẫn là "chưa ghi nhận, không còn gì chờ").
- Test: hai ca của `table_crud_ui_safety_test` hết đỏ; ca "a transfer refused because the branch has no transfer channel…" của `desktop_takeaway_test.dart` vẫn tìm thấy "chưa bật kênh".

## 2026-12-06: Đơn mang về và đơn tại quầy có nút "Thanh toán" (tiền mặt, QR payOS, chuyển khoản) và giảm giá như sơ đồ bàn

- **Thiếu gì:** ở mục Đơn hàng, đơn mang về và đơn tại quầy chỉ có hai nút lẻ "Thu tiền mặt" và "Xác nhận chuyển khoản"; không tạo được QR payOS (màn ghi "chưa có trên Windows").
- **Làm:** `takeaway_detail.dart` gộp thành một nút "Thanh toán" có menu như bill của bàn (`takeaway-pay-menu`: `takeaway-cash`, `takeaway-qr`, `takeaway-transfer`). Luồng tiền mặt và chuyển khoản giữ nguyên (kiểm ca, sổ phục hồi). QR dùng hợp đồng Backend sẵn có `/payments/staff/takeaway/{orderId}/payos` (cùng `MainTakeawayQrRepository` của Mobile, thêm `desktop_takeaway_qr.dart`): tạo QR sau một hộp xác nhận, vẽ mã QR ngân hàng chỉ khi Backend trả VietQR hợp lệ đúng số tiền (`takeaway_qr_panel.dart`), tự hỏi Backend (hỏi payOS) 5 giây một lần, có "Kiểm tra lại", "Đối soát với payOS" và "Hủy QR". Khóa gửi lệnh cố định theo đơn và thu ngân nên mất phản hồi rồi bấm kiểm tra sẽ thấy đúng QR cũ, không tạo QR thứ hai; mở lại đơn (kể cả sau khi khởi động lại app) thấy lại QR đang chờ.
- **Khi QR đang chờ hoặc chưa biết kết quả:** menu ẩn, không thu tiền mặt hay chuyển khoản (Backend không chặn tiền mặt cho QR đang chờ, nên khách có thể trả cả hai). Lần QR payOS báo thất bại không chặn gì (không có tiền, và Backend không có đường "thả" nó). Sau khi hủy QR, Backend giữ một QR cho mỗi đơn nên không tạo QR thứ hai, chỉ còn tiền mặt và chuyển khoản. Chỉ Backend xác nhận đã thu; đơn đổi sang "Đã thanh toán" sau khi đọc lại.
- **Hủy QR rồi tạo lại (như bill của bàn):** Backend cũ chỉ cho một QR payOS mỗi đơn (`CanCreate` chỉ đúng khi đơn chưa từng có thanh toán), nên sau khi hủy nút "QR payOS" biến mất mà không nói lý do. Backend mới (AICOS-BE nhánh `feature/takeaway-payos-recreate-20261206`, không đổi CSDL) coi QR đã hủy (`IsReleased`: payOS xác nhận chưa trả đồng nào) là không còn giữ tiền: `CanCreate` đúng khi không còn thanh toán nào "sống", và lần tạo sau là một thanh toán mới có mã giao dịch và mã đơn payOS riêng; QR đang chờ vẫn chặn QR thứ hai và tiền mặt/chuyển khoản. Trạng thái `Released` + `canCreate: true` nay hợp lệ (`MainTakeawayQrRepository._parse`). App: hủy xong báo "Có thể tạo QR mới, hoặc thu tiền mặt / chuyển khoản" và menu vẫn có "QR payOS"; với Backend cũ (`canCreate: false` sau khi hủy) chi tiết đơn có dòng cố định `takeaway-qr-released` giải thích vì sao không còn nút QR. Sau khi hủy, giảm giá sửa được lại và QR mới theo số tiền mới.
- **Giảm giá (cần Backend mới):** trước đây Backend chỉ có giảm giá tay (% hoặc số tiền, có lý do) cho phiên bàn (`/qr/sessions/{id}/manual-discount`); đơn mang về hoặc tại quầy chỉ nhận mã khuyến mãi lúc tạo đơn. Backend nay thêm `GET/PUT /api/v1/orders/{id}/manual-discount` (nhánh `feature/order-manual-discount-20261206`, bảng mới `ordering.order_discount_events`, migration `OrderManualDiscount`): cùng luật với bàn (số tiền nguyên hoặc %, có lý do, thay chứ không cộng dồn, 0 để gỡ, khóa yêu cầu + dấu vân tay + số phiên bản), nhưng chỉ cho đơn mang về/tại quầy chưa thanh toán, chưa có khuyến mãi, và chỉ khi Payment cho biết chưa có thanh toán hoặc QR đang chờ nào giữ số tiền (hỏi `/payments/orders/{id}/settlement`; không hỏi được thì từ chối). Payment lấy số tiền từ đơn nên tiền mặt, chuyển khoản và QR đều theo số đã giảm.
- **Giảm giá trên Windows:** chi tiết đơn có dòng "Tạm tính / Giảm giá / Phải thu", nút `takeaway-discount-edit` (%) cạnh dòng giảm giá và nút có chữ "Áp dụng giảm giá" (`takeaway-discount-apply`) ở chân trang cạnh "Thanh toán" (cùng hộp thoại; thêm vì biểu tượng % nhỏ khó thấy). Cả hai ẩn khi QR đang chờ hoặc chưa rõ, khi có lệnh thu tiền chưa rõ kết quả, hoặc đơn đã thanh toán. Mở hộp thoại giảm giá của bàn (`showSessionDiscountDialog`, nay có `orderCode`) với `MainOrderDiscountRepository` (kế thừa repository của bàn, đổi đường dẫn và đọc `orderId/orderCode`); `SessionDiscount.fromOrderJson` và thêm 3 lý do chặn (`discount.payment_started`, `discount.payment_unknown`, `discount.not_supported`). Giữ nguyên: một khóa + một nội dung cho đến khi có phản hồi, mất phản hồi chỉ xác minh lại đúng yêu cầu cũ, số tiền luôn đọc lại từ Backend. Đóng hộp thoại thì đọc lại danh sách và đơn. Backend cũ (404/503) thì hộp thoại báo "Backend chưa cung cấp hoặc chưa bật giảm giá thủ công".
- Test: `desktop_takeaway_qr_test.dart` (17 ca: menu, tạo QR, vẽ QR, không vẽ khi thiếu QR ngân hàng, đã trả, tự kiểm tra, kiểm tra lỗi, hủy, mất phản hồi, mở lại đơn, hết hạn, thất bại, kênh tắt hoặc Backend chưa có, đơn đã trả, tắt thu tiền); `desktop_takeaway_discount_test.dart` (16 ca: số tiền, %, đơn tại quầy, từ chối xác nhận, tiền mặt và QR theo số đã giảm, QR đang chờ ẩn nút, hủy QR rồi giảm giá, Backend từ chối, không kiểm tra được thanh toán, Backend chưa có, mất phản hồi, đơn đã trả, tắt thu tiền); fake có `takeawayQr*` và `orderDiscount*`. Các test cũ của đơn mang về mở menu trước (`payWith`).
- Backend: `OrderDiscountTests` (27 ca, EF InMemory + test JWT) trong AICOS-BE; chưa chạy được bản PostgreSQL thật (các test Postgres của repo bị bỏ qua khi không có CSDL thử).

## 2026-12-06: Bàn bị Backend khóa: không còn nút gọi thêm món / giảm giá và báo đúng lý do

- **Triệu chứng:** ở Bán hàng, gọi thêm món cho bàn đã bấm thu tiền (S06) báo "Bàn hoặc phiên bàn đã thay đổi (có thể người khác vừa gọi món)…", bấm lại vẫn lỗi.
- **Nguyên nhân:** khi thu tiền bắt đầu (kể cả QR lỗi hoặc đã hủy) Backend tạo "rào" `SessionCheckouts` cho phiên; từ đó mọi thêm, sửa, hủy món và đổi giảm giá trả 409 `billing.session_frozen`. Backend không có đường mở rào trước khi trả xong hoặc đóng phiên (đọc code `main` và dữ liệu aicos-main: S02, S06, S09 đang `Frozen`). Màn gọi món thay mọi 409 bằng câu "đã thay đổi".
- **Sửa:** `desktop_order_controller.dart` giữ câu của Backend cho `billing.session_frozen` ("Phiên đang thu tiền hoặc đã thanh toán…"). `desktop_cashier_controller.dart` đọc `checkoutLocked` trên bill của phiên (`sessionLocked`). Chi tiết bàn: tắt "Gọi thêm món", "Áp dụng giảm giá" và nút sửa giảm giá ở dòng tổng, kèm dòng `table-locked-note`.
- **Chưa làm:** trang Bán hàng chọn bàn riêng nên vẫn cho thử, nhưng báo đúng lý do khi Backend từ chối. Muốn mở khóa bàn chưa trả tiền cần Backend thêm đường mở rào.
- Test: `desktop_tables_test.dart` (bàn khóa tắt hai nút, hiện ghi chú), `desktop_order_main_test.dart` (báo đúng lý do); fake có `s1Locked`, `refuseOrderCode`.

## 2026-12-06: Sửa lại bản sửa "nút Thanh toán" (Backend từ chối mọi cách thu khi còn lần tạo QR payOS lỗi)

- **Bản trước sai một nửa:** cho `canCollect` bỏ qua lần thử payOS FAILED chưa có link làm nút "Thanh toán" hiện lại, nhưng bấm vào thì Backend trả 409 (`payment.online_pending`, "Reconcile the existing bank attempt before another collection", log Payment 10:19:49 UTC, `BillLedgerService.CollectAsync`). Backend chặn mọi cách thu (tiền mặt, QR, chuyển khoản) khi còn một lần thử payOS chưa được "released"; chỉ QR đang PENDING mới hủy được (`BillPayOsService.CancelAsync`), nên lần tạo lỗi (FAILED, `provider_reference` rỗng) không ai gỡ được qua app.
- **Sửa lại:** `canCollect` về như cũ (không còn nút bị từ chối). Với lần thử lỗi chưa có link, màn Thanh toán ghi rõ: "Lần tạo QR payOS trước bị lỗi (payOS không phản hồi) và Backend vẫn giữ bill này…". `SessionBillPayment.neverLinked` giữ lại để nhận ra trường hợp này.
- **Gốc rễ ở Backend (chưa sửa, cần chủ Backend quyết):** `CollectAsync` nên bỏ qua lần thử payOS FAILED mà `ProviderReference` rỗng (payOS chưa từng nhận), hoặc `CancelAsync` cho gỡ lần thử đó. Trên aicos-main có 2 bill đang kẹt như vậy (đọc DB, không sửa).
- Test: `desktop_qr_transfer_test.dart` đổi sang "không có nút, có lời giải thích".

## 2026-12-06: Desktop hiện giờ hẹn lấy hàng và cách khách xin tính tiền

- **Vì sao:** đối chiếu app khách với desktop thấy Backend `main` đã gửi sẵn hai thông tin khách chọn nhưng desktop chưa đọc: `pickupSlotStartUtc` (đơn đặt trước, trong chi tiết đơn và danh sách đơn) và `billRequestedMethod` (`Cash` / `Transfer`, trong danh sách phiên bàn).
- `main_operations.dart` (additive, Mobile không đổi hành vi): `MainOrder.pickupSlotStart`; `MainTableSession.billRequestedMethod` và `billRequestedLabel` ('Tiền mặt' / 'Chuyển khoản').
- Giờ hẹn lấy: chip "Hẹn lấy HH:mm" (thêm ngày nếu không phải hôm nay) trong chi tiết đơn mang về (`takeaway-pickup-slot`); dòng nhỏ "Hẹn …" dưới cột Thời gian của bảng Đơn hàng (`work-pickup-<mã>`), và ở bảng hẹp ghi thêm "· hẹn …" sau số món.
- Xin tính tiền: chip ở chi tiết bàn ghi "Khách xin tính tiền · Chuyển khoản", dòng lịch sử ghi "… · chuyển khoản", huy hiệu trên ô bàn ghi "Xin bill · …". Backend không nói phương thức thì chữ như cũ.
- Chưa làm được: tên khách của đơn đặt trước. Bảng đơn của Backend chỉ có `customerId`, không có tên hay số điện thoại; cần Backend thêm API tra cứu.
- Test: `desktop_work_orders_test.dart` (đơn đặt trước có/không giờ hẹn), `desktop_tables_test.dart` (xin tính tiền kèm phương thức); fake có `billMethod` và `pickupAt`.

## 2026-12-06: Sơ đồ bàn: nút "Thanh toán" không mất khi lần tạo QR payOS bị lỗi

- **Triệu chứng:** nút "Thanh toán" chỉ hiện lúc đơn mới tạo; quay lại tab khác thì mất, bill ghi "Bill này chưa thể thu tiền.".
- **Nguyên nhân (đọc log/DB aicos-main, chỉ đọc):** thu ngân chọn "QR payOS" khi payOS chưa gọi được (Payment trả 503, `DependencyUnavailableException: payos-checkout`). Backend để lại một lần thử QR/PayOS trạng thái FAILED, chưa có link thanh toán. App coi mọi lần thử payOS chưa "released" là đang giữ bill nên ẩn nút thu tiền.
- **Sửa:** `SessionBillPayment.neverLinked` (FAILED, không có `checkoutUrl` lẫn `bankQrPayload`: chưa có link nào thì khách không thể đã trả) và `SessionBackendBill.canCollect` cho phép thu tiền mặt/chuyển khoản trong trường hợp đó. Lần thử FAILED có link, PENDING, hết hạn vẫn chặn như cũ.
- **Test:** `desktop_qr_transfer_test.dart` (nút hiện khi QR payOS FAILED không link), fake có `qrState = 'FAILED'`; test mobile `payos_*`, `order_cancellation_test` vẫn đạt. 772 test desktop đạt, analyze sạch.

## 2026-12-06: Tờ in là "BILL" (không còn "PHIẾU TẠM TÍNH")

- `customer_receipt.dart`: thêm `billTitle` và `asBill()`; slip dựng bằng `asBill()` có tiêu đề **"BILL"** cho cả bill đã trả lẫn chưa trả. Bill chưa trả có khung trạng thái **"CHƯA THANH TOÁN"** (bill đã trả vẫn "ĐÃ THANH TOÁN" + các dòng thanh toán) nên tờ chưa thu tiền không bị nhầm là hóa đơn. Mặc định `billTitle = false` nên app điện thoại và các test của nó không đổi.
- `receipt_preview_dialog.dart`: bản xem trước, in, lưu PDF, sao chép của Windows đều dùng `asBill()`. Test: bản xem trước chưa trả có "BILL", "CHƯA THANH TOÁN", không có "PHIẾU TẠM TÍNH". 801 test (desktop + test K80/ước tính/QR của app điện thoại) qua.
- **Giảm giá (đã kiểm lại, bản ghi trước đó của mình sai)**: mã nguồn AICOS-BE trong máy không có route `manual-discount` nhưng **Backend đang chạy trên aicos-main có** (`/qr/sessions/{id}/manual-discount`, chuỗi nằm trong dll của order; log có GET 200 từ app Windows và PUT 200 từ app điện thoại hôm trước). Vậy Backend dùng được; phiên S09 (bill 64.000đ, UNPAID, không khuyến mãi) mở hộp giảm giá được nhưng chưa có lần lưu (PUT) nào từ Windows. Nguyên nhân phía app chưa xác định, cần chữ báo lỗi / hành vi trên màn hình.

## 2026-12-06: Bỏ chip trạng thái trong hộp Bill và chữ "tạm tính" trên nút / tiêu đề

- `bill_summary.dart`: hộp "Xem chi tiết Bill" bỏ chip "Đã thanh toán / Chưa thanh toán" ở tiêu đề (trạng thái đã có ở chi tiết bàn; bill đã trả vẫn hiện khối "đã thanh toán bằng…" ở cuối).
- `receipt_preview_dialog.dart`: tiêu đề bản xem trước luôn là **"Xem trước bill"**; `order_cart_panel.dart`: nút "In phiếu tạm tính" ở trang Bán hàng đổi thành **"In bill"**.
- Không đổi **nội dung tờ in**: `customer_receipt.dart` (dùng chung với app điện thoại, có test riêng) vẫn ghi "PHIẾU TẠM TÍNH – CHƯA THANH TOÁN" cho bill chưa trả, để tờ chưa trả không bị nhầm là hóa đơn đã thu tiền.
- Test đổi theo; 771 test qua.

## 2026-12-06: Một nút "In bill", nút Giảm giá ngay dòng Giảm giá, In bill trong hộp chi tiết Bill

- **Một nút "In bill"** (`table_action_bar.dart`, `takeaway_detail.dart`): bỏ cặp "In tạm tính" / "In bill" mà lúc nào cũng có một nút xám (nhìn không thực tế). Giờ chỉ một nút "In bill" luôn bấm được; Backend cho bản tạm tính khi bill chưa trả và hóa đơn khi đã trả, và tiêu đề bản xem trước nói rõ ("Xem trước tạm tính" / "Xem trước bill"). Key `cashier-receipt` (bàn), `takeaway-print` (đơn mang về); `cashier-invoice` bỏ.
- **Giảm giá** (`bill_overview_totals.dart`, `table_overview_tab.dart`, `open_session_discount.dart`): dòng "Giảm giá" của Bill ở Tổng quan bàn có nút **"Áp dụng"** (hoặc **"Sửa"** khi đã có giảm giá) mở hộp giảm giá, chỉ khi bill chưa thanh toán; nút "Áp dụng giảm giá" ở thanh nút vẫn còn. Hai nơi dùng chung `openSessionDiscount`.
- **Hộp "Xem chi tiết Bill"** (`bill_summary.dart`): thêm nút **"In bill"** (`bill-detail-print`).
- Chữ ở Cài đặt máy in theo tên nút mới. **Kiểm thử**: 3 test mới (nút giảm giá khi chưa trả, không có khi đã trả, in từ hộp Bill), các test in cũ đổi sang một nút; 771 test qua.

## 2026-12-06: Nút "In bill" dễ thấy hơn

- **Đơn hàng → đơn mang về** (`takeaway_detail.dart`): trước đây trang này không có nút in (chỉ trang Hóa đơn có). Giờ thanh nút dưới khung chi tiết có `takeaway-print`: **"In tạm tính"** khi chưa thanh toán, **"In bill"** khi đã thanh toán (bỏ qua đơn đã hủy); mở cùng bản xem trước K80 / Lưu PDF như nơi khác.
- **Sơ đồ bàn** (`table_action_bar.dart`): khi bill đã thanh toán, "In bill" là nút **đặc (nổi bật)**, "In tạm tính" mờ; khi chưa thanh toán thì ngược lại. Cả hai nút mờ có chú thích khi rê chuột ("In bill chỉ mở sau khi bill được thanh toán") để người dùng biết vì sao chưa bấm được.
- **Kiểm thử**: thêm 1 test in từ trang Đơn hàng; 2 test cũ đọc loại nút đổi sang `ButtonStyleButton`. 768 test qua.

## 2026-12-06: Trang Đơn hàng sát mockup 14.webp (thanh lọc một dòng)

- `work_orders_toolbar.dart`: từ 1040 px trở lên, ô tìm, các chip trạng thái (nhỏ gọn hơn) và ô chọn ngày nằm **trên một dòng** như mockup (ngày ở bên phải; nút tải lại đã có ở đầu trang). Hẹp hơn thì dùng thẻ hai dòng chung (`toolbar_card.dart`), có nút tải lại.
- `work_order_detail_panel.dart`: dòng vị trí thêm **"Phiên #…"** khi đơn thuộc một phiên bàn; nguồn đơn QR ghi "Quét QR tại bàn" như mockup. Cột "Bàn / Loại" rộng hơn nên "Bàn S01 • Tại chỗ" không dính cột Số món.
- **Chưa làm**: trạng thái từng món ("Đang pha", "Chờ pha") của mockup; danh sách đơn của Backend không có trạng thái theo món (nó nằm ở phiếu của Bar), nên không có số liệu thật để hiện.
- 767 test qua, analyze sạch; đã xem ảnh chụp 1366 px.

## 2026-12-06: Đơn mang về không bắt buộc nhập tên khách

- `desktop_order_controller.dart`: `nameValid` chỉ còn kiểm độ dài (≤ 60); đơn mang về để trống tên vẫn gửi được. Đơn không tên **không có ghi chú** (`note` null); có tên thì ghi `Tên nhận hàng: <tên>` như cũ; đơn tại quầy vẫn luôn ghi "Đơn tại quầy". Đổi quyết định ngày 2026-12-02 (giữ bắt buộc) theo yêu cầu mới của người dùng.
- Chữ trên giao diện (`order_cart_panel.dart`, `sales_mode_tiles.dart`): ô nhập là "Tên khách (không bắt buộc)", dòng phụ "Đơn mang về · tên khách không bắt buộc"; hộp xác nhận gửi đơn không còn "cho …" khi không có tên. Đơn không tên hiện "Khách không để tên" trong chi tiết đơn mang về (`takeaway_detail.dart`).
- Sửa lỗi lộ ra khi qua nửa đêm: khung chi tiết bàn có phiên mở từ hôm qua bị tràn dòng (giờ mở dài hơn vì có ngày); `table_detail_panel.dart` giới hạn khối giờ tối đa nửa chiều rộng.
- **Kiểm thử**: thêm test đơn mang về không tên gửi không có ghi chú; 3 test cũ đổi theo; 767 test qua.

## 2026-12-05: Đơn tại chỗ "Chờ nhận" nói rõ thu ngân không phải nhận

- Đọc Backend (chỉ đọc): **không có bước "nhận đơn" cho thu ngân**. Đơn tại chỗ do khách quét QR tạo ở trạng thái `Pending` và chỉ sang `Confirmed` khi có tiền vào; phiếu Bar được tạo riêng ngay khi có đơn, Bar tự nhận trên màn hình pha chế (`/api/v1/orders` chỉ có hủy, giao, không đến, không thể làm). Nên **không thêm nút "Nhận đơn"** (sẽ phải sửa Backend).
- `work_order_detail_panel.dart`: đơn đang "Chờ nhận" hiện dòng `work-detail-hint`: "Đang chờ Bar nhận trên màn hình pha chế. Thu ngân không cần bấm nhận đơn." Đơn ở trạng thái khác không có dòng này. Thêm 1 test; 766 test qua.

## 2026-12-05: Lịch sử giao dịch dùng chung thẻ lọc với Đơn hàng và Hóa đơn

- `transactions_toolbar.dart` dùng `ToolbarCard` (`toolbar_card.dart`): dòng trên là ô tìm, khoảng ngày và nút tải lại; dòng dưới là các nút phương thức có đếm số. Ba trang danh sách giờ cùng một khung; các `Key` giữ nguyên. 765 test qua, analyze sạch.

## 2026-12-05: Hóa đơn hủy ghi rõ tiền đã đi đâu

- Trước đây đơn hủy có cột "Thanh toán" là "—" và chip luôn "Đã hủy" (kể cả khách không nhận). Giờ (`orders_table.dart`, `order_detail_panel.dart`): chip là đúng trạng thái đơn (**Đã hủy / Khách không nhận / Không thể phục vụ**) và cột Thanh toán nói tiền ra sao: **Không thu tiền** (chưa thu đồng nào), **Đã hoàn tiền**, hoặc **Đã thu · chưa hoàn** (đã thu mà Backend chưa ghi hoàn, để thu ngân biết còn phải xử lý).
- Khung chi tiết của đơn hủy: chip trên cùng là tình trạng tiền, trạng thái đơn nằm dưới giờ tạo, không lặp hai chip giống nhau.
- **Kiểm thử**: thêm 1 test (4 đơn hủy: chưa thu, đã thu, khách không nhận, đã hoàn tiền); 765 test qua.

## 2026-12-05: Trang chủ, Đơn hàng, Hóa đơn: giãn khoảng cách, gọn thanh lọc và bảng

- **Trang chủ** (`cashier_home_view.dart`): các khung cách nhau 20 px (trước 14) và dùng cùng một kiểu thẻ (khung "Ca thu ngân của bạn" trước đây kiểu khác). "Ca thu ngân" và "Thao tác nhanh" nằm cạnh nhau một hàng; **"Đơn hàng cần xử lý" chiếm cả chiều ngang** bên dưới, không còn bị kẹp cạnh cột trái cao hơn nên hết khoảng trống và hết cảm giác sát nhau. Cửa sổ rộng: nút thao tác nhanh xếp 2 cột; cửa sổ vừa: một cột; cửa sổ hẹp: các khung xếp dọc như cũ.
- **Thanh lọc dùng chung** (`toolbar_card.dart`): một thẻ có viền, dòng trên là ô tìm (rộng tối đa 440 px) cùng ngày và nút tải lại ở bên phải, dòng dưới là các chip trạng thái. Dùng cho **Đơn hàng** (`work_orders_toolbar.dart`) và **Hóa đơn** (`orders_toolbar.dart`); các `Key` giữ nguyên.
- **Bảng**: giữa cột Tổng tiền và Trạng thái có khoảng cách 24 px (trước chip sát số tiền); Đơn hàng chia lại cột (Bàn / Loại rộng hơn nên "Bàn S01 • Tại chỗ" không bị cắt, Số món và Thời gian thoáng hơn).
- Sửa cảnh báo `unnecessary_brace_in_string_interps` ở `work_order_detail_panel.dart`.
- **Kiểm thử**: 764 test trong `test/desktop` qua, `flutter analyze` sạch; xem ảnh chụp 1366 và 1000 px. Chưa xem trên dữ liệu thật của aicos-main.

## 2026-12-05: Trang Ca thu ngân dựng lại theo mockup 13.webp (Ca hiện tại / Lịch sử ca)

- **Hai tab** (`cashier_shifts_view.dart`): "Ca hiện tại" (mở sẵn) và "Lịch sử ca"; trên cùng là nút **Làm mới** (đọc lại mọi thứ của trang) và **Kiểm đếm & Kết ca** (chỉ khi có ca mở và bản này bật thu tiền; đưa con trỏ vào ô tiền kiểm đếm).
- **Ca hiện tại** (`current_shift_view.dart`, `current_shift_table.dart`, `shift_count_panel.dart`): 4 thẻ Tiền đầu ca (giờ mở), Thu tiền mặt (số giao dịch tiền mặt • Vào két), Dự kiến trong két (Đầu ca + Tiền mặt), Thanh toán QR; bảng "Giao dịch trong ca hiện tại" (Mã GD, Hóa đơn / Bàn, Phương thức, Thời gian, Số tiền, 6 dòng một trang); bên phải "Thông tin ca đang mở" (mã ca, thu ngân, giờ mở) và khối **Kiểm đếm két tiền mặt**: ô tiền thực tế, dự kiến, chênh lệch tính ngay khi gõ, ghi chú không bắt buộc, nút **Xác nhận kết ca**. Bấm xác nhận có thêm một câu hỏi ghi rõ số kiểm đếm và chênh lệch; chỉ sau khi đồng ý mới gửi lệnh kết ca (cùng lệnh có ghi sổ khôi phục như trên Trang chủ, kèm phiên bản ca). Ca đang chờ đối soát hoặc Backend nói chưa kết được thì nút bị khóa; chưa mở ca thì trang nói rõ và có nút **Mở ca**.
- **Chỗ khác mockup**: Backend không gán khoản QR vào ca, nên thẻ QR là QR hôm nay của cả chi nhánh (ghi rõ trên thẻ). Cột "Hóa đơn / Bàn" chỉ nói Bill phiên bàn / Đơn hàng vì giao dịch của ca không mang mã hóa đơn hay bàn. Không điền sẵn số tiền kiểm đếm như ảnh để tránh bấm kết ca mà chưa đếm.
- **Lịch sử ca** (`shift_history_view.dart`): giữ nguyên bảng, bộ lọc và khung chi tiết cũ, bỏ khối 4 thẻ "ca của bạn" (đã chuyển sang tab kia). `DesktopShiftsController` có thêm tab, danh sách giao dịch ca đang mở (đọc lại khi ca đổi hoặc tiền mặt thay đổi) và phân trang.
- **Kiểm thử**: 11 test mới cho tab "Ca hiện tại" (số liệu, phân trang, lỗi đọc, chưa mở ca, mở ca, chênh lệch, hỏi lại trước khi kết ca, quá hạn mức, chờ đối soát, tắt thu tiền, nút Kiểm đếm, Làm mới và chuyển tab); sửa test lịch sử ca và 2 file test khung cho khớp; làm hỏng thử 3 chỗ đều bị bắt.

## 2026-12-05: Trang Đơn hàng dựng lại theo mockup 12.webp

- **Trang** (`cashier_work_orders_view.dart`, `work_orders_toolbar.dart`, `work_orders_table.dart`, `work_order_detail_panel.dart`): thay danh sách đơn mang về cũ bằng bảng đơn của chi nhánh, gồm cả đơn tại chỗ và mang đi. Có tiêu đề "Theo dõi và xử lý đơn tại chỗ, mang đi theo phiên làm việc", ô tìm (mã đơn, bàn, tên món), các nút lọc có đếm số (Tất cả, Chờ nhận, Đang pha chế, Chờ phục vụ, Chờ thanh toán, Mang đi), chọn ngày (mặc định Hôm nay), bảng Mã đơn · Bàn / Loại · Số món · Thời gian · Tổng tiền · Trạng thái · nút xem, 7 đơn một trang, "Hiển thị a–b / n đơn hàng" và nút "Tải thêm đơn cũ" khi Backend còn đơn (mỗi lần đọc 30 đơn).
- **Trạng thái** (`work_orders.dart`): mỗi đơn có một trạng thái duy nhất: đã hủy; đơn mang về chưa trả tiền là "Chờ thanh toán"; còn lại theo đồ uống (Chờ nhận, Đang pha chế, Chờ phục vụ); đã giao mà chưa trả là "Chờ thanh toán"; xong là "Hoàn thành".
- **Khung chi tiết**: đơn tại chỗ hiện món, tổng đơn, ghi chú "thanh toán theo Bill phiên bàn" và hai nút **Mở Bill phiên bàn** (sang Sơ đồ bàn, chọn đúng bàn) và **Gọi thêm món** (sang Bán hàng cho bàn đó; không có ở đơn đã hủy). Đơn mang về giữ nguyên khung cũ (tách thành `takeaway_detail.dart`) với thu tiền mặt / chuyển khoản và giao món. Hai nút tạo đơn mang về / tại quầy nằm trên tiêu đề bảng. Dòng "Nguồn" (thêm sau): đơn tại chỗ không có thu ngân là khách quét QR tại bàn, có thu ngân thì ghi "Thu ngân … tạo đơn".
- **Dữ liệu**: `DesktopWorkBoardController` dùng một danh sách đơn riêng (không chung bộ lọc với trang Hóa đơn). Cửa sổ nhỏ chỉ hiện chi tiết kèm nút quay lại; cửa sổ thấp hoặc chữ to thì cả trang cuộn. Chỉ đọc, ngoài các nút của đơn mang về.
- **Dùng chung**: tách `TablePager` (bộ nút trang) cho Lịch sử giao dịch và trang này; ô tìm của trang Hóa đơn cũng tìm theo tên món.
- **Kiểm thử**: file mới `desktop_work_orders_test.dart` (21 test: trạng thái, chip đếm số, tìm, phân trang, chọn ngày, chi tiết đơn tại chỗ, hai nút, đơn mang về, cửa sổ hẹp, lỗi đọc, vừa khung 10 cỡ); sửa 4 test cũ của đơn mang về cho đúng giao diện mới; làm hỏng thử 3 chỗ đều bị bắt. 754 test desktop đạt.

## 2026-12-05: Lịch sử giao dịch: dòng "Ca thu ngân" và "Thu ngân" không còn trống

- **Nguyên nhân** (đối chiếu với dữ liệu aicos-main, chỉ đọc): giao dịch QR, chuyển khoản và PayOS không có ca và không có thu ngân; tiền mặt nhận lúc chưa mở ca có thu ngân nhưng không có ca (máy local đang để `RequireOpenForCash=false`). Trước đây khung chi tiết chỉ lấy ca từ danh sách ca đã đọc, nên các dòng đó hiện "—". Ca cũ không nằm trong danh sách (hoặc bị bộ lọc ở trang Ca thu ngân che) cũng hiện "—".
- **Sửa**: `transaction_owners.dart` (mới) tìm chủ của giao dịch đang mở: dùng danh sách ca đã đọc; nếu không có thì đọc ca theo mã; nếu không có ca thì lấy tên thu ngân theo mã thu ngân trên giao dịch. Khung chi tiết ghi rõ: "Không thuộc ca nào", "Không có (khách trả qua cổng thanh toán)", "Đang đọc…", "Chưa đọc được" thay vì "—". Kết quả chỉ nhớ khi đọc đủ; đọc lỗi thì lần sau thử lại.
- **Kiểm thử**: sửa test cũ và thêm 2 test (tiền mặt không ca vẫn có tên thu ngân; ca không có trong danh sách được đọc theo mã). Chỉ đọc, không ghi gì.

## 2026-12-05: Nút "In" xuất thẳng file PDF khi chưa có máy in

- **Xem trước bill** (`receipt_preview_dialog.dart`): bấm **In** mà bản này chưa nối máy in K80 thì không còn báo "chưa in gì" nữa, mà xuất luôn file PDF (cùng cách và cùng thư mục Tài liệu với nút Lưu PDF) rồi ghi "Đã lưu PDF: <đường dẫn>". Khi có máy in thì vẫn chuyển cho máy in, không tạo PDF. Nút Lưu PDF vẫn giữ để lưu riêng.
- Gộp ba việc (sao chép HTML, in, lưu PDF) về một hàm `_export` đọc lại bill từ Backend trước khi làm, nên cả ba luôn dùng số liệu mới nhất; vẫn chỉ đọc, không đổi bill hay thanh toán.
- **Kiểm thử**: thêm 2 test (In không máy in ra PDF; In có máy in không ra PDF), bỏ test cũ "In báo chưa in gì"; làm hỏng thử nhánh chuyển sang PDF thì bị bắt. 731 test desktop đạt.

## 2026-12-05: Chi tiết Bill ở Sơ đồ bàn đủ trạng thái, đổi tên nút "In bill"

- **Hộp "Xem chi tiết Bill"** (`bill_summary.dart`, `showBillDetailDialog`): trước chỉ có dòng món, Tạm tính và Tổng cộng nên bàn đã trả tiền trông như chưa trả. Nay có thẻ trạng thái (Đã thanh toán / Chưa thanh toán), các món nằm dưới đơn của chúng cùng trạng thái đơn, bảng tiền giống tab Tổng quan (Tổng tiền món, Giảm giá, Tổng Bill, Còn phải thu) và, khi đã trả, khối cách trả (phương thức, giờ, khách đưa, tiền thối). `_PaidSummary` thành `BillPaidSummary` để dùng chung; xóa `BillLineCard` và `BillTotals` không còn ai dùng.
- **Tên nút**: bỏ "K80" khỏi chữ trên màn hình: "In tạm tính", "In bill", tiêu đề xem trước "Xem trước bill" / "Xem trước tạm tính". Khổ giấy K80 vẫn nằm ở dòng ghi chú và phần Cài đặt máy in.
- **Kiểm thử**: thêm 2 test (bàn chưa trả; bàn đã trả có "Còn phải thu 0đ" và khối cách trả); làm hỏng thử 3 chỗ (bỏ `due`, bỏ khối đã trả, đổi khóa thẻ trạng thái) đều bị bắt. 730 test desktop đạt.

## 2026-12-05: Hộp xem trước hóa đơn / tạm tính có nút "Lưu PDF"

- Khung xem trước K80 (`receipt_preview_dialog.dart`) thêm nút **Lưu PDF** cạnh "Sao chép HTML" và "In". Bấm thì đọc lại hóa đơn từ Backend, chụp đúng hình xem trước (gấp 3 lần độ phân giải) rồi ghi một file PDF **rộng 80 mm, cao theo hình**, vào `Tài liệu\AICOS\Hoa-don` với tên `hoa-don_yyyymmdd-hhmmss.pdf` (hoặc `tam-tinh_…` cho phiếu tạm tính); tên đã có thì thêm `-2`, `-3`, không ghi đè. Hộp thoại ghi rõ đường dẫn đã lưu, hoặc báo "Chưa lưu được PDF" khi không ghi được.
- PDF là **hình chụp** của bản xem trước (không chọn / sao chép chữ được) nên giữ nguyên dấu tiếng Việt, mã QR và bố cục, không cần thêm gói PDF hay font; `receipt_pdf.dart` tự viết một trang PDF 1.4 (ảnh nén Flate), `receipt_files.dart` là chỗ ghi file (`ReceiptFileSaver`, bản thử nghiệm giữ trong bộ nhớ nên test không ghi ra đĩa).
- Lưu PDF không gửi gì đi in, không đổi bill, thanh toán hay trạng thái in. Chưa có máy in K80 thật nên "In" vẫn như cũ.
- **Kiểm thử**: file hợp lệ (bảng offset, ảnh giải nén ra đúng từng điểm ảnh, khổ 80 mm giữ tỉ lệ), từ chối ảnh sai kích thước, điểm trong suốt thành nền trắng, không ghi đè file cũ và tên an toàn, hộp thoại lưu / báo lỗi; làm hỏng thử 4 chỗ đều bị bắt. Chưa mở file bằng trình đọc PDF thật trong test (máy không có).

## 2026-12-05: Báo cáo thêm "Món bán chạy" (món nào bán nhiều, bao nhiêu ly)

- Trước đây ghi "Backend không có báo cáo theo món" là **chưa đúng**: báo cáo theo món của Reporting dành cho quản lý, nhưng danh sách đơn của nhân viên `GET /api/v1/orders/?branchId&from&to&limit&offset` có kèm các dòng món (`productId`, `productName`, `quantity`, `totalPrice`), nên app tự cộng được.
- `lib/models/product_sales.dart` (`ProductSales`, `ProductSale`): chỉ tính đơn đã thanh toán hoặc đã hoàn thành và không bị hủy / không đến / không làm được (đúng quy tắc món bán chạy của Backend), gộp theo `productId`, xếp theo số ly rồi theo tên; tiền là giá các dòng món, chưa trừ giảm giá cả đơn.
- `MainOperationsRepository.ordersInRange` đọc từng trang 200 đơn, tối đa 5 trang; nhiều hơn thì `partial` và panel ghi rõ "chỉ tính các đơn mới nhất". `DesktopReportsController.readSales / sales / loadSales` đọc riêng với khoản thu nên lỗi chỉ hiện trong panel (có "Thử lại"), không làm hỏng báo cáo; chỉ đọc khi mở trang Báo cáo, không đọc ở Lịch sử giao dịch.
- `report_products.dart`: panel **Món bán chạy** dưới biểu đồ cột, 6 món đầu với hạng, tên, thanh so với món số 1, số ly, tiền, dòng "Tổng n ly · m món · k đơn".
- **Kiểm thử**: thêm `desktop_report_products_test.dart` (quy tắc đơn tính, thứ tự, dòng gộp, hiển thị, khoảng ngày gửi lên, lỗi và thử lại, nhiều hơn 5 trang, không đọc ở Lịch sử giao dịch); làm hỏng thử 6 chỗ đều bị bắt. Bản Backend giả ghi lại `orderListQueries`.

## 2026-12-05: Lịch sử giao dịch làm lại theo mockup 11.webp

- **Bỏ** 4 thẻ tổng và nhóm theo ngày của bản trước. **Thanh lọc** là một thẻ: ô tìm (mã giao dịch hoặc số tiền), nút phương thức có đếm số (`Tất cả (14)`, `Tiền mặt (6)`, `QR (8)`; nút `Khác` chỉ hiện khi có giao dịch trả cách khác), và một nút thả xuống chọn khoảng ngày (Hôm nay / 7 ngày / 30 ngày / Tháng này / Chọn khoảng ngày…) cộng nút tải lại.
- **Bảng** `Mã GD · Thu cho · Phương thức · Thời gian · Số tiền · Trạng thái · Xem` (nút con mắt mở chi tiết), **7 dòng một trang** với `Hiển thị 1–7 / 14 giao dịch` và nút trang (`DesktopReportsController.page / pageRows / setPage`, về trang đầu khi đổi tìm kiếm, phương thức hoặc khoảng ngày). Cột Thời gian là giờ cho hôm nay, `dd/MM giờ` cho ngày trước. Cửa sổ hẹp dưới 700 px của bảng dùng cột gọn (giờ và mã trên một ô, không có con mắt).
- **Chi tiết** `Chi tiết giao dịch #mã` kèm chip trạng thái; Thu cho (Bill phiên bàn / Đơn hàng / —), **Ca thu ngân** và **Thu ngân** (tra từ danh sách ca đã đọc, `—` khi không có), thời gian, phương thức, mã tham chiếu, khối **Số tiền thanh toán**, ghi chú QR "chỉ chuyển thành công khi Payment Backend xác nhận", ghi chú "Phục hồi đối soát". Nút `Xem hóa đơn` (mở trang Hóa đơn, chỉ khi giao dịch có hóa đơn hoặc đơn) và `Sao chép mã`.
- **Không có trong mockup vì Backend không cho**: lọc `Chờ xác nhận` (danh sách thu chỉ gồm giao dịch đã xác nhận, mọi dòng là `Thành công`), `Khách đưa` / `Tiền thừa` (không nằm trong dòng thu), mã hóa đơn và số bàn (chỉ có `billId` / `orderId`), `In biên lai (K80)` (cần hóa đơn đầy đủ, in từ trang Hóa đơn).
- Mở trang này cũng đọc nhẹ danh sách ca để có mã ca và tên thu ngân. Bỏ `groupedByDay` / `ReportDay` (không còn dùng). Cột ghi chú hẹp của chi tiết: khối số tiền dùng `Wrap` nên số lớn xuống dòng thay vì tràn khi chữ to.
- **Kiểm thử**: thêm test cho phân trang (bộ điều khiển và màn hình), nút khoảng ngày, con mắt và `Xem hóa đơn`, ca và thu ngân trong chi tiết, nút `Khác`; làm hỏng thử 5 chỗ đều bị bắt.

## 2026-12-05: Lịch sử giao dịch dựng lại thành bảng, cùng kiểu Hóa đơn / Ca thu ngân

- **Trang** (`cashier_transactions_view.dart`, `transactions_toolbar.dart`, `transactions_table.dart`, `transaction_detail_panel.dart`): 4 thẻ tổng của cả khoảng (Tổng thu, Tiền mặt, QR chuyển khoản, Số giao dịch; số của Backend, không phải chỉ 100 dòng bên dưới); thanh công cụ có ô tìm, các khoảng có sẵn, chọn ngày, tải lại và nút phương thức **có đếm số** (`Tất cả (3)`, `Tiền mặt (1)`…); bảng Giờ · Mã tham chiếu · Loại · Phương thức · Số tiền chia theo ngày (mỗi ngày có số giao dịch và tổng), dòng chọn được tô màu, dưới bảng là `n giao dịch · tổng` của danh sách đang lọc.
- **Loại** lấy từ Backend: có `billId` là "Bill phiên bàn", có `orderId` là "Đơn hàng", không có thì "—". Khung chi tiết thêm "Thu cho" và ghi chú "Phục hồi đối soát" khi `recovered`; nút sao chép mã tham chiếu nằm cố định dưới phần cuộn nên không bị đẩy ra ngoài ở cửa sổ thấp.
- Cửa sổ hẹp dưới 620 px của bảng dùng cột gọn (giờ và mã trên một ô); cửa sổ thấp hơn 600 px hoặc chữ to thì cả trang cuộn. Cửa sổ nhỏ chọn một giao dịch thì chỉ hiện chi tiết, có nút quay lại. Đọc cùng khoảng ngày với Báo cáo nên hai trang không lệch nhau; vẫn chỉ đọc, không ghi gì.
- Xóa `report_filters.dart` (bộ lọc cũ không còn dùng). Thêm `countOf` cho bộ điều khiển báo cáo và tách `pickReportRange` để thanh Báo cáo và trang này dùng chung.
- **Kiểm thử**: thêm test cho 4 thẻ tổng, số đếm trên nút phương thức, cột Loại, ghi chú phục hồi; làm hỏng thử 3 chỗ đều bị bắt. Bản Backend giả: mỗi giao dịch có `billId` / `orderId` / `recovered` theo thứ tự.

## 2026-12-05: Ca thu ngân và Thông báo dựng lại; mọi trang đều có tiêu đề trang

- **Tiêu đề trang**: Ca thu ngân, Lịch sử giao dịch, Thông báo, Cài đặt dùng `DesktopPageHeader` (tiêu đề, dòng mô tả, ca / làm mới / chuông) thay cho dòng chào "Xin chào…".
- **Ca thu ngân** (`cashier_shifts_view.dart`, `shifts_table.dart`, `shifts_toolbar.dart`, `shift_detail_panel.dart`, `kpi_card.dart`): 4 thẻ về ca bạn đang mở (mã ca, tiền đầu ca, tiền mặt đã thu, dự kiến trong két; chưa mở ca thì nói rõ); ô tìm theo mã ca hoặc thu ngân và 3 nút Tất cả / Đang mở / Đã kết ca; bảng ca (mã, thu ngân, mở lúc, kết lúc, tiền mặt, chênh lệch "Khớp / Thừa / Thiếu", trạng thái, thêm "Cần đối soát" khi Backend báo); khung chi tiết có khối tiền đầu ca / đã thu / dự kiến / kiểm đếm / chênh lệch có màu, số giao dịch và danh sách giao dịch trong ca. Cửa sổ rộng dưới 760 px của bảng dùng cột gọn; cửa sổ thấp hoặc chữ to thì cả trang cuộn.
- **Thông báo** (`cashier_notifications_view.dart`, `notifications_list.dart`, `notification_detail_panel.dart`): các nút lọc Tất cả / Chưa đọc / Món sẵn sàng / Xin tính tiền / Dịch vụ có đếm số; danh sách chia theo ngày giờ Việt Nam (Hôm nay, Hôm qua, ngày), mỗi dòng có biểu tượng theo loại, giờ và chấm đỏ cho thông báo chưa đọc; khung chi tiết có nút mở trang xử lý ("Mở Sơ đồ bàn" cho xin tính tiền, "Mở Đơn hàng" cho món sẵn sàng). Backend vẫn chưa cho đánh dấu đã đọc nên app chỉ đọc.
- Không bịa dữ liệu: mọi trường lấy từ Backend (`needsReconciliation`, `difference`, `isRead`, `kind`…); không có mockup nên bố cục theo trang Hóa đơn / Báo cáo.
- **Kiểm thử**: thêm test cho nhóm theo ngày (kể cả qua nửa đêm giờ Việt Nam), bộ lọc và đếm, thẻ ca, chênh lệch trong bảng, ô tìm, ca cần đối soát, chấm chưa đọc, nút mở trang; làm hỏng thử 6 chỗ đều bị bắt. Bản Backend giả: ca đã kết có `countedCash` / `difference` ngay ở danh sách, thêm `shiftNeedsReview`.

## 2026-12-05: Báo cáo: thêm "Giờ cao điểm" và "Két tiền mặt của ca" dưới biểu đồ

- Khung dưới biểu đồ cột trước đây để trống. Thêm `report_insights.dart`: **Giờ cao điểm** (3 giờ thu nhiều nhất, khoảng nhiều ngày thì "Ngày thu nhiều nhất"; kèm số tiền, số giao dịch, thanh so sánh và giao dịch lớn nhất / nhỏ nhất) và **Két tiền mặt của ca** (dự kiến trong két, tiền đầu ca, tiền mặt đã thu của ca đang mở, lấy từ số liệu ca của Trang chủ; chưa mở ca thì nói rõ, không hiện số).
- Giờ cao điểm và giao dịch lớn nhất/nhỏ nhất tính từ tối đa 100 giao dịch Backend gửi, có dòng báo khi khoảng có nhiều hơn. Két của ca không đổi theo khoảng ngày (ca là một kỳ riêng) và ghi rõ QR không nằm trong két.
- Không làm ô "tình hình đơn" vì số đơn chỉ đúng với các đơn đã tải, dễ gây hiểu lầm. Trục biểu đồ có thêm bước 2,5 (835.000đ nay chia 250k thay vì 500k).
- Kiểm thử: 7 test mới (thứ tự và hòa nhau của cột cao điểm, lớn/nhỏ nhất, nhãn giờ, tiêu đề đổi theo khoảng, báo thiếu dữ liệu, két có/không có ca, két không đổi khi đổi khoảng); làm hỏng thử 5 chỗ đều bị bắt.

## 2026-12-05: Trang Báo cáo dựng lại theo mockup (10.webp)

- **Giao diện**: tiêu đề "Báo cáo" có dòng mô tả và cụm ca/làm mới/chuông (`DesktopPageHeader`); thanh chọn khoảng ngày (`report_range_bar.dart`: Hôm nay / 7 ngày / 30 ngày / Tháng này, chọn ngày, tải lại); 4 thẻ số liệu (`report_kpis.dart`) có tỷ lệ tiền mặt/QR và "TB / giao dịch"; biểu đồ cột chồng tiền mặt + QR theo giờ hoặc theo ngày có trục giá trị (`report_charts.dart`); biểu đồ tròn tỷ trọng thanh toán; khung "Giao dịch gần đây" (5 giao dịch mới nhất, nút sang Lịch sử giao dịch). Cửa sổ hẹp xếp dọc.
- **Dữ liệu thật, không tự bịa**: tổng và tỷ trọng lấy từ số tổng của Backend cho cả khoảng. Biểu đồ cột và danh sách gần đây chỉ có tối đa 100 giao dịch mới nhất, có dòng báo khi khoảng dài hơn. Mức tăng/giảm "so với hôm qua / kỳ trước" đọc thêm khoảng ngay trước đó có độ dài bằng khoảng đang xem (chỉ ở trang Báo cáo, `reports.compare`); đọc lỗi hoặc kỳ trước bằng 0 thì không hiện phần trăm, không báo lỗi.
- **Khác mockup, có chủ ý**: nhãn là "Tổng thu đã xác nhận" và "Giao dịch đã thu" (Backend chỉ có khoản thu đã xác nhận, không phải doanh thu thuần, và một hóa đơn có thể có nhiều giao dịch). Không có ô "Tất cả ca hôm nay" vì Backend chưa chia khoản thu theo ca (QR vốn không thuộc ca). Không có "Món bán chạy" vì báo cáo khoản thu không có món; thay bằng "Giao dịch gần đây". "Xuất báo cáo" thành "Sao chép báo cáo": app chưa có chỗ lưu file, nên chép CSV (tổng + giao dịch) vào bộ nhớ tạm để dán vào Excel.
- **Bộ lọc phương thức** chỉ còn ở Lịch sử giao dịch; biểu đồ trang Báo cáo không còn theo bộ lọc đó (trước đây đổi bộ lọc ở trang khác sẽ làm biểu đồ lệch mà không thấy).
- **Kiểm thử**: 18 test mới/sửa trong `desktop_reports_test.dart` (tách tiền mặt/QR theo cột, % tỷ trọng, so sánh kỳ trước đúng độ dài và chỉ đọc khi bật, dấu của % thay đổi, CSV, trục 1/2/2.5/5, vừa khung ở 3 cỡ cửa sổ với chữ x1.6); làm hỏng thử 6 chỗ đều bị bắt. Bản Backend giả có thêm `earlierCollectionRows`.

## 2026-12-05: Hủy hết đơn của bàn thì bàn không còn hiện "Có khách"

- **Nguyên nhân (đọc mã Backend)**: hủy đơn không đóng phiên bàn. Phiên chỉ đóng khi nhân viên bấm Đóng phiên với bill đã thanh toán, hoặc tự hết hạn sau vài giờ **chỉ khi phiên chưa từng có đơn nào**. Phiên mà mọi đơn đã bị hủy thì có đơn trong phiên nên không tự hết hạn, và nhân viên cũng không đóng được (Backend đòi bằng chứng thanh toán / xác minh bill). Bàn có phiên mở nên Backend báo "Occupied", app cũng coi là "Có khách" mãi. Đây là giới hạn của Backend; app không sửa được Backend.
- **Cách xử lý ở app**: danh sách phiên của Backend có số đơn còn sống (`orders`, không tính đơn đã hủy). `MainTableSession.orderCount` đọc số này; khi bằng 0 (`hasNoOrders`) thì bàn được tính là **Trống** ở sơ đồ và bộ đếm "Bàn đang có khách", ở trang Bán hàng bàn hiện là bàn để tạo đơn mới (ô chọn bàn không ghi "đang có khách", ô "Tạo đơn mới" được chọn), và gọi món mới vẫn dùng đúng phiên đang mở. Khung chi tiết bàn có chip xám "Phiên không còn đơn" và dòng giải thích (`table-empty-session`). Backend không nói số đơn thì giữ như cũ (vẫn "Có khách"), không đoán.
- Việc còn lại thuộc Backend: cho phép đóng (hoặc tự đóng) phiên mà mọi đơn đã hủy và không có tiền phải thu.
- Kiểm thử: 3 test mới (`desktop_tables_test.dart` 2, `desktop_sales_test.dart` 1) cùng ô `s1Orders/s2Orders` ở bản Backend giả; làm hỏng thử 5 chỗ (trạng thái, đếm bàn, ô tạo đơn mới, chip, đọc số đơn) đều bị bắt.

## 2026-12-05: Hóa đơn: nút "In hóa đơn (K80)" cho đơn mang về / tại quầy; dọn bản build cũ

- Chi tiết hóa đơn của đơn mang về hoặc đơn tại quầy có nút "In hóa đơn (K80)" mở bản xem trước K80 có sẵn: "tạm tính" khi chưa thanh toán, "hóa đơn" khi đã thanh toán. Dữ liệu dựng từ đơn, bảng đối soát và giao dịch Backend đang báo (dùng lại `TakeawayReceiptDocument` của Mobile), **không gọi** endpoint biên lai của Backend vì endpoint đó tăng số lần in; chỉ đọc, không ghi gì. Thiếu bằng chứng thanh toán thì hiện lỗi chứ không in bừa. Bản tạm tính chưa có mã QR thanh toán.
- Đơn tại bàn không có nút này (bill thuộc về cả phiên): thay bằng dòng nhắc in ở chi tiết bàn.
- Kiểm thử: 2 test mới ở `desktop_history_test.dart`; làm hỏng thử (nút hiện cho mọi loại đơn, luôn dựng bản tạm tính) đều bị bắt. Toàn bộ `test/desktop` qua (669), 71 test Mobile dùng `MainOrder` qua, `flutter analyze` sạch; không còn TODO, mã chết hay tệp không ai dùng trong `lib/desktop` và `lib/widgets/desktop`.
- Dọn: xóa các bản build cũ `dist/live-session` đến `live-session21`, `dist/verify-runner` và `build13..22.log` (đều do tôi tạo, dựng lại được). Giữ `live-session22` (để quay lại) và `live-session23`, cùng `aicos-counter-1.0.0-1`, bản demo và tệp zip.

## 2026-12-05: Trang Hóa đơn làm lại theo hình mẫu 9.webp

- Trang có tiêu đề riêng ("Hóa đơn" + dòng phụ) với nút ca/tải lại/thông báo ở cùng hàng (như Bán hàng); lời chào ở đầu trang không còn. Tệp mới `page_header.dart`.
- Thanh công cụ (`orders_toolbar.dart`): ô tìm, ba nút lọc thanh toán có số đơn (Tất cả / Đã thanh toán / Chờ thanh toán, nút đang chọn là viên thuốc nâu), chọn Loại đơn (Tất cả / Tại bàn / Mang về, vẫn hỏi Backend theo loại) và chọn Ngày (Tất cả ngày / Hôm nay / 7 ngày qua, lọc trên các đơn đã tải). Bộ đếm lấy từ các đơn đã tải sau khi lọc ngày và tìm.
- Bảng đơn (`orders_table.dart`): cột Mã HĐ, Bàn / Loại, Thanh toán, Thời gian (giờ trên, ngày dưới), Tổng tiền, Trạng thái (chip xanh "Đã thanh toán", tím "Chờ thanh toán", hổ phách "một phần", xám "hoàn tiền", đỏ "Đã hủy"), biểu tượng xem; hàng cao bằng nhau, hàng đang chọn tô nền. Cửa sổ hẹp (< 620 px bảng) bỏ cột Thanh toán và Thời gian. Dòng chân "Hiển thị N hóa đơn đã tải" và nút "Tải thêm đơn cũ hơn" thay cho phân trang số (Backend phân trang theo "tải thêm").
- Chi tiết (`order_detail_panel.dart`): "Chi tiết hóa đơn #mã" + chip thanh toán, dòng "Bàn S01 • Tại chỗ • Phiên #…", Thu ngân, Thời gian, món "2x Tên (tùy chọn)", Tạm tính / Giảm giá / Tổng cộng, khung "Phương thức: …" (Tiền mặt, QR, Chuyển khoản, Thẻ; "Chưa rõ" khi Backend không nêu, không đoán), danh sách Giao dịch như cũ. Nút "Xem đơn gốc" mở đơn mang về ở mục Đơn hàng hoặc đơn tại bàn ở Sơ đồ bàn.
- `MainOrder` có thêm `paidWith` và `methodLabel` (đọc `paymentMethod` + `paymentProvider`; danh sách của Backend chỉ có provider).
- Cố ý khác hình: không có nút "In hóa đơn (K80)" (chưa có biên lai theo từng đơn; chỉ in được bill của bàn ở chi tiết bàn); không có nút lọc Tiền mặt / QR (danh sách Backend không nói phương thức đáng tin); không có "Khách đưa / Tiền thừa" (Backend không trả); mã đơn là mã thật, không phải #HD1008.
- Cửa sổ thấp (< 560 px): cả trang cuộn thay vì ép bảng.
- Kiểm thử: 6 test mới ở `desktop_history_test.dart` (tiêu đề + nút, chip đếm và lọc, lọc ngày, cột thanh toán và phương thức, tiêu đề thẳng cột + hàng đều, "Xem đơn gốc"); cập nhật các test cũ theo trang mới. Làm hỏng thử 7 chỗ (lọc đã thanh toán, lọc ngày, nhận phương thức, độ rộng cột, nút xem đơn gốc, nhãn "Chưa thu") đều bị bắt.

## 2026-12-05: Đối chiếu các màn mới với mã nguồn Backend (chỉ đọc, không đổi mã app)

- Đơn tại quầy: Backend không có loại này; danh sách đơn không có `Note`, chi tiết đơn có; ghi chú tối đa 500 ký tự. Cách đánh dấu bằng ghi chú và đọc ghi chú từng đơn là đúng với API.
- Mặt bằng bàn: `/floor-plan` có tọa độ bàn nhưng Backend không có `facilities`, nên mặt bằng sẽ không có nhà vệ sinh/quầy bar như hình mẫu cho tới khi Backend bổ sung. Ghi ở mục 30 của `WINDOWS_DESKTOP_PROGRESS_D0_D2.md`.

## 2026-12-05: Bảng "Đơn hàng cần xử lý" ở Trang chủ xếp ngay ngắn lại

- Hàng và tiêu đề cột tách thành `lib/widgets/desktop/home_order_row.dart` (`HomeOrdersHeader`, `HomeOrderRow`), dùng chung một bảng độ rộng cột nên tiêu đề luôn thẳng hàng với dữ liệu.
- Mọi hàng cao bằng nhau (tối thiểu 56), nội dung căn giữa theo chiều dọc; cột Thời gian có giờ ở trên, ngày ở dưới (không còn xuống dòng lộn xộn); mã đơn, bàn/loại và tiền không tràn dòng; tổng tiền và biểu tượng xem căn phải thẳng cột.
- Kiểm thử: 1 test mới ở `desktop_home_test.dart` (chiều cao hàng bằng nhau, mép trái các cột và mép phải Tổng tiền khớp tiêu đề ở 1920 và 1366); làm lệch độ rộng một cột thì test bắt được.

## 2026-12-05: Đơn tại quầy hiện "Tại quầy" (không còn "Mang về") ở Trang chủ và mục Đơn hàng

- Cột "Bàn / Phiên" của Trang chủ, danh sách và chi tiết đơn ở mục Đơn hàng (Hóa đơn) ghi "Tại quầy" cho đơn tại quầy, "Mang về" cho đơn mang về.
- Backend chỉ có loại Takeaway và danh sách không kèm ghi chú, nên `DesktopOrdersController` đọc ghi chú từng đơn mang về một lần (5 đơn một lúc, đơn đọc lỗi thử lại ở lần tải sau) rồi nhớ lại; đơn có ghi chú bắt đầu bằng "Đơn tại quầy" là đơn tại quầy. Đọc xong mới đổi nhãn, nên lúc đầu có thể thấy "Mang về" trong giây lát. Chỉ đọc, không ghi gì.
- Kiểm thử: 1 test mới ở `desktop_home_test.dart`, 1 test mới ở `desktop_history_test.dart`; làm hỏng thử `isCounter` thì cả hai bị bắt. Toàn bộ `test/desktop` qua (660), `flutter analyze` sạch.

## 2026-12-05: Trang chủ chỉnh theo hình mẫu 6.webp; thêm "Tạo đơn tại quầy" vào Thao tác nhanh

- Thao tác nhanh có thêm "Tạo đơn tại quầy" (mở đơn tại quầy, tên khách không bắt buộc).
- Hàng thẻ trên cửa sổ rộng cao bằng nhau (thẻ Đơn hàng cần xử lý không còn hụt xuống so với cột trái; biểu đồ và Hoạt động gần đây cũng vậy).
- Bảng "Đơn hàng cần xử lý" có tiêu đề cột (Đơn hàng, Bàn / Phiên, Trạng thái, Thời gian, Tổng tiền), vạch ngăn nhạt giữa các dòng, nhãn trạng thái có màu: hổ phách khi đang pha, xanh dương khi chờ phục vụ, tím khi đã giao món nhưng chưa thanh toán, xanh lá khi xong. Nút lọc đang chọn là viên thuốc nâu đậm.
- Cố ý giữ khác hình: "Tổng thu đã xác nhận" thay "Tổng doanh thu", "Khoản thu theo giờ" thay "Tổng quan doanh thu" (chỉ là tiền đã nhận, không phải doanh thu thuần); không có "Quét QR tại bàn" và dòng so sánh cùng kỳ vì chưa có dữ liệu từ Backend.
- Kiểm thử: 2 test mới ở `desktop_home_test.dart` cộng 1 đoạn trong test thao tác nhanh; toàn bộ `test/desktop` qua, `flutter analyze` sạch; làm hỏng thử 3 chỗ (đơn tại quầy, màu tím, tiêu đề cột) đều bị bắt.

## 2026-12-05: Trang Bán hàng chỉnh theo hình mẫu 7.webp; ô bàn của đơn tại quầy

- Trang có tiêu đề riêng: bỏ dòng chào, tiêu đề "Bán hàng" kèm ghi chú thanh toán và các nút ca/tải lại/thông báo nằm cùng hàng (cửa sổ thấp chỉ còn tiêu đề và nút).
- Ba ô chế độ (Tạo đơn mới, Gọi thêm món, Đơn tại quầy/mang về) chuyển lên đầu cột món, thành tệp `sales_mode_tiles.dart`; thanh bàn còn ô chọn bàn, nhãn phiên và các thông tin phiên có vạch ngăn.
- Ô tìm món ghi "Tìm món (ví dụ: Latte, Matcha, Bánh...)"; danh mục là viên thuốc nâu đậm khi chọn.
- Đơn tại quầy: ô chọn bàn ghi "Tại quầy" (trước đó ghi "Mang về", rồi "Bàn mang về" và người dùng báo vẫn sai).
- Chưa làm (cần dữ liệu hoặc hỗ trợ của Backend): ảnh món, bộ đếm số lượng ngay trong giỏ, ô mã ưu đãi.
- Kiểm thử: 3 test mới ở `desktop_sales_test.dart`; toàn bộ `test/desktop` qua, `flutter analyze` sạch; làm hỏng thử 2 chỗ (dòng chào, dấu tick danh mục) đều bị bắt.

## 2026-12-05: "Tạo đơn tại quầy" là loại đơn riêng, tên khách không bắt buộc

- Theo yêu cầu người dùng: nút "Tạo đơn tại quầy" ở mục Đơn hàng mở một đơn khác đơn mang về. Màn Bán hàng ghi "Đơn tại quầy · tên khách không bắt buộc", ô tên ghi "Tên khách (không bắt buộc)", gửi được khi để trống tên. Đơn mang về vẫn bắt buộc tên.
- Backend chỉ có Tại bàn, Mang về và Giao hàng, nên đơn tại quầy được gửi như đơn Mang về (không gắn bàn) với ghi chú "Đơn tại quầy" (kèm dòng "Tên nhận hàng: …" nếu có tên). Danh sách đọc ghi chú này: có tên thì hiện tên, không có thì hiện "Tại quầy". Muốn Backend phân biệt thật sự thì cần Backend thêm loại đơn.
- Tệp: `desktop_order_controller.dart` (cờ `counter`), `desktop_takeaway_controller.dart` (`counterNote`, `pickupNameFromNote`), `desktop_cashier_controller.dart`, `order_flow.dart`, `order_cart_panel.dart`, `sales_bar.dart`, `cashier_takeaway_view.dart`, `desktop_takeaway_test.dart` (4 test mới). Toàn bộ `test/desktop` qua, `flutter analyze` sạch; làm hỏng thử 3 chỗ (tên bắt buộc, ghi chú, đọc ghi chú) đều bị test bắt.
## 2026-12-05: Thanh bên: "Đơn mang về" đổi tên thành "Đơn hàng"

- Theo yêu cầu người dùng và hình mẫu: mục thứ tư của thanh bên (và chip ở màn hẹp) gọi là "Đơn hàng". Nội dung mục không đổi (vẫn là các đơn mang về); chữ chỉ dẫn ở giỏ hàng "ở mục Đơn hàng" sửa theo.
- Tệp: `desktop_cashier_controller.dart`, `order_cart_panel.dart`, `desktop_frame_test.dart`. Toàn bộ `test/desktop` qua, `flutter analyze` sạch.

## 2026-12-05: Khung chi tiết bàn sửa theo hình mẫu

- Nhãn "Phiên đang mở", tab "Chi tiết đơn (N)", dòng món có cột số lượng, ô "Tổng Bill phiên bàn" và ô ghi chú đứng cạnh nhau, nút "Áp dụng giảm giá", khung chi tiết rộng hơn trên cửa sổ rộng, chú giải ẩn "Ngừng phục vụ" khi không có bàn nào ngừng.
- Tệp: `table_detail_panel.dart`, `table_overview_tab.dart`, `bill_overview_totals.dart` (mới), `order_group_card.dart`, `table_state_style.dart`, `table_action_bar.dart`, `table_map_panel.dart`, `cashier_tables_view.dart`.
- Kiểm thử: toàn bộ `test/desktop` qua, `flutter analyze` sạch. Chi tiết ở mục 29 của `WINDOWS_DESKTOP_PROGRESS_D0_D2.md`.

## 2026-12-05 - Windows desktop: Sơ đồ bàn làm lại theo mockup

- Header toàn chiều ngang thay lời chào, thẻ bản đồ (tab khu + chú thích + chuyển Sơ đồ/Lưới một hàng), sơ đồ to theo bề rộng, ô bàn có biểu tượng và màu theo mockup, khung chi tiết (tab chia đều, giờ căn phải, đơn gom theo mã đơn, nút xếp hàng ghim ở đáy). Mã: table_card.dart, order_group_card.dart (mới), sửa tables_header, table_map_panel, table_floor_plan_view, table_detail_panel, table_action_bar, cashier_main_board, cashier_tables_view; bỏ table_tile.dart.
- 31 test mới (desktop_tables_design_test.dart) + sửa test cũ; 11 đột biến, 10 bị bắt, 1 trang trí. Chi tiết: docs/WINDOWS_DESKTOP_PROGRESS_D0_D2.md mục 28.
- Không commit/push, không đổi Backend/DB.

## 2026-12-05 - Windows desktop: mục Cài đặt

- Thêm mục *Cài đặt* cho Cashier (tài khoản + đăng xuất, kết nối, máy in/thu tiền/yêu cầu chờ, phiên bản). Chỉ đọc dữ liệu app đã có, không gọi Backend. Mã: desktop_settings_info.dart, cashier_settings_view.dart, settings_card.dart; sửa CashierSection, desktop_style.dart, cashier_main_board.dart, desktop_shell.dart.
- 40 test mới (desktop_settings_test.dart) gồm ma trận 5 cỡ × 3 cỡ chữ; 8 đột biến, 7 bị bắt, 1 tương đương. Chi tiết: docs/WINDOWS_DESKTOP_PROGRESS_D0_D2.md mục 27.
- Không commit/push, không đổi Backend/DB.

## 2026-11-30 - Codex: Customer Pickup local commit validation

- Worktree `aicos-mobile-pickup-20261130`, branch `feature/customer-pickup-preorder-20261130`, base `083b7f6`. Only the paths listed in `CODEX_CUSTOMER_PICKUP_COMMIT_HANDOFF_20261130.md` are included.
- Formatter: 18 Dart files, 0 changes. Flutter analyzer: **0 issues**. Full `flutter test --dart-define=AICOS_MAIN_API=false`: **1316 PASS / 10 SKIP / 0 FAIL**.
- Pickup subset: **53 PASS** (Demo 25, Main ordering 9, Main read-only 15, UI 4). Main tests use fake/mock Backend responses; these results are not PostgreSQL/Redis/Gateway or real-provider E2E evidence.
- `AICOS_PICKUP_ORDERING` stays OFF by default; it was not enabled for a runtime build. Pubspec/lock and all tracked Linux/macOS files remain unchanged and are excluded from the commit.
- No push, merge, deployment, migration, aicos-main/Docker access, or implementation of `CUSTOMER_PICKUP_BACKEND_PROPOSAL.md` was performed.

## 2026-11-30 - Codex F1 and Guest R8/R9 commit/push validation

- Backend F1: full integration suite passed on the first run: **831 PASS / 69 SKIP / 0 FAIL**, including **20/20 SessionBillFlowTests**. No flaky-test retry or code edits were needed. Commit: f9e884a096223753b3f6ac531cdc022e4398a1bd; review: https://github.com/KushinoAkira/AICOS-BE/pull/56.
- This Mobile package contains only the five R8/R9 documentation files. Flutter analyze/test and live E2E were **NOT RUN** again for this docs-only publication; historical acceptance evidence remains attributed to the reports below.
- No aicos-main access, operational data changes, migration, deployment or merge was performed in this publication workflow. Generated linux/macos files are excluded.


## 2026-11-29 — Guest/Customer R9: báo cáo sẵn sàng rollout lên `aicos-main` — chưa commit

- Chỉ đọc `aicos-main` (container, tên cờ, đếm bản ghi): Table chưa có bảng `table_facilities` (120/120 bàn đã có tọa độ); Customer dừng, 0 khách; Báo cáo 7 đơn đã trả (419.000đ) so với 23 đơn `Paid` ở Ordering (xác nhận F1 trên dữ liệu thật).
- Đề xuất 5 phase (backup, bản đồ + tiện ích, sửa doanh thu Báo cáo, Customer, điện thoại), mỗi phase cần duyệt riêng và hoàn tác được. Không làm gì lên `aicos-main`.
- **Phase 0 đã làm (người dùng duyệt):** `pg_dump` 5 DB của `aicos-main` (table_reservation, ordering, reporting, customer, kitchen) vào `private-backupsphase0-20261129T162014Z-9afcfb39` kèm SHA-256, khôi phục thử vào PostgreSQL tạm: số dòng từng bảng bằng nhau, PASS. Chỉ đọc `aicos-main`, không container nào bị đổi.
- **Phase 1 đã làm (người dùng duyệt):** build image Table từ `main` `63bc8be`, áp migration thêm bảng `table_facilities` (rỗng), đổi container `aicos-main-table` (giữ bản cũ `...-before-facilities-1204d126`); bản đồ công khai chạy qua Gateway 8081 (3 khu, 40 bàn có vị trí, không lộ QR), các dịch vụ khác nguyên vẹn.
- **Phase 4 đã làm một phần (người dùng duyệt):** app từ `main` trỏ `aicos-main` cài lên OPPO; người dùng xác nhận thấy 3 chi nhánh, bản đồ bàn thật và 31 tiện ích mẫu (cả 3 chi nhánh, vị trí mẫu, ghi chú "(mẫu)"); tạo 2 tài khoản khách thử trên `aicos-main` theo yêu cầu (một trùng email/mật khẩu với tài khoản thử cũ). Chưa đặt món thật; dịch vụ khách vẫn dừng.
- **Phase 3 đã làm (người dùng duyệt):** khởi động lại container `aicos-main-customer` (image cũ khớp DB; DB chưa áp migration `CrmAndLastPaid` nên không đổi image); Gateway tới được, thành viên thử đăng nhập lại có hồ sơ (hạng Member, 0 điểm), `/me/loyalty` và `/me/notifications` trả 200, log sạch.
- **Vòng thật trên `aicos-main` (bàn S14):** khách + thành viên đặt từ điện thoại, nhân viên xử lý trong app Staff, thu tiền mặt một hóa đơn 64.000đ cho hai đơn, đóng bàn; điểm 3 và 3 thông báo thành viên đúng; Báo cáo vẫn 7 đơn đã trả trong khi Ordering có 25 `Paid` (F1 xác nhận trên dữ liệu thật).
- Báo cáo: `GUEST_CUSTOMER_R9_ROLLOUT_READINESS_20261129.md`.

## 2026-11-29 — Guest/Customer R8: nghiệm thu đầy đủ trên stack cô lập — chưa commit

- Dựng lại stack cô lập từ `main` (Backend `63bc8be`, app `3f86185`) gồm cả Reporting; không đụng `aicos-main`, không deploy.
- Kết quả: live Flutter 8/8 PASS (`guest_live`, `guest_live_status` ×3 chạy riêng từng kịch bản trên bàn mới, `member_account` ×2, `member_notifications`, `indoor_map`); `e2e.mjs on` 10/10; `payments_e2e.mjs` 7/7; đối soát Đơn/Thanh toán/Bếp/Báo cáo 5/6.
- **F1 (Backend, ĐÃ SỬA ở worktree riêng, chưa commit; người dùng chọn phương án A):** Báo cáo không ghi nhận thanh toán theo hóa đơn bàn: `ReportPaymentSucceededHandler` chỉ nhận `PaymentSucceededEvent`, mà đường `/internal/session-billing/paid` không phát sự kiện này. DB Báo cáo: 14 đơn, 7 hoàn tất, 0 đã trả; Ordering: 9 đơn `Paid`. Sửa: Ordering phát `PaymentSucceededEvent` cho từng đơn vừa trả với mã thanh toán riêng từng đơn; đối soát chạy lại 6/6, hồi quy `payments_e2e` 7/7 và `e2e.mjs` 10/10.
- Giới hạn cách chạy ghi lại: `guest_live_status_test` cần một bàn mới cho mỗi kịch bản.
- Chưa kiểm: PayOS thật, hoàn tiền, ca thu ngân, nhiều điện thoại, đổi mạng, iOS, `aicos-main`. Báo cáo: `GUEST_CUSTOMER_R8_ACCEPTANCE_REPORT_20261129.md`.

## 2026-11-29 — Guest/Customer R7: bản đồ quán công khai và tiện ích

- **Codex local validation (2026-11-29):** Mobile code/test commit `1cbac5a95120dc74bca0f4fe4dcb845954cae825`; formatter checked 13 files (0 changes); `flutter analyze`: **0 issues**; `flutter test --dart-define=AICOS_MAIN_API=false --reporter expanded`: **1257 PASS / 10 SKIP / 0 FAIL**. No live test rerun, migration, deployment, push or PR creation in this validation. Generated `linux/` and `macos/` changes stay outside the commit.

- Khảo sát: Backend đã có tọa độ bàn theo lưới (đính chính ghi chú "không có tọa độ" ở tài liệu mapping), nhưng sơ đồ chỉ cho Staff (kèm `QrToken`) và chưa có tiện ích. Đề xuất D1–D5 được duyệt "Theo khuyến nghị"; người dùng sau đó yêu cầu cả tiện ích.
- **Backend** (worktree từ `origin/main` `ba0d434`): `GET /api/v1/tables/public/branches/{id}/floor-plan` ẩn danh (không `QrToken`/trạng thái/id bàn; 404 nếu chưa có khu); bảng `table_reservation.table_facilities` + migration `TableFacilities` (chỉ thêm bảng); `/api/v1/tables/facilities` (GET Staff; POST/PUT/DELETE Management); xóa khu xóa tiện ích; `clone` chép tiện ích. `TableTests` 35 PASS (5 mới).
- **Mobile** (worktree từ `origin/main` `0c6aec5`): đọc sơ đồ công khai, mỗi khu một tầng, bàn và tiện ích trên một lưới; `map=true`; bản thật không nói bàn trống/đang dùng, không số phiên bản; "Bạn đang ở đây" khớp theo tên khu. Tests: 1257 PASS / 10 skip / 0 FAIL (`AICOS_MAIN_API=false`), analyze 0 vấn đề.
- **Stack cô lập thật** (Gateway 18090): endpoint không lộ gì, branch lạ 404, migration chạy trên PostgreSQL cô lập, 8 tiện ích mẫu đặt bằng API, `test_live/indoor_map_live_test.dart` 1/1 PASS; điện thoại thật hiển thị bản đồ có tiện ích (người dùng xác nhận "hiện").
- Chưa làm: deploy lên `aicos-main` (cần duyệt riêng vì migration), màn quản lý Web, số phiên bản bố cục. Bàn giao: `CODEX_GUEST_CUSTOMER_R7_COMMIT_HANDOFF_20261129.md`.

## 2026-11-29 — Guest/Customer R6: thông báo (khách cục bộ, thành viên theo hộp thư máy chủ)

- **Codex local commit:** `d9fd11b663a69f6b020e3b569d2caf0cd7c4b315` (17 Dart source/test files, parent `27c26d5`). Formatter checked all 17 files and formatted only `test_live/member_notifications_live_test.dart`. Actual analyzer 0 issues; `flutter test test/customer --concurrency=2`: **407 PASS / 0 SKIP / 0 FAIL**.
- **Publication boundary:** no push/PR, Backend, main WIP, deployment or migration changes. test_live and device E2E were not rerun; phone/live results below are handoff evidence. Docs were kept from this worktree, without copying primary versions; linux/macOS generated files and cashier_shift_summary.dart are excluded.

- Quyết định đã duyệt ("Theo khuyến nghị"): D1 không realtime xuyên bàn (kênh của bàn + đọc lại khi mở tab/quay lại app), D2 thông báo của khách chỉ lưu trên máy này, D3 không khuyến mãi, D4 kiểm trên stack cô lập, D5 không OS push/FCM.
- Hai nguồn không bao giờ hiện lẫn nhau: khách vãng lai → thông báo cục bộ (mỗi trạng thái đơn một lần, bàn đã có lịch sử không bị đổ thông báo cũ); thành viên → `GET /customers/me/notifications`, đọc/đọc hết lạc quan có hoàn lại + báo lỗi khi bị từ chối; đăng xuất/hết phiên → hộp thư rỗng, bàn giữ nguyên; đổi tài khoản không thấy hộp thư người trước.
- Màn hình: ghi chú "chỉ lưu trên máy này" cho khách, ẩn lọc "Ưu đãi" ở Backend thật, lỗi thao tác hiện ngay, tab tự dựng lại khi quyền năng tới.
- Kiểm chứng: `flutter analyze` 0 vấn đề; `flutter test test/customer` 407 PASS; đã cài bản tích hợp lên điện thoại, người dùng thử: khách thấy đủ bước, thành viên thấy "đã pha xong"; sửa 2 lỗi tìm ra trên máy: điểm không cập nhật sau thanh toán (đọc lại điểm), bấm thông báo đơn đã trả báo "không còn hiệu lực" (mở Lịch sử đơn hàng); stack cô lập thật `test_live/member_notifications_live_test.dart` 1/1 PASS (khách thấy "Đã nhận đơn"/"Đang pha chế" qua kênh trực tiếp; thành viên nhận "Đơn đã sẵn sàng" không cần gọi làm mới, rồi "Đã thanh toán"/"Hoàn tất" sau khi thu tiền mặt Bill phiên; đọc/đọc hết khớp máy chủ).
- Phát hiện: Backend không tạo thông báo "đã nhận"/"đang pha chế" cho thành viên (chỉ Sẵn sàng/Đã thanh toán/Hoàn tất); số chưa đọc tính từ 50 thông báo mới nhất, không dùng `unread-count`.
- Đã thử trên điện thoại thật (người dùng xác nhận ổn: thông báo khách/thành viên, chi tiết thông báo, đọc/đọc hết, đăng xuất, điểm). Chưa thử trên `aicos-main`. Bàn giao: `CODEX_GUEST_CUSTOMER_R6_COMMIT_HANDOFF_20261129.md`; kế hoạch `GUEST_CUSTOMER_R6_CONTRACT_AND_PLAN_20261128.md`.


## 2026-11-28 — Guest/Customer R5 + Backend member points: Codex local commits

- Backend local commit: `4b765f69fe0092be59f2c0f6af7d8a8959005d41` on `be/member-points-session-bill-20261128`, parent exactly `de0a19a`. Only SessionBillingEndpoints.cs and SessionBillFlowTests.cs were committed; exact requested message retained. Actual rerun: **823 PASS / 69 SKIP / 0 FAIL**. No schema/migration change.
- Mobile R5 local source commit: `3ad7c3269bd7681113b0597cdf2b109ff4506263` on `mobile/guest-r2-r3-20261125`, parent exactly `cbb5a97`; 19 approved Dart files, including the later history/voucher reload changes. Formatter: 19 files, 0 changes. Analyzer: **0 issues**. Actual `flutter test test/customer --concurrency=2`: **362 PASS / 0 SKIP / 0 FAIL**.
- Test-count correction: the handoff expected 363, but the checked-in source registers 311 baseline cases + 22 member-account cases + 29 member-UI cases = 362. Two baseline cases were renamed to reflect the new login contract, not removed. Both history-refresh regression tests are present and pass. Earlier 361/363 figures are handoff reports; 362 is the individually verified current result. No test was added/removed just to change the count.
- No push or PR creation in this pass. After separate push approval, the Backend branch is intended to open a stacked PR against `be/guest-qr-gate-f-20261127` (PR #53); do not retarget it. R5 remains on the existing Guest branch, not main.
- Original primary Mobile/Backend source and WIP are preserved. linux/, macos/, cashier_shift_summary.dart, payOS/K80/T5, pubspec and native build configuration are outside these commits. Docs use only the new R5/Backend sections of the shared log and the R5 progress update.
- No deployment, migration, seed, new live-account/order/payment test, or runtime credential/feature change. The reported isolated-stack 2/2 and member points 0-to-3 results above are earlier handoff evidence, not rerun by Codex. Full Flutter regression and real-device checks were not rerun.
- Known Backend limit: OrderPaid/receipt/completion events are published after the database commit without a durable outbox. A crash between commit and publication can still lose the notification; this fix neither backfills historic missed points nor closes that durability gap.

## 2026-11-28 — Backend: sửa việc cộng điểm khi thu theo Bill phiên (chưa commit, chưa triển khai)

- Phát hiện từ R5 (điểm vẫn 0 sau khi đơn thành viên Paid): `SessionBillingEndpoints.PaidAsync` của Ordering đánh dấu đơn Paid nhưng không phát `OrderPaidIntegrationEvent`. Sửa trong worktree `C:/Users/ASUS/AppData/Local/Temp/aicos-be-points-20261128` (từ `de0a19a`): sau commit phát Paid/Receipt/Completed cho đúng những đơn lần gọi này vừa trả (replay không phát lại), như `PaymentSucceededHandler`. 3 test mới (fail khi bỏ sửa, pass khi có); Backend toàn bộ **823 PASS / 69 SKIP / 0 FAIL**; trên stack cô lập: thành viên đặt món 35.000đ → bếp → giao → thu tiền mặt Bill phiên → **điểm 0 → 3**, 1 dòng `loyalty_transactions`. Chưa triển khai lên `aicos-main`. Bàn giao: `CODEX_BACKEND_MEMBER_POINTS_COMMIT_HANDOFF_20261128.md`.


## 2026-11-28 — Guest/Customer R5: tài khoản thành viên (đăng nhập, hồ sơ, đơn của tôi, voucher) — chưa commit

- **Duyệt:** người dùng chọn "Theo khuyến nghị" D1–D6 của `GUEST_CUSTOMER_R5_CONTRACT_AND_PLAN_20261128.md`: token chỉ trong bộ nhớ, chưa đăng ký trong app, chưa đổi điểm, chưa xóa dữ liệu, kiểm chứng trên stack cô lập có thêm CustomerEngagement.
- **Nơi làm:** worktree `C:\Users\ASUS\AppData\Local\Temp\aicos-mobile-guest-r5-20261128` (từ `cbb5a97`). Không đổi Backend/DB/Gateway/`aicos-main`.
- **Đã làm:** đăng nhập = login → từ chối tài khoản không phải Customer → select-brand → đọc hồ sơ; làm mới token một lần khi 401 (dùng chung giữa lời gọi song song), refresh bị từ chối → đăng xuất, giữ bàn và giỏ; chỉ checkout mang Bearer thành viên; hồ sơ, điểm, đơn của tôi (bỏ đơn đã hủy), voucher còn dùng được (tiêu đề dựng từ mức giảm); hạng/điểm chưa biết hiện "Chưa cập nhật hạng và điểm" và tự đọc lại; sửa hồ sơ lưu lên máy chủ và hiện lỗi trong sheet.
- **Kiểm chứng:** analyze 0; `flutter test test/customer` 361 PASS (49 test mới: hợp đồng + giao diện 8 viewport × 3 cỡ chữ). **Stack cô lập thật** (Identity + CustomerEngagement + Ordering qua Gateway): `test_live/member_account_live_test.dart` 2/2 PASS (đăng ký, sai mật khẩu, đăng nhập, hồ sơ thành viên mới tới sau vài giây, đặt món bằng QR hiện trong "Đơn của tôi", sửa hồ sơ, đăng xuất rồi đăng nhập lại; refresh xoay token, token cũ và token đã đăng xuất bị 401). Phát hiện: hồ sơ điểm của thành viên mới do Backend tạo chậm vài giây sau select-brand → app đọc lại tới khi có.
- **Lỗi phát hiện khi người dùng thử trên điện thoại (đã sửa):** "Lịch sử mua hàng" báo chưa có đơn dù DB đã có đơn gắn thành viên, vì lịch sử/voucher chỉ tải một lần lúc đăng nhập. Nay đọc lại mỗi lần mở màn, kéo để làm mới và sau khi đặt món; màn Ưu đãi bỏ câu "bản Demo" ở bản thật. DB xác nhận: đơn thử gắn đúng thành viên (`customer_id` khớp), hồ sơ Member 0 điểm.
- **Điểm thưởng sau thanh toán (kiểm 28/11/2026, stack cô lập):** đơn của thành viên thử đi hết bếp → giao → thu tiền mặt Bill phiên, đơn `Completed/Paid` nhưng **điểm vẫn 0** (0 dòng `loyalty_transactions`, 0 dòng `member_orders`). Nguyên nhân phía **Backend**: điểm chỉ cộng khi nhận `OrderPaidIntegrationEvent`, mà luồng Bill phiên (`SessionBillingEndpoints.PaidAsync`) đánh dấu đơn Paid nhưng không phát event này; thương hiệu thử cũng chưa có `loyalty_rules`. Mobile không đổi. Brief: `docs/BACKEND_BRIEF_MEMBER_POINTS_SESSION_BILL_20261128.md`.
- **Chưa kiểm:** điện thoại thật (sau bản sửa); `aicos-main` (dịch vụ khách của nó đang dừng); token hết hạn thật; điểm sau thanh toán; đăng ký, đổi điểm, xóa dữ liệu, thông báo (R6). Bàn giao: `CODEX_GUEST_CUSTOMER_R5_COMMIT_HANDOFF_20261128.md`.

## 2026-11-27 — Guest/Customer: Codex local commit validation (R4 + Gate F)

- Git only: no push, merge, migration, non-plan deployment, runtime change or live business test in this pass. Backend branch starts at c20a77e; both Gate C commits are retained by cherry-pick.
- Backend rerun: 820 PASS / 69 SKIP / 0 FAIL; PostgreSQL/Redis guarded tests remain SKIP. EF offline model check reports no pending changes. Deploy-LocalGuestQr.mjs syntax and --phase plan PASS; no other phase executed.
- Backend commits:
  - `fccb66ae426d4427ce08a90747a6ab2c6801834c feat(ordering): replay-safe table QR checkout, cart version, order lookup by key`
  - `70d50a204c8f60c91493d2f3a90145c007026e56 feat(ordering): guest orders can be paid with the session bill (feature switch, off by default)`
  - `de0a19a2215d4e7e388256db461b2daeea5e8be7 chore(ordering): local guest-QR rollout script (plan/backup/migrate/deploy/enable/rollback)`
- R4 commit: `94e09a83c7a7e80c712c984cce8ec6107e016f31`; 14 approved Dart files only, four files formatted. Analyzer 0; full Demo suite (`flutter test --concurrency=2 --dart-define=AICOS_MAIN_API=false`): 1121 PASS / 10 SKIP / 0 FAIL, including 311 customer tests. Default Main-mode full suite and test_live were not rerun; historical live results below come from the handoff.
- Staff fix on main: `0254c2bd5b4fc7b9edd2f8e278b550a81ed31060`; git add -p selected only addListener, plus the new regression test. Clean-prefix analyzer 0; 29 PASS / 0 SKIP / 0 FAIL. Other payment/transfer hunks remain uncommitted.
- Docs are committed on the guest branch, preserving the newer R2/R3 publication notes. Primary Guest untracked copies are retained and backed up outside Git; no checkout/merge is attempted over them. Before a later merge, compare and move the duplicate copies after backup, then resolve the primary tracked WIP separately.
- Open limits: payment has no immediate OrderChanged hint (REST safety poll 20 s), no new device/network/iOS/payOS-real verification. No production-readiness claim.

## 2026-11-27 — Staff: sửa màn hình đỏ khi bấm back ở màn chi tiết hóa đơn phiên bàn

- **Lỗi (thấy trên OPPO, nối `aicos-main`):** mở chi tiết hóa đơn phiên bàn rồi bấm back → màn đỏ `A MainSessionBillRepository was used after being disposed` (`no_charge_close_card.dart:33`, `initState` → `addListener`). Nguyên nhân: chỗ mở màn dùng `await Navigator.push(...)` rồi `finally { payments.dispose(); }`; `push` hoàn tất ngay khi pop, lúc màn còn chạy hiệu ứng thoát và dựng lại ListView, nên thẻ dựng mới nghe một repository đã hủy. Cùng kiểu có ở `order_session_bill_navigation.dart` (2 nơi), `main_table_detail_screen.dart`, `main_table_action_handler.dart`, `main_order_detail_screen.dart`.
- **Sửa (một nơi):** `MainSessionBillRepository.addListener` bỏ qua khi đã `_disposed` (repository vốn đã chặn `notify`/`refresh` sau khi hủy). Không đụng 4 nơi gọi. Test mới `test/session_bill_disposed_listener_test.dart` (2): đã xác nhận **fail khi bỏ bản sửa, pass khi có**; các test hóa đơn/đóng không tính tiền/hóa đơn Backend vẫn PASS (29). File `main_session_bill_repository.dart` còn nhiều thay đổi chưa commit của luồng thanh toán: chỉ lấy hunk `addListener` khi `git add -p`.


## 2026-11-26 — Guest/Customer: R4 theo dõi đơn thời gian thực (SignalR + REST resync + polling dự phòng) — chưa commit

- **Yêu cầu:** trạng thái đơn của khách tự cập nhật (không cần mở lại/kéo làm mới). Thiết kế đã chọn: tin nhắn SignalR chỉ là **gợi ý** (kênh không có con trỏ bền, có thể mất/lặp tin); mỗi gợi ý khiến app đọc lại Bill của phiên qua REST `GET /api/v1/orders/qr/session/bill` rồi mới đổi UI. Khi kênh đứt thì app tự đọc Bill mỗi 10 giây.
- **Nơi làm:** worktree Mobile `C:\Users\ASUS\AppData\Local\Temp\aicos-mobile-guest-r2r3-20261125` (nhánh `mobile/guest-r2-r3-20261125`), thay đổi chưa commit. Không đổi Backend/DB/Gateway.
- **Mã mới/đổi:**
  - `lib/services/customer/guest_live_channel.dart` (mới): `SignalRGuestLiveChannel` (`/hubs/orders?sessionToken=`, sự kiện `OrderChanged`/`SessionClosed`, tự nối lại, không ghi log URL/token), `GuestLiveWatcher` (gộp gợi ý trong 300 ms, **không bao giờ đọc song song**, đọc bù khi nối lại, polling 10 s khi kênh đứt, đọc an toàn 20 s khi kênh sống, thử mở lại kênh mỗi 30 s), `LiveTiming` để test rút ngắn.
  - `LiveStatus { off, connecting, live, polling }`; `CustomerRepository.liveStatus` + `watchSession(id)` (Demo/Unavailable: không làm gì, `off`).
  - `MainCustomerRepository._resync`: đọc Bill, phát `OrderChangedEvent` chỉ khi trạng thái đổi (id sự kiện duy nhất), `SessionChangedEvent` khi khóa thanh toán đổi, `PaymentChangedEvent` khi Bill thành đã thu. Đọc lỗi thì giữ trạng thái cũ, lần gợi ý/polling sau tự đọc lại.
  - `CustomerContextController`: bắt đầu theo dõi khi vào bàn, dừng khi rời bàn/đổi chi nhánh; `CustomerHub.live`, `onResumed()`; `CustomerOrderController` bỏ qua sự kiện của phiên khác; `CustomerShell` dừng kênh khi thoát khu vực khách, theo dõi lại khi quay vào, và làm mới đơn khi app quay lại foreground; tab Đơn có chip `orders-live-status` (xanh "Trạng thái đơn tự cập nhật" / cam "Mất kết nối trực tiếp, đang tự làm mới mỗi vài giây" / xám "Đang kết nối…"; Demo không hiện).
- **Kiểm chứng:**
  - `flutter analyze`: 0 vấn đề. `flutter test test/customer`: **309 PASS** (12 test live mới trong `test/customer/guest_live_test.dart` với kênh giả: gợi ý → trạng thái đổi, URL hub mang token, gộp 6 gợi ý thành 1 lần đọc, không lùi trạng thái, kênh đứt → polling → live lại, hub không tới được → thử lại, đọc lỗi rồi hồi phục, đóng bàn, Bill bị khóa, rời bàn dừng hẳn, theo dõi cùng bàn hai lần chỉ mở một kênh, Demo không theo dõi).
  - **Hub thật** (stack cô lập, `test_live/guest_live_status_test.dart`, Gateway 18090, `-GuestBillLater true -Billing`): điện thoại ảo là mã app thật (repository + SignalR thật) quét bàn mới, đặt món; barista nhận phiếu qua REST → khách thấy "Đang pha chế" sau **741 ms**, barista chuyển "ReadyForPickup" → khách thấy "Đã pha xong" sau **413 ms**, kênh `live`, test không gọi refresh. Dưới ngưỡng polling 10 s nên là kênh đẩy, không phải polling.
- **Điện thoại thật (OPPO CPH2333, 26/11/2026 08:50–08:52, stack cô lập, bản debug R4):** quét QR bàn mới, đặt 1 món → tab Đơn có chip xanh "Trạng thái đơn tự cập nhật", đơn "Đã nhận đơn". Barista nhận phiếu bằng REST (không chạm điện thoại) → ~3 giây sau ảnh chụp màn hình thấy **"Đang pha chế"**; chuyển ReadyForPickup → thấy **"Đã pha xong"**. Ảnh: `docs/screenshots/guest-customer/r4-real/` (3 ảnh). Chưa kiểm đổi mạng.
- **Nền và khóa màn hình (cùng điện thoại, 08:53–08:54):** (a) bấm Home (app ở nền) → thu ngân giao đơn bằng REST, chờ 20 s, mở lại app → sau ~1 s đơn hiện **"Đã phục vụ"**, chip vẫn "tự cập nhật". (b) khóa màn hình (`KEYCODE_SLEEP`, `mWakefulness=Asleep`) → một khách khác cùng bàn đặt thêm 1 món qua REST và barista nhận phiếu, chờ 20 s, mở khóa → app hiện **đơn mới "Lượt 2" ở "Đang pha chế"**, tạm tính 63.000đ (35.000 + 28.000). Ảnh `4-…` và `5-…` cùng thư mục. **Giới hạn của phép thử:** ảnh chụp sau khi mở lại nên không phân biệt được tin SignalR đến khi app còn ở nền hay `onResumed()` làm mới khi quay lại; kết quả cuối cùng (không lỗi thời) đúng ở cả hai trường hợp.
- **Bổ sung:** 2 test chip UI (311 PASS ở `test/customer`); toàn bộ `flutter test` có 22 test Staff fail (`login_layout_test`, `widget_test`) **có sẵn từ trước** (cũng fail trên `647eec6` không có R4). Kịch bản `hub unreachable` (SignalR thật trỏ cổng chết → polling, chu kỳ 2 s trong test) đã chạy ở 27/11/2026 trên stack cô lập dựng lại: **2/2 PASS** — qua hub: "Đang pha chế" sau 822 ms, "Đã pha xong" sau 464 ms (kênh `live`); hub hỏng: 1855 ms và 2017 ms (kênh `polling`). Analyze 0 vấn đề, `test/customer` 311 PASS. Bàn giao: `docs/CODEX_GUEST_CUSTOMER_R4_COMMIT_HANDOFF_20261126.md`.
- **Vòng đời bàn trên hub thật (27/11/2026, kịch bản thứ ba trong `test_live/guest_live_status_test.dart`, có thu ngân thật):** đặt món → bếp → giao → thu ngân thu **tiền mặt** Bill phiên → thu ngân **đóng phiên**. Kết quả: **đóng phiên** → app khách thấy "đã đóng" sau **~0,5 s** (`SessionClosed` qua hub đúng). **Phát hiện:** khi thu ngân thu tiền, hub **không gửi gợi ý nào** (Ordering không phát `OrderChanged` khi trạng thái thanh toán đổi), nên lần đầu app khách chỉ thấy "đã thanh toán" sau **60,6 s** (đúng chu kỳ đọc an toàn 60 s). Xử lý phía Mobile: đọc an toàn khi kênh sống đổi **60 s → 20 s**; chạy lại → **18,8 s**. Nguyên nhân gốc ở Backend: nên phát `OrderChanged` khi `PaymentStatus` đổi (xem `docs/BACKEND_BRIEF_GUEST_QR_ORDERING_GATE_C_20261125.md`, mục bổ sung); khi đó "đã thanh toán" sẽ về dưới 1 s mà không cần đọc dày hơn.
- **Chưa kiểm:** thiết bị thật (app nền/khóa màn hình, đổi mạng), nhiều khách cùng bàn đồng thời, tin `SessionClosed` thật khi thu ngân đóng phiên (mới qua kênh giả), thông báo đẩy (R6).
- **Tái chạy:** `node scratchpad/ge/live_table.mjs` (tạo bàn mới, ghi `live.json`), rồi `flutter test test_live/guest_live_status_test.dart --dart-define=GE_BASE=... GE_TENANT=... GE_QR=... GE_BARISTA=... GE_BARISTA_PW=...` (chỉ trên stack cô lập).


## 2026-11-26 — Guest/Customer: kiểm Payments với đơn khách thanh toán sau (`GuestBillLater`) trên stack cô lập

- **Câu hỏi:** đơn đặt từ QR bàn mà thu ngân thu tiền sau (công tắc `QrOrdering:GuestBillLater` bật, `PayFirst=false`) có chạy đúng với Bill phiên, giảm giá, hủy đơn, đóng phiên của Payments không? (Rủi ro C1 còn mở sau Gate E.)
- **Cách chạy (cô lập, không đụng `aicos-main`):** PostgreSQL + Redis cô lập (cổng 15434/16381), 6 dịch vụ .NET + Gateway 18090 chạy trên máy từ worktree Gate C (`origin/main` 514ef53 + hai commit `c502939`, `9e11f90`), thêm Payments (15105) và chế độ `-Billing` của `start-services.ps1` theo đúng cờ của harness Backend (`scripts/tests/session-billing-stack.mjs`): `SessionBilling`, `OrderCancellation`, `SessionDiscount`, tiếp nhận bếp (`KitchenAdmission`), khóa máy ngẫu nhiên mới. Mọi request đi qua Gateway.
- **Kết quả: 7/7 PASS** (`payments_e2e.mjs`): S0 đơn khách vào Bar qua đường tiếp nhận mới trước khi thanh toán (`pay_first=f`); S1 Bill phiên của thu ngân chứa đơn khách (tổng đúng 70.000đ), thu **tiền mặt** → đơn thành `Paid`, khách thấy `due=0`, đơn vẫn là đơn khách (không `CashierId`), thu lần hai bị từ chối 409 và chỉ có đúng 1 lần thu `SUCCEEDED`; S2 bàn có đơn POS + đơn khách → **một Bill** (91.000đ), một lần thu thanh toán cả hai; S3 **giảm giá** thủ công được phép với đơn khách và Bill giảm đúng (65.000đ); S4 thu ngân **hủy** đơn khách trước khi thanh toán → Bill chỉ còn 28.000đ, phiếu bếp thành cancelled; S5 thu tiền → Bar nhận phiếu, pha xong, giao, **đóng phiên** thành công; S6 Bill đang thu bằng QR (Mock, đang chờ) → khách đặt thêm bị từ chối 409 (`billing.session_frozen`/`order.cancel_pending`), **giỏ của khách được giữ**, `checkoutLocked=true`, không có đơn thứ hai. Bộ Gate C (10 kịch bản) vẫn **10/10 PASS** trong chế độ Billing.
- **Phát hiện (không phải lỗi sản phẩm):** (1) tài khoản nhân viên do chủ quán tạo có `mustChangePassword=true`; bộ xác minh người thao tác của giảm giá/hủy/thu tiền (đúng thiết kế) từ chối cho tới khi đổi mật khẩu lần đầu (`discount.actor_changed`, `cashier.actor_changed`). (2) QR thanh toán "Mock" chỉ chạy khi môi trường **không phải Production**, `SessionBilling:AllowTestProviders=true` và database tên đúng `aicos_billflow_test`; trên stack thử Payments chạy Development và dùng database tạo trong PostgreSQL cô lập (không có gì ở ngoài stack này).
- **Kết luận cho rủi ro C1:** với `GuestBillLater` bật, đơn khách đi đúng luồng POS cho Bill phiên, giảm giá, hủy, đóng phiên và khóa khi đang thu; không thấy hồi quy.
- **Chưa kiểm:** thu bằng **PayOS thật** hoặc chuyển khoản ngân hàng (chỉ cash + Mock QR); ca thu ngân bắt buộc mở (`CashierShifts`) và báo cáo; hoàn tiền; tách Bill/chuyển bàn với đơn khách; thuế/phí dịch vụ ngoài giá trị 0 của dữ liệu thử; **crash thật** giữa lấy giỏ và lưu đơn (mới mô phỏng); đồng thời nhiều nhân viên; iOS. Không đổi mã nào trong lần kiểm này (chỉ thêm kịch bản/script).
- **Tái chạy:** thư mục ghi chú phiên `gate-e/`: `start-services.ps1 -GuestBillLater true -Billing`, `payments_e2e.mjs`, `e2e.mjs` (cần `GE_GATEWAY=18090`); cần `make_env.js` + `ge.env` (secret ngẫu nhiên, không kèm giá trị), `seed.json` do `e2e.mjs` tạo ở lần đầu, và database `aicos_billflow_test` (xem mục Phát hiện) cho S6.

## 2026-11-26 — Guest/Customer: Codex commits and validation

- Mobile hotfix `c84b7dcca8955332ea3afed56e2c9152d20ff65c`: analyzer 0 issues and 236 customer tests PASS on a clean main-prefix worktree; pushed to main with approval. The original main working files remain byte-identical, including payOS/K80/T5/pubspec WIP.
- Mobile R2/R3 `6052f709e868dde951fd8cf7369efbf5922d3f35`: clean-worktree full Demo suite 1107 PASS / 10 SKIP / 0 FAIL, analyzer 0 issues; Main-mode isolation 3 PASS. Feature stays on `mobile/guest-r2-r3-20261125`.
- Backend core `c502939e648347c0d9bf2c122cf2a1287bd6ebb9`, GuestBillLater `9e11f90e37e0d1fe2928365b99f167f283312678`: full regression 798 PASS / 69 SKIP / 0 FAIL (handoff count 794 is stale); TRX has 20 idempotency cases, 4 GuestBillLater cases and 29 legacy QR cases. Clean core-prefix filter regression: 68 PASS / 2 SKIP. Feature stays on `be/guest-qr-gate-c-20261125`, default switch OFF.
- Initial concurrent runners were interrupted during low memory/tool-host loss and are not counted as PASS. Final results above come from completed sequential reruns, with logs/TRX outside Git.
- Only approved Guest docs/evidence and Guest log hunks are published. No migration, DB write, runtime deployment, new PR or feature merge to main. The new EF column must be expanded before deploying the Backend feature, even while its business switch is OFF.
- NOT RUN in this publication task: test_live, PostgreSQL/Redis E2E, physical camera/iOS checks, real payment or Payments/session-close E2E. Those remain separate rollout gates; earlier device/isolated-stack evidence is the handoff history.

## 2026-11-25 — Guest/Customer: kế hoạch nối Backend và đồng bộ theo main

- Tạo `docs/CLAUDE_GUEST_CUSTOMER_BACKEND_SYNC_PLAN.md`, cập nhật phần đầu mapping G9; chỉ lập kế hoạch, chưa code adapter hoặc gọi API. Xác minh BE GitHub main `514ef53` bằng `git ls-remote`, phân biệt BE gốc `98c2783`, worktree main + WIP và nhánh publish T7 `c20a77e`; sáu file contract quan trọng khớp committed main.
- Bổ sung endpoint đã có: chi nhánh active public và Customer `/orders/mine`. Xác định P0 QR `PayFirst` không khớp UI khách không thanh toán trên app; shared cart khác Demo; atomic take chưa bảo đảm idempotency/crash recovery; projection Bill cần đối soát ledger/freeze. Không dùng Cashier identity để lách điều kiện.
- Kế hoạch R0–R9: baseline, browse-only, QR/auth, cart/checkout, Order/Bill/Serving sync, Customer, notifications, map gaps, E2E cô lập và rollout review. Tách gate duyệt business/BE/schema/camera/storage/test/rollout; realtime dùng invalidation + REST resync; giữ responsive 8 viewport và text scale 1.0/1.3/2.0.
- Không thay đổi Dart/Backend/database/runtime, không migration/deploy/commit/push; giữ WIP. Lượt này chỉ kiểm tra source và tài liệu; chưa chạy lại Flutter/BE tests hay E2E vì chưa triển khai tích hợp. Các số 1056 PASS/10 SKIP và Main isolation 3 PASS là kết quả trước task, không phải chứng nhận Backend mới.

## 2026-11-25 — Guest/Customer: đề xuất quyết định Gate B/C (chỉ tài liệu)

- Thêm `docs/GUEST_CUSTOMER_GATE_B_C_DECISION_PROPOSAL.md`: đọc lại mã `AICOS-BE` (chỉ đọc) để xác nhận P0-A (`Order.PayFirst` tính từ `CashierId`; Bar không thấy đơn PayFirst chưa trả tiền; PayFirst bị từ chối vào phiên unit-billing: `transfer.legacy_session`) và P0-C (checkout QR chưa đọc `Idempotency-Key` dù cột `Order.IdempotencyKey` đã có và dùng cho quầy/pickup). Lập bảng chọn B1/B2/B3 cho người dùng, yêu cầu Backend C1–C8, tiêu chí nghiệm thu và điều kiện mở R2–R4.
- **Không đổi mã Mobile, Backend, DB, Gateway.** Chưa nối checkout QR. Gate B đã được người dùng duyệt theo khuyến nghị (B1-a, B2-a, B3-a) cùng ngày; chỉ ghi nhận trong tài liệu, chưa có thay đổi mã. Gate C chờ Backend; R2 chờ Gate D + E.

## 2026-11-26 — Guest/Customer: Gate D + R2/R3 (quét QR thật, giỏ chung theo bàn, đặt món idempotent) — chạy trên stack cô lập

- **Duyệt:** người dùng duyệt "Gate D + R2/R3" và ủy quyền mở khóa. Giữ giới hạn: stack cô lập, không apply schema/deploy lên môi trường đang dùng. Chưa commit.
- **Nơi làm:** worktree Mobile `C:\Users\ASUS\AppData\Local\Temp\aicos-mobile-guest-r2r3-20261125`, nhánh `mobile/guest-r2-r3-20261125` từ `origin/main` (a020f4e); Backend ở worktree `be/guest-qr-gate-c-20261125` (xem mục Gate C/E). Patch dự phòng ở thư mục ghi chú phiên.
- **Gate D (đã chạy):** thư viện `mobile_scanner ^7.5.0` (chỉ thêm 1 dòng `pubspec.yaml` + lock + file đăng ký plugin Linux/macOS do `flutter pub add` sinh ra); quyền `CAMERA` + `uses-feature camera required=false` (Android), `NSCameraUsageDescription` (iOS). `TableQrContent.parse`: nhận URL in trên bàn (`<QrBaseUrl>/<token 32 hex>`) hoặc token trần, **chỉ lấy token, không bao giờ dùng host của QR làm địa chỉ API**; chuỗi khác (Demo, Wi-Fi, scheme lạ, quá dài) bị từ chối không gửi request. Token phiên bàn lưu **trong bộ nhớ** (không ghi đĩa/không log), mở lại app phải quét lại. Không có camera/không cấp quyền → nhập tay/dán mã.
- **R2:** `QrScannerPage` (camera toàn màn hình, bỏ qua QR lạ kèm gợi ý), nút "Quét mã QR bằng camera" ở tab Quét (chế độ thật; Demo giữ mã mẫu); sau khi quét thành công **vào thẳng tab Menu**, tiêu đề ghi rõ "Bàn X · khu · chi nhánh" và thông báo "Đã nhận bàn … Chọn món để đặt" (theo yêu cầu người dùng, áp dụng cả Demo).
- **R3:** `MainCustomerRepository` mở rộng: `refreshCapabilities` (chỉ bật đặt món khi server báo đủ `idempotentCheckout`, `cartVersion`, `orderByKey`, `cartUpsert` **và** `guestBillLater`; ngược lại giữ browse-only), `resolveQr`, `refreshSession`, giỏ chung (`sharedCart`, upsert tuyệt đối, đặt số lượng theo `lineId`), `submitOrder` (header `Idempotency-Key`, `cartVersion`), `findOrderByKey`, `bill`; lỗi ánh xạ theo `errorCode` ổn định (không hiện body thô); checkout gặp mạng/timeout/5xx = kết quả **chưa rõ** → khóa giỏ, khôi phục bằng `findOrderByKey`, không bao giờ gửi đơn mới. `CustomerOrderController` chế độ `sharedMode`: giỏ là giỏ của bàn trên server, mọi thay đổi gửi lên server (đọc lại giỏ ngay trước khi ghi để không đè thay đổi của máy khác), checkout gửi `cartVersion` đã xem; giỏ đổi giữa chừng → từ chối, hiện lại giỏ thật, key mới. Giao diện: "Giỏ hàng của bàn" + ghi chú "mọi người cùng bàn thấy và sửa", thông báo lỗi đồng bộ, tự làm mới khi mở và mỗi 5 giây. Demo giữ nguyên giỏ riêng trên máy.
- **Lỗi thật tìm và sửa trong lúc làm:** (1) **`origin/main` không biên dịch được**: code khách đã commit dùng `hourMinute` mà hàm này chỉ có trong thay đổi chưa commit của người khác (`lib/utils/display_formatters.dart`); nhánh này thêm đúng đoạn đó (giống hệt bản WIP để gộp không xung đột). (2) Tab Quét/Đơn hàng kiểm capability trong `build` nên không tự bật khi capability đến muộn → bọc `ListenableBuilder`. (3) Nút camera tràn 24 px ở 320 dp × chữ 2.0 và dòng "Tạm tính" của giỏ cũng tràn (giá thật lớn hơn Demo) → nhãn co giãn/FittedBox. (4) Hai test Demo giả định vẫn ở tab Quét sau khi quét → cập nhật; hai test R1 "chỉ 2 GET" cập nhật vì có thêm hỏi capabilities.
- **Test:** `table_qr_content_test` (4), `main_table_ordering_repository_test` (28), `table_ordering_flow_test` (18, controller thật + repository thật + Backend giả có trạng thái `table_ordering_fixtures.dart`), `table_ordering_ui_test` (11, gồm ma trận 320×568 ×2.0 / 390×844 ×1.3 / 844×390 / 1280×800). Thử phá (không gửi `cartVersion`) → đúng 2 test bắt được. `test_live/guest_live_test.dart` (opt-in, chỉ chạy khi có `--dart-define=GE_BASE/GE_TENANT/GE_QR_A`, **chỉ dùng với stack cô lập**).
- **Kiểm chứng trên Backend cô lập (PostgreSQL + Redis thật, Gateway thật chạy trên máy):** (a) kịch bản Gate C qua Gateway 10/10 PASS; (b) client Dart thật qua Gateway: quét bằng URL in thật, hai "điện thoại" cùng bàn thấy cùng giỏ, giỏ đổi giữa chừng → từ chối, đặt đúng 1 đơn, cùng key → cùng đơn, hóa đơn khớp, khách không thanh toán; PostgreSQL xác nhận 1 đơn `guest_bill_later=t`, `cashier_id` null, khóa `qr:`, 3 ly; (c) **điện thoại OPPO CPH2333 thật**: camera quét mã in thật của bàn → "Bàn P12030B · GE area · GE branch · Đang mở"; thêm GE Latte vào "Giỏ hàng của bàn", đặt món thành công; PostgreSQL: đơn Pending/Unpaid, `guest_bill_later=t`, không cashier, phiếu bếp `pay_first=false`, **đơn có trong hàng đợi Bar trước khi thanh toán**; bản "vào thẳng Menu" quét bàn P52773C → Menu hiện "Bàn P52773C · GE area · GE branch".
- **Chưa kiểm / giới hạn:** chỉ stack cô lập (Docker chỉ PostgreSQL + Redis, dịch vụ .NET + Gateway chạy trên máy từ worktree Gate C); **chưa chạy Payments** (thu ngân thu Bill phiên, hủy đơn, giảm giá với đơn `guest_bill_later`); SignalR chưa nối (giỏ/đơn làm mới khi mở + mỗi 5 s cho giỏ); token phiên chỉ trong bộ nhớ; thông báo, đăng nhập khách, bản đồ vẫn "chưa khả dụng"; công tắc `QrOrdering:GuestBillLater` mặc định **tắt** trên Backend thật và cần duyệt triển khai + migration `20261125135904_OrderingGuestBillLater` (chưa áp ở đâu ngoài stack cô lập). Cú bấm nhầm vào nút đăng nhập nhân viên trên điện thoại (ngày 25/11) đã báo cho người dùng; máy còn đăng nhập thu ngân Nguyễn Thùy Linh do lần chạy R1.


## 2026-11-25 — Guest/Customer: Gate E — kiểm chứng Gate C trên PostgreSQL + Redis thật (stack cô lập)

- **Stack cô lập (không đụng `aicos-main`):** project Docker `aicos-guest-e2e`, container `aicos-ge-postgres` (127.0.0.1:15434) và `aicos-ge-redis` (127.0.0.1:16381), volume riêng, secret ngẫu nhiên tạo mới ngoài repo; 5 dịch vụ .NET (identity, menu, table, order, kitchen) chạy trực tiếp trên máy từ worktree Gate C ở cổng 15101–15107, trỏ về PostgreSQL/Redis cô lập. Không dựng image Docker vì VM Docker chỉ ~3,7 GB và `aicos-main` đã dùng ~1,4 GB. Sau kiểm chứng: `aicos-main` vẫn 10 container, Gateway 8081 trả 200, Postgres của nó không có database `aicosge_*`.
- **Migration chạy thật:** 18 migration của Ordering áp thành công trên PostgreSQL cô lập, gồm `20261125135904_OrderingGuestBillLater` (cột `ordering.orders.guest_bill_later`: boolean, NOT NULL, mặc định false).
- **Dữ liệu test tạo qua API (theo chuỗi của `scripts/tests/barista-stack-flow.mjs`):** SuperAdmin seed → tenant → gói + thanh toán gói → chủ quán → chi nhánh → barista/thu ngân → khu → bàn (qrToken thật) → danh mục → 2 món published.
- **Kết quả — 10/10 PASS ở cả hai chế độ công tắc `QrOrdering:GuestBillLater` (tắt và bật):** capabilities đúng công tắc; replay cùng key → 1 đơn, 201 rồi 200 + `Idempotent-Replay`, `Order.IdempotencyKey` = `qr:` + 32 hex (35 ký tự); **8 request song song cùng key → đúng 1 đơn** (7×200, 1×201); **8 request song song khác key, 1 giỏ → đúng 1 đơn**, còn lại 422 `qr.cart_empty`; mô phỏng crash trên Redis thật (giỏ đã lấy, chỉ còn bản ghi pending) → retry cùng key tạo đơn đủ 3 món, bản ghi pending bị xóa, `by-key` báo `qr.operation_pending` trước đó; `cartVersion` cũ → 409 `qr.cart_changed`, giỏ khôi phục đủ 3 món, 0 đơn; `by-key` 404/400/200 và ẩn với bàn khác; upsert lặp 3 lần giữ nguyên, add vẫn cộng dồn; checkout lỗi (món ngừng bán) khôi phục giỏ và không để pending.
- **Bằng chứng P0-A trên dịch vụ thật:** công tắc tắt → phiếu bếp `pay_first=t, is_paid=f` và **không** hiện trong hàng đợi Bar; công tắc bật → `pay_first=f, is_paid=f` và **hiện** trong hàng đợi Bar trước khi thanh toán (không giả `CashierId`).
- **Lỗi thật tìm ra và đã sửa:** bản ghi pending có trường thiếu/sai kiểu làm `RestoreAsync` ném NullReference → 500. Sửa: đọc/ghi pending dạng Web (không phân biệt hoa thường), kiểm tra hợp lệ (bỏ qua bản ghi hỏng như không có), `RestoreAsync` an toàn với `OptionIds` null; thêm 4 ca test "bản ghi hỏng". Test QR: 53 PASS (29 cũ + 20 + 4 ca mới).
- **Chưa kiểm chứng:** không có Gateway trong stack này (gọi trực tiếp dịch vụ, cùng đường dẫn `/api/v1/...`); không chạy Payments (thu ngân thu Bill phiên cho đơn khách `GuestBillLater`, hủy/giảm giá với đơn này) — cần để chốt rủi ro (2) của mục Gate C; KitchenAdmission outbox (CaptureEnabled) để ở mặc định tắt (đường sự kiện cũ); kill process thật giữa lấy giỏ và lưu đơn chưa làm (mới mô phỏng trạng thái sau crash); Mobile chưa nối.
- **Tái chạy:** script ở thư mục ghi chú phiên `gate-e/` (`make_env.js`, `overlay.yml`, `start-services.ps1`, `e2e.mjs`; không kèm secret). Patch Backend: `be-guest-qr-gate-c-20261125.patch` (cùng thư mục). Worktree: `C:\Users\ASUS\AppData\Local\Temp\aicos-guest-qr-gate-c-20261125` (nhánh `be/guest-qr-gate-c-20261125`, chưa commit).


## 2026-11-25 — Guest/Customer: Gate C phía Backend (worktree riêng, chưa commit)

- **Người dùng duyệt mở khóa** ("tôi là người khóa, bạn mở và làm đi"): coi như duyệt Gate C/D/E để bắt đầu; giữ giới hạn: không apply schema lên database đang dùng, không deploy, không đụng stack `aicos-main` đang chạy (cổng 8081), thao tác ghi chỉ trên stack cô lập.
- **Nơi làm:** git worktree `C:\Users\ASUS\AppData\Local\Temp\aicos-guest-qr-gate-c-20261125`, nhánh `be/guest-qr-gate-c-20261125` từ `origin/main` (514ef53). Không đụng 58 file WIP chưa commit trong cây `AICOS-BE` (nhánh `be/cashier-dashboard-migration-review`). **Đính chính brief:** `origin/main` không có unit-billing (`UnitBilling.cs`, `transfer.legacy_session` chỉ có trong WIP); guard `SessionBillingWriteGuard` đã có ở `SaveChanges` (409 `billing.session_frozen`, mặc định tắt cờ). B3-a (khách không đặt khi phiên của nhân viên) **không áp dụng trên main**: ở main khách tham gia chính phiên bàn do nhân viên mở và dùng chung Bill (có test `Counter_rounds_and_guest_QR_join_one_verified_table_session`); B3 chỉ có nghĩa khi unit-billing vào main.
- **Đã làm (không đổi schema):** C0 `GET /qr/capabilities`; C3 checkout QR nhận `Idempotency-Key` (8–80 ký tự), lưu băm có kèm phiên vào `Order.IdempotencyKey`, cùng key → cùng Order (200 + `Idempotent-Replay: true`), khác ghi chú → 409 `qr.request_key_conflict`, tra lại trong khóa bàn; bản ghi "đang checkout" trong Redis (TTL 30 phút) để retry sau khi process chết giữa `TakeAsync` và lưu Order không mất giỏ; C4 `version` của giỏ (băm nội dung) và `cartVersion` ở checkout → 409 `qr.cart_changed`, giỏ được khôi phục; C5 `GET /qr/orders/by-key/{key}` (200 / 409 `qr.operation_pending` / 404 `qr.operation_not_found`); C6 `PUT /qr/cart/items` upsert số lượng tuyệt đối. Mọi thứ chỉ kích hoạt khi client gửi key/version; client cũ không đổi.
- **Đã làm (có migration, chưa áp dụng ở đâu):** C1 theo B1-a: cột `Order.GuestBillLater` (migration `20261125135904_OrderingGuestBillLater`, thêm 1 cột bool mặc định `false`), `PayFirst` = có phiên và không có thu ngân và **không** `GuestBillLater`; công tắc cấu hình `QrOrdering:GuestBillLater` (**mặc định tắt**): bật thì đơn khách tại bàn có `PayFirst=false` trong `OrderCreated` → Bar thấy ngay, vẫn thuộc Bill phiên, không giả `CashierId`. `capabilities.guestBillLater` phản ánh công tắc. Đơn cũ và khi công tắc tắt: không đổi.
- **Test:** 16 test mới `QrIdempotentCheckoutTests`, 4 test mới `QrGuestBillLaterTests` (EF InMemory, không chứng minh đồng thời PostgreSQL); 29 test `QrOrderTests` cũ vẫn PASS; toàn bộ `AICOS.Services.IntegrationTests` trước C1: 790 PASS / 69 SKIP / 0 FAIL. Thử phá (bỏ tra key) → test bắt được.
- **Chưa làm / rủi ro:** (1) chưa chạy trên PostgreSQL thật (đồng thời, advisory lock, chỉ mục) — cần Gate E; (2) chưa rà đủ ảnh hưởng của `PayFirst=false` lên Cancellation/Discount/Payment (các nhánh này sẽ coi đơn khách như đơn POS khi công tắc bật) — cần test nhiều dịch vụ trên stack cô lập; (3) kiểm tra `qr.operation_pending` chỉ biết "đang xử lý hoặc process đã chết"; (4) chỉ mục unique `(TenantId, CustomerId, IdempotencyKey)` không chặn trùng với khách ẩn danh (CustomerId null), dựa vào khóa bàn; (5) migration chưa chạy thử trên DB cô lập.

## 2026-11-25 — Guest/Customer: brief Backend cho Gate C (chỉ tài liệu)

- Thêm `docs/BACKEND_BRIEF_GUEST_QR_ORDERING_GATE_C_20261125.md` cho người/đội phụ trách Backend: quyết định Gate B đã duyệt, hiện trạng có dẫn chứng `file:dòng` (đọc lại `QrOrderEndpoints.CheckoutAsync`, `QrCart`, `Order.PayFirst`, `UnitBilling`, `EnsureCanAddRoundAsync`), yêu cầu C0–C8, nghiệm thu 10 mục, cam kết phía Mobile, 6 câu hỏi.
- Phát hiện mới so với đề xuất trước: (1) `TakeAsync` xóa giỏ trước khi Order được lưu ⇒ crash giữa chừng làm **mất giỏ không có Order**; `RestoreAsync` cộng dồn nên không idempotent; (2) `qr.cart_empty` dùng chung cho "giỏ trống" và "đơn đã gửi" nên client không phân biệt được; (3) nếu đơn khách thành `PayFirst=false` thì guard `transfer.legacy_session` (chỉ chạy khi `PayFirst`) không còn tự chặn phiên nhân viên ⇒ cần guard tường minh cho B3-a, và phải xem `UnitBilling.cs:60` có gom đơn khách không; (4) `PUT /qr/cart/items/{lineId}` đã là set-state nhưng `lineId` do server tính nên không dùng được cho dòng mới ⇒ đề xuất upsert tuyệt đối; (5) `EnsureCanAddRoundAsync` chỉ xét "tất cả đã trả", không xét freeze/barrier của SessionBilling.
- Không đổi mã Mobile, Backend, DB, Gateway. Source audit, chưa chạy runtime.

## 2026-11-25 — Guest/Customer R1: kiểm tra payload trên Gateway thật (chỉ đọc)

- **Phạm vi:** 4 request GET ẩn danh tới Gateway local `127.0.0.1:8081` (Docker do người dùng bật; tôi không bật/đổi container hay database): 1 lần `identity/branches/active?tenantCode=aicos-cashier-local` và menu công khai của 3 chi nhánh. Không token, không POST/PUT/DELETE.
- **Kết quả:** HTTP 200 cả 4. Chi nhánh: 3 chi nhánh Active (Hồ Con Rùa Q.3, Nguyễn Huệ Q.1, Phan Xích Long); `phone/openingTime/closingTime` đều null, `address` null hoặc chuỗi dữ liệu mẫu "Dữ liệu mẫu phát triển AICOS" → app hiển thị đúng "Chưa cập nhật" cho phần null. Menu: 50 món / 6 danh mục (Cà phê 10, Trà & Trà sữa 12, Đồ uống khác 8, Đồ ăn 9, Bánh ngọt 6, Combo 5), 132 nhóm tùy chọn (kind Size/Sugar/Ice/Topping/Other), tiền toàn số nguyên, `branchId` khớp; payload ≈106 KB, lần gọi đầu 2,2 s (lạnh), các lần sau ≈0,1 s.
- **Phát hiện:** (1) **không món nào có `imageUrl`** (50/50 null) nên chưa kiểm được ảnh thật, mới có test với data URL/link giả lập; (2) menu **giống hệt nhau cho cả 3 chi nhánh** (cùng id danh mục/món) — catalog dùng chung; (3) chi nhánh chưa có giờ/SĐT thật nên màn Hỗ trợ sẽ toàn "Chưa cập nhật".
- **Parse bằng mã app:** payload thật được đưa qua `MainCustomerRepository` (MockClient phát lại đúng JSON thật; test tạm đã xóa, không nằm trong repo): 3 chi nhánh + 50 món parse đúng, nhóm tùy chọn đủ (món đầu 4 nhóm).
- **UI trên thiết bị thật (OPPO CPH2333, `flutter run` Main mode, `AICOS_MAIN_BASE_URL=http://127.0.0.1:8081` qua `adb reverse` của `scripts/run-local.ps1 -PrepareOnly`):** "Tiếp tục với tư cách khách" → Trang chủ hiện chi nhánh thật "Hồ Con Rùa (Q.3)", thẻ "Đặt món bằng QR chưa khả dụng", không có "Món nổi bật", chuông, giỏ; tab Menu "Thực đơn của Hồ Con Rùa (Q.3)" với chip danh mục thật (Tất cả, Cà phê, Trà & Trà sữa, …) và món thật (Americano đá 32.000đ, Bạc xỉu, …) hiển thị ô emoji vì chưa có ảnh; sheet món hiện nhóm tùy chọn thật (Size M +0đ / Size L +8.000đ, đường, đá, topping); bấm "Thêm vào giỏ" → hộp "Chưa khả dụng — Đặt món bằng QR chưa khả dụng ở bản kết nối Backend thật…". Ảnh ở `docs/screenshots/guest-customer/r1-real/` (00–04). Không quét QR/không tạo đơn/không POST nào; không đăng nhập (ô đăng nhập Staff không được đụng).
- **Không kiểm:** log phía Gateway (không đọc), ảnh món thật (Backend chưa có), đổi chi nhánh trên máy, tab Quét/Đơn hàng/Thông báo/Cá nhân trên máy (đã có widget test). Máy hiện đang cài **bản Main** của cùng package (bản Demo cũ đã bị thay); tiến trình `flutter run` đã dừng.
- File test tạm đã xóa; không đổi mã nào khác.

## 2026-11-25 — Guest/Customer R1: nối chi nhánh + menu thật (browse-only, Gate A đã duyệt)

- **Phạm vi:** chỉ hai GET ẩn danh, chỉ đọc: `GET /api/v1/identity/branches/active?tenantCode=` và `GET /api/v1/menu/public/branches/{id}/menu`. Không token/cookie/`X-Table-Session`; không scan QR, giỏ, checkout, thanh toán, bill-request, thông báo, đăng nhập, bản đồ. Giữ Demo Mode và WIP Staff/payOS. Không đổi Backend/DB/Gradle/dependency, không commit/push.
- **Mã mới:** `lib/repositories/customer/main_customer_repository.dart` (`MainCustomerRepository`, transport `MainBackendClient` riêng; các hàm chưa nối ném "chưa khả dụng", không trả dữ liệu giả); `lib/repositories/main_branch_menu_parser.dart` (parser thuần tách khỏi `MainProductCatalogRepository`, hành vi Staff không đổi); `CustomerCapabilities` (Demo = tất cả, Main R1 = chỉ browse, Unavailable = không gì).
- **Điều chỉnh:** `CustomerBranch` address/hours/phone nullable ("Chưa cập nhật", bỏ hotline cứng `1900 8888` khỏi sheet Hỗ trợ — Demo vẫn hiện số từ fixture chi nhánh); `CustomerRepository.catalog({branchId})`; `CustomerCatalogController` nay gắn với chi nhánh đang chọn: danh mục động theo Backend (chip theo `categoryId`), đổi chi nhánh → tải menu mới, bỏ response muộn của chi nhánh cũ, gộp request đang chạy; `CustomerHub.forApp()` ở Main dùng `MainCustomerRepository` (URL gateway sai → `UnavailableCustomerRepository`, **không** rơi về Demo).
- **UI Main (theo capability, từng mục):** Home ẩn "Món nổi bật" (chưa có contract), ẩn chuông/giỏ, thẻ "Đặt món bằng QR chưa khả dụng" thay thẻ quét; Tiện ích Bản đồ/Ưu đãi → hộp "Chưa khả dụng"; Menu theo danh mục động, không nhãn "Tạm hết" (server chỉ trả món còn bán); thêm giỏ → "Đặt món bằng QR chưa khả dụng" (không lưu lựa chọn, không dẫn sang quét); tab Quét QR / Đơn hàng / Thông báo hiện "chưa khả dụng"; đăng nhập khách → "chưa khả dụng"; menu hiện lỗi chi nhánh có nút thử lại thay vì spinner vô tận. `ProductThumb` hiển thị ảnh http(s) và **data URL base64 ≤ 500.000 ký tự** (giải mã một lần), đường dẫn tương đối/scheme lạ/ảnh hỏng → ô emoji.
- **Sửa nhỏ file chung:** `lib/widgets/create_order/customization_options.dart` (gợi ý "*Bắt buộc chọn 1" nay bị chặn tối đa 60% bề rộng hàng và tự xuống dòng thay vì tràn 4 px ở 320 dp × chữ 2.0; khi còn đủ chỗ bố cục Staff giữ nguyên (đã thử `Flexible` trước, làm tiêu đề xuống dòng và hỏng `responsive_layout_behaviour_test`, nên đổi cách)).
- **Test mới:** `main_customer_repository_test.dart` (16 contract: request đúng 1 GET/không header bí mật, null fields, giờ, encode tenant, rỗng/trùng id/shape sai, 401/403/404/429/5xx/422/timeout/offline không lộ body, giá nguyên, enum lạ, branchId lệch, mọi hàm chưa nối không phát request), `main_browse_flow_test.dart` (Home/Menu/tab/branch switch/ảnh/lỗi-thử lại, request log chỉ 2 route, ma trận responsive 8 viewport × 3 text scale), cập nhật `customer_main_mode_test.dart`. Fixture HTTP giả lập đúng contract ở `main_customer_fixtures.dart`.
- **Chưa kiểm chứng:** Gateway/Docker **NOT RUN** (không có stack); kích thước payload thật, dạng `imageUrl` thật và rate limit chưa được đo trên Backend thật. Bằng chứng R1 là test client/HTTP-mock + kiểm tra thiết bị với mock server (ghi rõ trong báo cáo), **không** phải E2E.

## 2026-11-25 — Guest/Customer R0: baseline Backend sync + trình phạm vi R1 (chỉ đọc)

- Đọc `CLAUDE_GUEST_CUSTOMER_BACKEND_SYNC_PLAN.md` và mục cập nhật 25/11 của mapping. Baseline Mobile chạy lại: analyzer 0 issue; full Demo **1056 PASS / 10 SKIP**; Main-isolation **3 PASS**; Guest/Customer sạch so với `43eda42`.
- Xác minh nguồn BE bằng `git ls-remote` (`514ef53`) và worktree `aicos-payment-main-integration-20261119` (HEAD `514ef53`): năm file branch/public-menu/Gateway trùng HEAD. Không dùng `AICOS-BE` @ `98c2783`. Runtime Gateway **NOT RUN**: Docker Desktop không chạy; không khởi động stack.
- Inventory R1: `GET /api/v1/identity/branches/active?tenantCode=` (anonymous, các trường address/phone/giờ có thể null) và `GET /api/v1/menu/public/branches/{id}/menu` (anonymous, chỉ món còn bán, danh mục động, option group). Phát hiện: `imageUrl` có thể là data URL tới 400.000 ký tự; menu Main không có "Tạm hết"; `MainIdentityRepository.branches` chỉ lấy id/name và đi qua credentials Staff nên không dùng nguyên.
- Báo cáo + đề xuất phạm vi R1 + 4 câu hỏi duyệt: `docs/GUEST_CUSTOMER_R0_BASELINE_AND_R1_SCOPE.md`. Không sửa Dart/BE/Docker/DB, không commit/push, giữ nguyên WIP Staff/payOS.

## 2026-11-25 — Guest/Customer: vẽ lại bản đồ theo thiết kế

- Tab tầng dạng viên thuốc (Tầng 1/2/3, chọn = nâu đặc); tiêu đề "Bản đồ quán"; mặt bằng nền trắng viền nâu đậm; **bàn vuông có 4 ghế** (xanh = bàn trống, cam = đang sử dụng, nâu đậm = bàn của bạn), cây xanh trang trí, lối vào có mũi tên, khu máy lạnh nền xanh nhạt; chú giải "Bàn trống / Đang sử dụng / Khu máy lạnh / Bàn của bạn"; nút + − về mặc định ở góc phải dưới.
- Dữ liệu: `MapTable.occupied` (trạng thái bàn **chỉ là fixture Demo**, chưa có API), `MapFloor.plants`; chi nhánh Q3 thêm Tầng 3 (sân thượng); giãn khoảng cách bàn để ghế không chồng nhau.
- Hành vi giữ nguyên: marker "Bạn đang ở đây" chỉ khi bàn có trong layout, bàn thiếu vị trí → thông báo, zoom 1×–4× độc lập scroll, chip tiện ích vẫn là cách thao tác đủ lớn.
- Test bản đồ cập nhật (3 tầng ở Q3; 33 test PASS, 8 viewport × 3 text scale). Ảnh render G4 chụp lại.
- Còn khác thiết kế: mặt bằng là fixture tự vẽ (không phải bản vẽ thật của quán), chưa có dữ liệu trạng thái bàn thật.

## 2026-11-25 — Guest/Customer: làm lại UI theo bản thiết kế mới (không có thanh toán trên app)

- **Nguồn:** ảnh thiết kế do người dùng gửi (Trang chủ, Indoor Map, Menu, Tùy chỉnh món, Giỏ hàng, Đặt món thành công, Đơn hàng, Chi tiết đơn, Thông báo, Cá nhân Guest/Customer). Ghi chú trên ảnh: bỏ hoàn toàn màn hình/tính năng thanh toán trên app; giữ tạm tính và trạng thái phiên bàn; thanh toán do thu ngân thực hiện tại quầy. **Thay thế** mục "khách chỉ gọi nhân viên" ngay bên dưới: không còn nút gọi nhân viên, chỉ còn dòng hướng dẫn "Khi muốn thanh toán, vui lòng báo nhân viên tại quán".
- **Trang chủ:** logo + "Xin chào" + chi nhánh có mũi tên đổi + chuông (chấm đỏ khi có thông báo chưa đọc) + giỏ có badge; hero "Một chút cà phê, một chút bình yên." + "Khám phá menu →"; thẻ "Quét QR tại bàn – Để bắt đầu đặt món" (hoặc thẻ bàn hiện tại có nút Bản đồ); Tiện ích 4 nút tròn (Bản đồ quán, Ưu đãi → Thông báo/Ưu đãi, Chi nhánh, Hỗ trợ); "Món nổi bật" + "Xem tất cả ›" (thẻ dọc). Bỏ carousel banner và danh sách ưu đãi trên Home.
- **Menu:** danh sách dạng dòng (ảnh, tên, giá, nút +), 1 cột điện thoại / nhiều cột màn rộng. **Ảnh món:** `ProductThumb` dùng `Product.imageUrl` nếu catalog có, nếu không dùng ô màu theo danh mục + emoji (fixture Demo chưa có ảnh thật — cần asset/URL ảnh để giống thiết kế hoàn toàn).
- **[ĐÃ HOÀN TÁC theo yêu cầu người dùng]** Trang chi tiết món mới đã bỏ; luồng khách dùng lại sheet tùy chỉnh cũ (`ProductCustomizationSheet`, cờ `restoringDraft`). Mô tả dưới đây chỉ còn để tham khảo thiết kế. **Chi tiết món (trang riêng, đã bỏ):** hero, tên, giá, mô tả, Size / Đường (0–100%) / Đá (Không/Ít/Vừa/Nhiều) dạng chip, Topping dạng chip, Ghi chú, bộ đếm và "Thêm vào giỏ – giá" (thay `ProductCustomizationSheet` của Staff cho luồng khách; `restoringDraft` không còn dùng ở luồng khách). Không có nút yêu thích (chưa có chức năng).
- **Giỏ hàng:** ảnh món, bộ đếm −/+, sửa/xóa, "Ghi chú cho đơn hàng" (mới: `GuestOrder.note`, `CustomerOrderController.orderNote`, tham số `note` của `submitOrder`), "Đặt món (tổng)"; bỏ hộp xác nhận trung gian. Sau khi đặt: trang **"Đặt món thành công!"** (mã đơn, Bàn, Tạm tính, lời nhắn báo nhân viên, "Theo dõi đơn hàng"/"Về trang chủ"). Đã sửa lỗi sheet giỏ không đóng khi mở trang thành công, và snackbar che nút "Thêm vào giỏ" sau khi quét QR.
- **Đơn hàng:** tab "Đang xử lý | Lịch sử" (Lịch sử: Customer thấy đơn cũ, Guest được mời đăng nhập), thẻ đơn có ảnh món + chip trạng thái ("Đã nhận đơn / Đang pha chế / Đã pha xong / Đã phục vụ"), thẻ Tạm tính + trạng thái phiên + ghi chú báo nhân viên; "Gọi thêm món". Chi tiết đơn: timeline ("Đặt món thành công → Đang pha chế → Đã pha xong → Đã phục vụ"), ghi chú đơn, lời nhắn thanh toán. Mockup có thêm bước "Barista đã tiếp nhận" nhưng mô hình trạng thái chưa có trạng thái tương ứng nên chưa thêm.
- **Cá nhân:** Guest: "Khách vãng lai – Trải nghiệm AICOS", nút Đăng nhập (chưa có Đăng ký thật nên không ghi "Đăng ký"); Customer: Hồ sơ, "Lịch sử mua hàng", "Voucher của tôi", quà sinh nhật, gợi ý (nhãn DEMO).
- **Bỏ UI thanh toán:** xóa `customer_call_staff.dart`, `customer_payment_card.dart`, `customer_bill_card.dart`, `customer_receipt_screen.dart`, `customer_banner_carousel.dart`. Bảng Demo: nút "Thu ngân thanh toán tại quầy" (`DemoCustomerRepository.settleAtCounter`) thay cho các nút QR/chờ thu ngân. API yêu cầu/hủy thanh toán trong controller/repository vẫn còn nhưng không có đường vào từ giao diện khách (để dành cho bill-request khi tích hợp Backend, hoặc dọn sau).
- **Test:** cập nhật các test luồng/responsive/ảnh theo UI mới (184 test khách PASS, ma trận 8 viewport × 3 text scale không overflow). `flutter analyze` 0 issue; toàn bộ test Mobile 1056 PASS / 10 SKIP. Ảnh render ở `docs/screenshots/guest-customer/G*` và ảnh máy thật OPPO ở `device/` đã chụp lại theo UI mới.

## 2026-11-25 — Guest/Customer: khách không tự thanh toán, chỉ gọi nhân viên (điều chỉnh theo yêu cầu)

- **Yêu cầu:** khách chỉ xem trạng thái món; khi muốn thanh toán thì gọi nhân viên, thu ngân tự thu tiền và xác nhận. Đã bỏ sheet chọn Tiền mặt/QR và mã QR mô phỏng khỏi giao diện khách (xóa `customer_payment_sheet.dart`).
- **Giao diện:** thẻ Bill có nút "Gọi nhân viên thanh toán" (`customer_call_staff.dart`: hộp xác nhận → gửi một yêu cầu cho Bill phiên). Sau khi gọi: thẻ "Đã gọi nhân viên thanh toán" (chờ thu ngân), có "Kiểm tra lại" (chỉ đọc) và "Hủy yêu cầu"; khóa "Gọi thêm món" trong lúc chờ; lỗi/UNKNOWN vẫn khôi phục bằng đọc trạng thái. Không có nút "Đã thanh toán" cho khách; Bill chỉ PAID khi thu ngân (Demo driver) xác nhận, PAID không tự đóng phiên. Hóa đơn ghi "Thu ngân xác nhận".
- **Bảng điều khiển Demo:** bỏ nút ngân hàng xác nhận QR/QR thất bại; còn "Thu ngân xác nhận đã thu tiền".
- **Backend mapping:** khớp hơn với `POST /qr/session/bill-request` (chỉ báo quầy; phương thức do thu ngân quyết định — Demo gửi mặc định Cash). Không còn phụ thuộc `payment-access`/QR tự phục vụ ở phía khách.
- **Test:** cập nhật `customer_orders_bill_flow_test.dart`, `customer_responsive_test.dart`, `customer_screenshots_test.dart` (không còn lựa chọn thanh toán; hộp thoại gọi nhân viên cuộn được ở chữ lớn). Controller/repository vẫn giữ khả năng QR tổng quát nhưng không có đường vào từ giao diện khách.

## 2026-11-25 — Guest/Customer G5–G9: Orders/Bill, Notifications, Customer, kiểm thử, mapping Backend (Demo)

- **G5 Orders/Session Bill:** tab Đơn hàng (`customer_orders_tab.dart`): thẻ **một Bill/phiên** cộng từ snapshot các Order (giá menu đổi không ảnh hưởng), danh sách lượt gọi món, chi tiết Order + timeline RECEIVED→PREPARING→READY→SERVED (`customer_order_detail_screen.dart`, `order_status_widgets.dart`), "Gọi thêm món" (bị khóa kèm lý do khi PAID/đang chờ thanh toán/khóa checkout). Yêu cầu thanh toán cho **Bill** (`customer_payment_sheet.dart`): Tiền mặt → "chờ thu ngân"; QR → PENDING kèm mã QR **mô phỏng** (nhãn MÔ PHỎNG); nút "Kiểm tra lại" chỉ đọc; "Hủy yêu cầu" khi còn PENDING; PENDING/FAILED/UNKNOWN/CONFIRMED hiển thị rõ (`customer_payment_card.dart`). **Không có nút "Đã thanh toán" cho khách.** PAID không tự đóng phiên; đóng chỉ khi đã trả và mọi món đã phục vụ. Màn hóa đơn đã trả (`customer_receipt_screen.dart`, view Demo). Bảng điều khiển Demo (`customer_demo_panel.dart`, mở từ tab Đơn hàng/Cá nhân; không tồn tại ở Main mode): tiến trạng thái đơn, thu ngân/ngân hàng xác nhận, QR thất bại, đóng phiên, offline/lỗi trước khi ghi/mất ACK, độ trễ, ưu đãi mới, phát lại sự kiện, đổi giá món.
- **G6 Notifications:** (`customer_notifications_tab.dart`) lọc Tất cả/Đơn hàng/Ưu đãi, chưa đọc, đọc từng/tất cả, badge tab = chưa đọc trong phạm vi hiện tại, kéo để tải lại. Phạm vi: thông báo đơn chỉ của **phiên hiện tại**, ưu đãi cá nhân chỉ của **tài khoản đang đăng nhập**, ưu đãi chung cho mọi người; sự kiện lặp/đến muộn không nhân bản hay lùi trạng thái. Deep link: đơn → chi tiết đơn; ưu đãi → Menu/Cá nhân; đích không còn (phiên đóng/khác phiên) → màn "Thông báo không còn hiệu lực" an toàn (`customer_notification_expired_screen.dart`).
- **G7 Customer:** tab Cá nhân (`customer_profile_tab.dart`): Guest thấy giới thiệu + đăng nhập; đăng nhập Demo (`customer_login_sheet.dart`, kiểm tra hợp lệ, lỗi sai mật khẩu, bàn phím không che nút) **giữ nguyên giỏ, phiên, operation key và không tạo Order/Payment**; hồ sơ + sửa hồ sơ, ưu đãi (`customer_vouchers_screen.dart`: chỉ hiển thị mã, thu ngân quyết định áp dụng), lịch sử đơn, quà sinh nhật, "Gợi ý cho bạn" gắn nhãn **DEMO · FIXTURE, không phải AI thật**; đăng xuất xóa ưu đãi/lịch sử/hồ sơ nhưng giữ bàn công khai còn hợp lệ.
- **G8 Kiểm thử/ảnh:** bộ test `test/customer/` (xem số liệu bên dưới): controller (QR/session/giỏ/idempotent/Bill/thanh toán/thông báo/tài khoản), luồng widget từ Home→Menu→quét→giỏ→đặt→Bill→thanh toán→PAID→đóng, Indoor Map, ma trận responsive (8 viewport × text 1.0/1.3/2.0 × 6 tab + giỏ, sheet thanh toán, Demo panel, chi tiết đơn, hóa đơn, đăng nhập, hồ sơ, voucher, lịch sử), cô lập Main mode (`customer_main_mode_test.dart`, chạy cả `AICOS_MAIN_API=true` và `false`). Ảnh `docs/screenshots/guest-customer/G1–G7` + README nguồn ảnh.
- **G9 Backend mapping (chỉ tài liệu):** `docs/GUEST_CUSTOMER_BACKEND_MAPPING.md` — đối chiếu 21 capability với source `AICOS-BE` (Ordering `/qr/*` + `X-Table-Session`, SignalR `/hubs/orders`, Customer `/me/*`, menu công khai). Khoảng cách chính: giỏ chung theo bàn trên server, không có idempotency key (khôi phục bằng `GET /qr/orders`), thanh toán Bill phiên bằng QR tự phục vụ chưa thấy, không có hủy yêu cầu thanh toán, Guest không có thông báo REST, chưa có bản đồ trong nhà. Không sửa BE, không gọi API, không đổi DB/Docker.
- **Điều chỉnh tối thiểu file chung:** như mục G0–G3. Không sửa Gradle, native, dependency; không commit/push.
- **Kiểm tra (25/11/2026):** `dart format` chỉ trên file Guest/Customer; `flutter analyze` 0 issue; `flutter test --dart-define=AICOS_MAIN_API=false` **1057 PASS / 10 SKIP / 0 FAIL** (baseline 872 + 185 mới, chạy lại lần cuối sau khi thêm test cô lập Main mode); `flutter test test/customer/customer_main_mode_test.dart --dart-define=AICOS_MAIN_API=true` 3 PASS.
- **Trình duyệt thật (bổ sung):** build web Demo (`flutter build web`, thư mục tạm) phục vụ bằng máy chủ tĩnh tạm rồi thao tác tay luồng Home→Menu→quét QR mẫu→giỏ→đặt→Bill→yêu cầu Cash trong Chrome/trình duyệt tích hợp: PASS; ảnh Chrome headless 800×1280 và 1280×800 ở `docs/screenshots/guest-customer/browser/`. Máy chủ tạm đã dừng.
- **Điện thoại thật (bổ sung, OPPO CPH2333):** chạy bản Demo (`flutter run -d 506e58f8 --dart-define=AICOS_MAIN_API=false`) và thao tác tay bằng adb cả luồng khách→Menu→quét T05→giỏ→đặt→Bill→QR chờ→bản đồ→thông báo: PASS, ảnh thật ở `docs/screenshots/guest-customer/device/`. Phát hiện và sửa: nhãn "Bạn đang ở đây" che bàn lân cận và nút zoom che tiện ích (đổi nhãn xuống dưới bàn, nút zoom thành hàng ngang), fixture tầng 2 (bàn T15/T16 nằm trên mép khu máy lạnh). Máy đang cài bản Demo; quay lại bản API thật bằng `scriptsun-local.ps1`.
- **Giới hạn:** chưa kiểm thử trên thiết bị khác ngoài OPPO CPH2333; ảnh trong G1–G7 là render test (ghi trong README ảnh). Camera QR, Main adapter, push, bản đồ từ Backend, thanh toán thật đều NOT RUN/BLOCKED.

## 2026-11-25 — Guest/Customer G4: Indoor Map (Demo)

- Màn `IndoorMapScreen` (mở từ Home "Bản đồ quán", Banner bàn "Bản đồ", tab Quét QR): chọn tầng, bản đồ `InteractiveViewer` kéo/pinch **độc lập với scroll trang** (bản đồ nằm ngoài ListView; legend là phần cuộn), nút +/−/về mặc định (48×48, giới hạn 1×–4×), legend + chip tiện ích (chạm chip hoặc chạm vị trí trên bản đồ để làm nổi bật), thẻ "Bạn đang ở đây". Màn rộng ≥ 840 dp hoặc điện thoại ngang: hai pane (bản đồ | legend).
- Dữ liệu theo branch/tầng, tọa độ chuẩn hóa 0..1, có `version` (`models/customer/indoor_map_models.dart`, fixture `CustomerDemoFixtures.layoutFor`): Q3 hai tầng (WC, Bar, thu ngân, cầu thang, lối vào, khu máy lạnh / tầng 2: ban công, cầu thang, WC, máy lạnh — không có Bar), Q1 một tầng có khu ngoài trời, Phan Xích Long hai tầng (Sân thượng ngoài trời); không ép tầng nào phải đủ mọi tiện ích. Renderer không hardcode mặt bằng.
- Marker "Bạn đang ở đây" chỉ đặt khi bàn đã quét có trong layout; khác tầng → thông báo chọn đúng tầng; bàn không có dữ liệu vị trí (B09) → thông báo, **không** đặt marker ngẫu nhiên; chi nhánh không có layout → trạng thái rỗng; lỗi/offline → thử lại.
- File: `controllers/customer/indoor_map_controller.dart`, `widgets/customer/indoor_map_view.dart`, `indoor_map_legend.dart`, `screens/customer/indoor_map_screen.dart`; test `test/customer/indoor_map_test.dart` (33 test: controller, luồng widget, 8 viewport × 3 text scale).
- Kết quả: `flutter analyze` 0 issue; `flutter test test/customer` **110 PASS**; bộ test đầy đủ chạy lại ở G8. Ảnh `docs/screenshots/guest-customer/G4` (render test với font thật, không phải thiết bị).
- Chưa làm: API/schema/editor bản đồ cho Manager (BLOCKED, chờ contract — xem G9).

## 2026-11-25 — Guest/Customer G0–G3: audit, shell 6 tab, Home/Menu, QR/session/cart (Demo)

- **G0:** audit và baseline ghi ở `docs/GUEST_CUSTOMER_PROGRESS.md` (baseline: analyzer 0 issue, 872 PASS / 10 SKIP). WIP payOS/K80/T5 giữ nguyên; chỉ sửa tối thiểu 3 file chung: `app_router.dart` (route `/guest`), `login_screen.dart` (nút "Tiếp tục với tư cách khách"), `product_customization_sheet.dart` (cờ `restoringDraft`).
- **G1 Shell/design:** `lib/screens/customer/customer_shell.dart` (IndexedStack 6 tab giữ state, `PopScope`: Back từ tab khác về Trang chủ rồi mới thoát), `widgets/customer/customer_bottom_navigation.dart` (nhãn xuống dòng, ô ≥ 48 px, badge 99+, Quét QR nổi bật), `customer_scope.dart`, `customer_state_views.dart` (loading/empty/error/offline + `DemoBadge`), `guest_entry_button.dart`. Main-API mode → `CustomerUnavailableScreen` (không tạo repo/driver Demo).
- **Dữ liệu/State:** `models/customer/`, `repositories/customer/` (interface + `DemoCustomerRepository` có state riêng, clock/scenario inject được, `UnavailableCustomerRepository` cho Main), `controllers/customer/` (`CustomerHub` + context/catalog/order/notification/account). Không dùng `OrderDraftRepository`, `DemoSessionRepository` hay `MainIdentity`.
- **G2 Home/Menu:** branch picker (chặn khi có giỏ/đơn, hỏi xác nhận khi rời bàn), banner, nổi bật, ưu đãi, tiện ích (Bản đồ, Quét QR, Thông tin chi nhánh, Hỗ trợ = sheet thông tin, không giả vờ gửi tin); Menu tìm không dấu + danh mục + món tạm hết (nhãn chữ) + tái sử dụng `ProductCustomizationSheet`. Chưa quét: chỉ nhớ lựa chọn (`pendingSelection`), giỏ không bị ghi.
- **G3 QR/session/cart:** tab Quét QR (camera thật = BLOCKED, ghi rõ trên UI; nhập mã + 8 mã mẫu có nhãn DEMO: hợp lệ/khác tầng/khác chi nhánh/thiếu vị trí map/hết hạn/đóng/khóa/sai định dạng). Quét hợp lệ → quay lại đúng món với lựa chọn cũ (không tự thêm). Quét sai không phá context; sang bàn/chi nhánh khác cần xác nhận và bị chặn khi có giỏ/đơn. Giỏ: gộp theo `configurationKey`, đổi lượng/sửa/xóa, xác nhận đặt; nhấn đôi/retry dùng cùng operation key; mất ACK → UNKNOWN, khóa giỏ, "Kiểm tra và gửi lại" khôi phục theo key (một Order). Màn rộng ≥ 840 dp: giỏ là pane bên phải Menu.
- **Test mới (65):** `test/customer/customer_shell_test.dart`, `customer_controllers_test.dart` (cũng phủ logic G5–G7), `customer_browse_order_flow_test.dart`, `customer_responsive_test.dart` (8 viewport × text 1.0/1.3/2.0 × 6 tab + cart sheet, 0 overflow), `customer_screenshots_test.dart` (ảnh bằng render test).
- **Kết quả (25/11/2026, sau G3):** `flutter analyze` 0 issue; `flutter test --dart-define=AICOS_MAIN_API=false` **937 PASS / 10 SKIP / 0 FAIL** (872 cũ + 65 mới). Ảnh: `docs/screenshots/guest-customer/G1–G3` — **nguồn: flutter test render với font thật, KHÔNG phải ảnh thiết bị**; emoji món không hiện trong ảnh render (thiếu font emoji trong môi trường test), thiết bị thật hiển thị bình thường.
- **Chưa làm/BLOCKED:** camera quét thật; Main adapter (chờ G9).

## 2026-11-25 — Kế hoạch Guest/Customer Mobile để bàn giao Claude

- Tạo `docs/CLAUDE_GUEST_CUSTOMER_MOBILE_PLAN.md` theo yêu cầu lập kế hoạch, chưa triển khai tính năng. Đọc route/guard Staff, navigation 5 tab, theme/logo, dependency wiring Demo/Main, product/cart/customization, draft trong RAM và thông báo Staff; đối chiếu giới hạn QR/customer endpoints ở source Backend, không gọi API.
- Chia G0–G9: audit, shell 6 tab, Home/Menu, QR/session/cart, Indoor Map, Order/Bill, notifications, Customer, kiểm thử/ảnh và Backend handoff. Giữ một Bill phiên, không cho Guest xác nhận thu Cash, không coi QR PENDING là PAID, không fallback Demo khi Main lỗi.
- Bổ sung yêu cầu responsive người dùng nhắc riêng: viewport 320–1280 dp, tablet/ngang, text scale 1.0/1.3/2.0, bàn phím/SafeArea, nav đủ 6 tab, vùng chạm và ảnh thực theo kích thước. Gate riêng cho camera, map Manager, auth/storage, payment contract, push/AI.
- Chỉ thêm tài liệu và mục log này, giữ nguyên toàn bộ WIP hiện có; không sửa Dart/Backend/database, không commit/push. Kiểm tra lượt này là đối chiếu source và nội dung tài liệu; formatter/analyzer/Flutter tests/UI screenshot chưa chạy vì chưa triển khai code mới, không dùng các số test lịch sử làm bằng chứng cho module Guest/Customer.

## 2026-11-24 — Codex: kiểm thử và tách commit T7 để xuất bản

- Phạm vi: hủy bớt món trước Bar, nối menu/số khách của lượt gọi thêm và sửa refresh scope khi deactivated. Ba commit source Mobile: `fe5de462e3551f0192355280ba697c8ad5308db2`, `d45f44ad96d6faecf171b58c70a0800dc28035d6`, `e2d8993d5ea1a11cbb3e9a62181caf18a0d5795b`; commit tài liệu chốt sau cùng, đích push là `main`.
- Kiểm tra trước commit: formatter 16 file, 0 thay đổi; `flutter analyze` 0 issues; `flutter test --dart-define=AICOS_MAIN_API=false`: **810 PASS / 10 SKIP / 0 FAIL**. Hash các file source T7 vẫn khớp bản đã kiểm thử.
- Backend T7 được tách sang worktree riêng từ `origin/main` (`514ef53212191b67faf1e08094f57ac6117ae5af`) để không lấy các thay đổi T5 đang được sửa đồng thời. Commit I: `c20a77e34665a5cd451c92f7abe0a64e98655422`, nhánh đích `be/line-cancel-publish-20261124`; 22 file đúng bàn giao, giữ nguyên bytes migration/snapshot EF, cờ mặc định tắt.
- Build và regression trên worktree riêng: **796 PASS / 69 SKIP / 0 FAIL**, exit 0, TRX trong thư mục tạm ngoài Git. Các test PostgreSQL/Redis cần cấu hình riêng bị SKIP, không phải E2E PASS. Lượt chạy đầu ở worktree dùng chung bị testhost abort (613 PASS / 13 SKIP, chưa hoàn tất); không dùng lượt đó làm bằng chứng nghiệm thu. Runner cũ được dừng trước khi kiểm thử lại bản T7 cô lập.
- Chỉ stage từng danh sách file. Giữ payOS và T5 ngoài commit, kể cả các mục tài liệu dùng chung; không sửa worktree Backend đang làm dở. Không chạy migration, đổi runtime, tạo PR hoặc push Backend main/nhánh đã merge. SHA commit tài liệu và đối chiếu `git ls-remote` được báo trong kết quả xuất bản.

## 2026-11-24 — Mobile: sửa màn đỏ `_dependents.isEmpty` khi cài đè app

- Nguyên nhân: `_OperationalRefreshState._refresh` gọi `ModalRoute.of(context)` khi element đang bị hủy kích hoạt ("Looking up a deactivated widget's ancestor is unsafe"). Tái hiện bằng test (chuyển widget có khóa giữa hai nơi trong cùng khung hình rồi kích hoạt làm mới): đỏ trên code cũ, xanh sau khi `deactivate/activate` đặt cờ `_active` và `_refresh` bỏ qua khi chưa active. Test mới `operational_refresh_scope_deactivated_test.dart`; toàn bộ test Mobile **810 PASS / 10 SKIP / 0 FAIL**, analyzer 0. Sai sót đã sửa: lúc đầu mình ghi đè nhầm file test cũ `operational_refresh_scope_test.dart`, đã khôi phục từ Git trước khi kết luận. Chưa xem lại trên điện thoại. Không commit/push.

## 2026-11-24 — Mobile: nối menu "Hủy bớt món" và sửa "Gọi thêm món" báo 0 khách

- Menu đơn nối vào màn "Hủy bớt món" (`onCancelItems`). "Gọi thêm món" ở bàn đã có phiên không còn báo 0 khách: `presentation({guestCount})` + `CreateOrderScreen.main(knownGuestCount)`, chi tiết bàn truyền số khách đã đọc từ đơn (chỉ khi > 0). Test `order_menu_wiring_test.dart` (3, đã kiểm đỏ khi bỏ bản sửa); toàn bộ test Mobile **809 PASS / 10 SKIP / 0 FAIL**, analyzer 0. Ghi nhận chưa sửa: màn đỏ `_dependents.isEmpty` một lần khi cài đè app đang chạy (bộ đếm giờ trong `operational_refresh_scope.dart`). Chưa xem lại trên điện thoại (cần đăng nhập). Không commit/push. Chi tiết [T7 mục 3e](CLAUDE_T7_ITEM_CANCEL_OPTIONS_20261124.md).

## 2026-11-24 — T7: triển khai, thử máy thật, hai lỗi thật đã sửa

- Người dùng duyệt kế hoạch và nhờ Claude thao tác điện thoại. Backup `aicos_ordering` + `aicos_kitchen` (`backups\linecancel-20261124-211744`), áp hai migration cộng thêm, đổi ảnh Ordering + Kitchen, bật `OrderLineCancellation__Enabled`, cài lại app. Tạo đơn thử `ORD-20261124-0F09F3` ở **S02** (2 Americano + 1 Bạc xỉu); hủy bớt 1 Americano → COMPLETED: Americano 2→1 (`original_quantity=2`), ticket Bar giảm theo, tổng 96.000→64.000đ, Payments không đổi (8 Bill/4 Payment), không lỗi log.
- Lần đầu bị từ chối an toàn `order.cancel_lines_stale`: ghi chú dòng khác **thứ tự tùy chọn** giữa Ordering và ticket Bar (lỗi chỉ lộ với dữ liệu thật) → Kitchen so khớp ghi chú không phụ thuộc thứ tự (`NoteKey`). Sau đó màn hình không cho thử lại vì mọi `REJECTED` bị coi vĩnh viễn → `RejectionBlocks`: `lines_stale` không chặn yêu cầu mới. Cả hai có test.
- Test sau sửa: Backend tích hợp **796 PASS / 69 SKIP / 0 FAIL**; Mobile không đổi (806 PASS / 10 SKIP / 0 FAIL). Ghi nhận chưa sửa: "Gọi thêm món" ở bàn đã có phiên báo 0 khách và bị Backend từ chối; mục "Hủy món · Backend chưa hỗ trợ" chưa nối vào màn mới. Không commit/push. Chi tiết [T7 mục 3d](CLAUDE_T7_ITEM_CANCEL_OPTIONS_20261124.md).

## 2026-11-24 — T7: hủy bớt món trước Bar (Hướng 2), source + test, cờ tắt

- Người dùng chọn Hướng 2, duyệt thiết kế, đồng ý cách sửa món = hủy bớt dòng cũ + gọi lại ở lượt mới giá menu hiện tại. Backend: `CancelLine`/`Lines` tùy chọn trong hợp đồng hủy (mã băm hủy cả đơn không đổi), `OrderItem.OriginalQuantity`, `Order.CancelLines`, `scope/lines_json` ở operation và biên nhận Kitchen, API `GET/POST /orders/{id}/line-cancellation` sau cờ `OrderLineCancellation:Enabled` (mặc định tắt), Kitchen giảm dòng ticket khi commit, hai migration cộng thêm (chưa áp). Mobile: màn "Hủy bớt món". Test: Backend tích hợp 788 PASS / 69 SKIP / 0 FAIL (+14), Mobile 806 PASS / 10 SKIP / 0 FAIL (+18), analyzer 0. Chưa áp migration, chưa build ảnh, chưa bật cờ, chưa thử máy thật. Không commit/push. Chi tiết [T7 mục 3c](CLAUDE_T7_ITEM_CANCEL_OPTIONS_20261124.md).

## 2026-11-24 — Codex đóng gói phần còn lại D+D2 / E / F+G

- Đọc lại mục “Còn lại” trong `CODEX_COMMIT_PUSH_HANDOFF_20261124.md`; chỉ stage 12 file Mobile D+D2, 8 file tài liệu E và 15 file Backend F+G. Mobile feature: `74524279ea9098f099799b0f0d5f74b753a27970`; Backend feature: `0f52ff856e486c18bc639090dfda8e7cc94b0a0c`. Commit tài liệu E và SHA remote được báo trong kết quả sau push, không tạo thêm commit chỉ để ghi SHA của chính tài liệu.
- Kiểm tra thực tế trong lượt này: `flutter analyze` **0 issues**; full `flutter test --dart-define=AICOS_MAIN_API=false` **788 PASS / 10 SKIP / 0 FAIL**; `dotnet test tests/AICOS.Services.IntegrationTests` **774 PASS / 69 SKIP / 0 FAIL**. Các ca hạ tầng cần PostgreSQL/Redis test riêng bị SKIP; đây không phải chứng nhận Gateway/PostgreSQL E2E hoặc khóa đồng thời trên database thật.
- Formatter chỉ chỉnh cách xuống dòng ở `lib/models/seating_link.dart` và `test/seating_link_test.dart`; không đổi logic. Giữ nguyên ba file migration/Designer/EF snapshot đã sinh, kiểm fingerprint trước commit; không sửa snapshot bằng tay và không apply migration vào database nào. Hai cờ `SessionNoChargeClose:Enabled` và `TableSeatingLink:Enabled` trong source vẫn mặc định `false`; không thay đổi runtime local đã được ghi ở các mục trước.
- Đích: Mobile [main](https://github.com/KhoaCo/AICOS-Mobile/tree/main), Backend [be/e2e-device-hold-20261124](https://github.com/KushinoAkira/AICOS-BE/tree/be/e2e-device-hold-20261124). `git ls-remote` trước bước này xác nhận nhánh BE đã tồn tại tại `a378d19` từ lần push trước, dù phần bàn giao cũ ghi chưa có remote; commit F+G nối tiếp đúng nhánh đó. Không push Backend `main` hoặc nhánh PR #50, không tạo/merge PR.
- Bốn file payOS tiếp tục bị loại khỏi stage/commit và được ghi SHA256 để đối chiếu sau push. Không thao tác BE gốc, Docker, database, credentials hoặc flags. Workflow “Compose stack smoke test” chỉ kích hoạt khi push `main` hoặc có PR; trạng thái check trên SHA mới sẽ được truy vấn read-only sau push, không coi regression PASS là Compose E2E PASS.

## 2026-11-24 — Kiểm tra và đóng gói commit theo bàn giao Codex

- Phạm vi đã duyệt: Mobile 3 commit (login, CRUD/giảm giá, tài liệu), push `main`; worktree Backend tích hợp 2 commit, push nhánh mới `be/e2e-device-hold-20261124`. Không push Backend `main` hoặc nhánh PR #50, không tạo/merge PR. Không thao tác BE gốc, Docker, database, credentials hoặc feature flags.
- Mobile: login `807f7a6d5a96051ea20ac8707361f721ad585d42`; CRUD/giảm giá `6370eba5e8b0bae9a6ae830a0e5a88b47fafedfe`. Formatter 17 file Dart **0 thay đổi**, `flutter analyze` **0 issues**, full `flutter test --dart-define=AICOS_MAIN_API=false` **771 PASS / 10 SKIP / 0 FAIL**. Đây là regression Flutter; không chứng nhận full-stack hoặc thiết bị thật.
- Backend: runner E2E `c4b7b374da5ef22fef478ea431feddaaa804b378`; smoke CI `a378d19f8653631a970d309008360f38c1f4cb44`. Người dùng duyệt thêm `scripts/tests/smoke-docker-test.sh` vào commit smoke: mock `change-password` trả 204 đúng contract. Trước sửa mock, bộ offline FAIL; sau sửa **8/8 ca PASS**. `node --check` 3 module và `bash -n` hai script PASS; preflight workspace không tồn tại trả **exit 2** trước tạo network/container/database.
- Quét phạm vi stage và dấu hiệu private key/token/artifact PASS. Bốn file payOS bị loại khỏi commit; giữ fingerprint để xác minh không đổi sau push. Không chạy migration, không đổi checksum SQL. Backend regression .NET, Docker/Compose E2E và kiểm thử lại trên điện thoại **NOT RUN** trong bước Git này; Docker Engine đang tắt.
- Nhánh Mobile: https://github.com/KhoaCo/AICOS-Mobile/tree/main ; nhánh Backend: https://github.com/KushinoAkira/AICOS-BE/tree/be/e2e-device-hold-20261124 . Workflow Compose smoke hiện chạy khi push `main` hoặc có PR; push riêng nhánh Backend mới không tự kích hoạt check này. Chưa tuyên bố CI Compose PASS. Sau push, đối chiếu `git ls-remote` và báo đủ 5 SHA trong kết quả bàn giao; không tạo thêm commit chỉ để ghi SHA của chính commit tài liệu.

## 2026-11-24 — Claude T0 → T1 → T2 theo kế hoạch bàn giao

- **T0 (chỉ đọc):** xác minh source/flag bằng Git và env container. Worktree tích hợp BE `ba68a28` khớp remote và `refs/pull/50/head`; BE gốc còn 58 mục WIP (bàn giao ghi 84). Chốt bảng DONE/PARTIAL/BLOCKED/NOT RUN, flag runtime (dispatcher chuyển bàn/Kitchen/Cup OFF; `CashierShifts` bật ở payment, tắt ở order; Reporting/Workforce/Customer/AI đang Exited). Ghi nhận S01 đã được gỡ chặn theo yêu cầu người dùng trước bàn giao. [CLAUDE_T0_BASELINE_20261124.md](CLAUDE_T0_BASELINE_20261124.md).
- **T1:** WIP Mobile CRUD giữ nguyên, không đổi Dart. Formatter 13 file 0 đổi, analyzer **0 issues**, 20 test CRUD PASS (mock, không phải E2E). Quét tên file/nội dung không thấy secret/APK/log/dump. Backend: thêm preflight vào `scripts/tests/session-billing-stack.mjs` (worktree tích hợp, chưa commit): thiếu workspace/fixture Mobile hoặc Flutter SDK thì exit 2 trước khi tạo temp/network/container. Hai ca thử PASS, 0 network test được tạo; chạy `--crud` đầy đủ **NOT RUN**. Ghi dependency `AICOS_MOBILE_WORKSPACE` và `table_crud_live_stack_test.dart` chưa publish; danh sách commit chọn lọc đã lập, chưa commit/push. [CLAUDE_T1_SOURCE_SYNC_20261124.md](CLAUDE_T1_SOURCE_SYNC_20261124.md).
- **T2:** `check-local.ps1` chỉ đọc: Gateway/Identity Ready, USB reverse PASS, Android HTTP 200; logcat process AICOS 0 lỗi Flutter. App game đang ở foreground nên **dừng chạm màn hình**; ca A (chỉ xem) NOT RUN, ca B (ghi) BLOCKED chờ fixture TEST và duyệt. Không mutation, không sửa dữ liệu, không bật Reporting. [CLAUDE_T2_DEVICE_ACCEPTANCE_20261124.md](CLAUDE_T2_DEVICE_ACCEPTANCE_20261124.md).
- Không đổi database/flag/container, không commit/push/merge, PR #50 giữ mở. Không chạy lại full Flutter/Backend (không đổi Dart; Backend chỉ đổi script test).
- **T2 tiếp (người dùng chọn stack TEST riêng):** thêm `--device-hold` cho runner Backend (chưa commit), dựng stack disposable với 5 bàn TEST và nối điện thoại bằng `adb reverse` cổng riêng; Docker local thật không đổi. Đăng nhập trên máy thật gặp **lỗi Flutter thật**: `Duplicate keys` ở `login_form_card.dart:68` (AnimatedSwitcher trùng key `'error'` khi lỗi hiện lại < 300 ms) rồi màn đỏ. Sửa bằng `AnimatedSize` + `test/login_error_toggle_test.dart` (FAIL trên code cũ, PASS sau sửa); analyzer **0 issues**, 32 test đăng nhập PASS (không chạy full suite). Đăng nhập lại thành công trên máy thật, log 0 exception. Khóa tài khoản do bàn phím Telex đổi chữ trong mật khẩu: đã mở khóa và đặt mật khẩu TEST ngắn trong DB của stack giả (không đổi dữ liệu thật, không đổi cài đặt điện thoại). Ca A/B của T2 vẫn NOT RUN. Chi tiết [CLAUDE_T2_DEVICE_ACCEPTANCE_20261124.md](CLAUDE_T2_DEVICE_ACCEPTANCE_20261124.md).

## 2026-11-24 — Codex đã commit/push; Backend đã merge vào `main`

- Mobile `main` = `caa42bd` (đã push; 2 commit: no-charge close + seating link, và docs). Backend: nhánh `be/e2e-device-hold-20261124` `0f52ff8` → PR #51 và PR #50 merge vào `main` lúc 13:47 UTC (merge commit `514ef53`) theo yêu cầu người dùng. CI của `0f52ff8` (GitHub API, chỉ đọc): **"Compose stack smoke test" success** (bản sửa `smoke-docker.sh` chạy được), build-test, CodeQL, gitleaks, Trivy, NuGet đều success; **"Dependency review (PR)" failure** (do repo chưa bật Dependency graph, đã biết, việc của chủ repo). Trên merge commit `514ef53`, lúc kiểm tra "Compose stack smoke test" và CodeQL (csharp) còn `in_progress`: chưa có kết luận. Worktree Backend còn 4 file payOS WIP chưa commit (đúng ý định giữ riêng). Docker local vẫn chạy ảnh build từ cây làm việc trước commit (các file payOS không nằm trong ảnh).

## 2026-11-24 — T8-A: triển khai (backup, migration, ảnh, cờ bật) và thử máy thật

- Người dùng duyệt kế hoạch. Backup `aicos_ordering` (`backups\seatinglink-20261124-185738`), áp migration `OrderingSeatingLink` (cột nullable + chỉ mục lọc), build ảnh Ordering `seating-20261124-55b06d45`, đổi ảnh rồi bật `TableSeatingLink__Enabled=true` (container cũ giữ lại), cài lại app. Người dùng thử liên kết S03↔S01 rồi gỡ: log ghi POST/DELETE 200; sau khi gỡ 0 phiên có nhóm; Payments không đổi (8 Bill/4 Payment). Chưa đọc DB giữa lúc liên kết; chưa thử nhóm 3+ bàn/đồng thời. Đơn thử S01 (`6c817957…`, Pending, Unpaid) còn lại. Chi tiết [T8 mục 7](CLAUDE_T8_TABLE_MERGE_OPTIONS_20261124.md).

## 2026-11-24 — T8: liên kết chỗ ngồi (phương án A), source + test, cờ tắt

- Người dùng chọn "A trước, B sau". Backend: `TableSession.SeatingGroupId`, migration `OrderingSeatingLink` (chưa áp), API GET/POST/DELETE `/qr/sessions/{id}/seating-link` sau cờ `TableSeatingLink:Enabled` (mặc định tắt), không đụng order/Bill/Payments/Kitchen. Mobile: menu "Ghép bàn" mở bảng liên kết/gỡ liên kết. Test: Backend tích hợp 774 PASS / 69 SKIP / 0 FAIL (+10), Mobile 788 PASS / 10 SKIP / 0 FAIL, analyzer 0. Chưa áp migration, chưa build ảnh, chưa bật cờ, chưa thử máy thật; B (gộp hóa đơn) vẫn BLOCKED. Không commit/push. Chi tiết [T8 mục 6](CLAUDE_T8_TABLE_MERGE_OPTIONS_20261124.md).

## 2026-11-24 — T12 (phần không cần duyệt): full suite Mobile + K80

- `flutter analyze` 0 issues; **toàn bộ test Mobile 779 PASS / 10 SKIP / 0 FAIL** sau các thay đổi trong ngày; nhóm K80/hóa đơn/giảm giá/đóng phiên 39 PASS. Máy in thật, Web E2E: NOT RUN. CI theo SHA mới chưa kiểm được vì nhánh Backend chưa push và máy không có `gh`. Không đổi DB/flag/source nghiệp vụ, không commit/push. Chi tiết [T12](CLAUDE_T12_CLOSEOUT_20261124.md).

## 2026-11-24 — T10: bật cờ, cài app, đóng phiên S01 không thu tiền (PASS trên dữ liệu thật)

- Người dùng chọn "Bật và cài app": tạo lại Ordering với `SessionNoChargeClose__Enabled=true` (container trước giữ lại), 0 cảnh báo, bộ đếm DB không đổi; cài lại app bản có thẻ mới, người dùng đăng nhập lại.
- Người dùng bấm "Đóng phiên không thu tiền" (lý do "Khách rời đi") ở bàn S01: phiên `Closed` lúc 04:43:13 UTC, `close_reason=Staff`, log ghi người đóng và lý do; **0 Bill/Payment mới**, tổng bộ đếm giống trước; chỉ còn phiên S03 mở. Đây là ca "đóng phiên sau khi hủy hết, không còn tiền thu" của T10, không cần Payment 0đ. Lý do chỉ lưu ở log (chưa có cột/bảng). Chưa xem bằng mắt giao diện sau đóng. Không commit/push. Chi tiết [T10 mục 5c](CLAUDE_T10_NO_CHARGE_CLOSE_20261124.md).

## 2026-11-24 — T10: đã triển khai ảnh Payments + Ordering mới (cờ T10 tắt)

- Người dùng chọn "Triển khai cả hai". Backup 4 DB; build `aicos-main/payment:nocharge-20261124-2401be4d` và `aicos-main/order:nocharge-20261124-2401be4d`; tạo lại Payments rồi Ordering với cấu hình giữ nguyên (script kiểm tương đương, chỉ đổi ảnh; Ordering thêm `SessionNoChargeClose__Enabled=false`). Container cũ giữ lại: `aicos-main-payment-before-nocharge-image-69deb8f4`, `aicos-main-order-before-nocharge-image-ed64baf8`.
- Kiểm: 0 cảnh báo ở Ordering/Payments/Kitchen/Reporting; Gateway live 200 và 401 đúng chỗ; lệnh `no-money` có mặt; **mọi bộ đếm DB giống hệt trước**; 16 dòng `NEEDS_REVIEW` đứng yên. Hành vi mới kéo theo: kiểm tra thu ngân trước khi thu tiền mặt (4 Thu ngân thật không bị chặn; 1 BrandAdmin còn phải đổi mật khẩu). Chưa thử thu tiền thật.
- Tính năng T10 vẫn tắt; bật cần tạo lại Ordering với `SessionNoChargeClose__Enabled=true` và cài lại Mobile (chờ người dùng). Không commit/push. Chi tiết [T10 mục 5b](CLAUDE_T10_NO_CHARGE_CLOSE_20261124.md).

## 2026-11-24 — T10: đóng phiên không thu tiền (code + test xong, chưa triển khai)

- Người dùng chọn làm và cho cả Thu ngân đóng được. Backend: lệnh đọc mới `POST /internal/session-billing/sessions/{id}/no-money` ở Payments; `GET/POST /api/v1/orders/qr/sessions/{id}/no-charge-close` ở Ordering (cờ `SessionNoChargeClose:Enabled=false`, fail closed khi Payments không trả lời); không tạo Payment/Bill, không giả PAID. Mobile: thẻ "Đóng phiên không thu tiền" trong màn hóa đơn, chỉ hiện khi Backend báo đủ điều kiện, lý do chọn nhanh.
- Test: Backend `SessionNoChargeCloseTests` 8 PASS; `AICOS.Services.IntegrationTests` đầy đủ **764 PASS / 69 SKIP / 0 FAIL** (+8); Mobile 8 test mới + 45 test liên quan PASS, analyzer 0 issues. PostgreSQL/Gateway/máy thật NOT RUN.
- **Chưa triển khai:** build lại Payments từ mã hiện tại sẽ kéo theo 28 file / +753 dòng khác so với ảnh đang chạy (gồm kiểm tra thu ngân đổi mật khẩu, chặn mở ca, phục hồi QR). Ordering chỉ lệch 2 file. Chờ người dùng chọn: triển khai cả hai / chưa / cherry-pick riêng lệnh `no-money`. Lý do đóng phiên chỉ lưu trong log (chưa có cột/bảng). Chi tiết [CLAUDE_T10_NO_CHARGE_CLOSE_20261124.md](CLAUDE_T10_NO_CHARGE_CLOSE_20261124.md). Không commit/push.

## 2026-11-24 — Dọn đơn thử: hủy S01 đạt, đóng phiên bị chặn, đơn mang về giữ lại

- Người dùng hủy đơn `ORD-20261124-9BBCC9` (bàn S01) lúc 04:13 UTC: đơn `Cancelled`, 1 operation `COMPLETED`, Kitchen receipt `CANCELLED`, phiếu `Cancelled`, 0 Payment. **PASS trên dữ liệu thật.** Phiên S01 vẫn `Open`; app đòi thanh toán trước khi đóng phiên: đúng chặn đã biết (T10, chưa có chính sách đóng phiên không thu tiền), không tạo Payment 0đ.
- Đơn mang về `ORD-20261124-6619D9` không hủy được từ Mobile theo thiết kế (chỉ Dine-in có phiên) nên giữ nguyên `Pending`, chưa thanh toán (người dùng chọn giữ lại). Không xóa/sửa tay trong DB. Không commit/push.

## 2026-11-24 — T4: chuyển bàn thật bằng giao thức mới (PASS trên DB thật)

- Phiên mở duy nhất (S03) đã PAID nên không dùng được; người dùng tạo đơn 1 món ở L01 (phiên mới) rồi chuyển cả phiên sang S01. DB: 1 dòng `table_transfer_operations` (`version=1`, L01→S01, đã đồng bộ sau 0,16 giây), phiên và đơn sang S01, Kitchen 1 phiếu `table_number=S01` `table_transfer_version=1` không hold, không phiên/phiếu trùng, không Bill mới, Bill PAID của S03 không đổi, 0 cảnh báo. Đơn/phiếu/outbox 19→20, biên nhận 4→6.
- Chưa chạy trên DB thật: Kitchen offline/mất ACK lúc chuyển, hai người chuyển cùng lúc, thêm món/thanh toán đúng lúc. Hai đơn thử (mang về và L01→S01) nằm trong dữ liệu thật, chưa thanh toán. Không commit/push.

## 2026-11-24 — T4: đơn thử đi qua đường admission mới (PASS trên DB thật)

- Người dùng tạo đơn mang về 1 món (`ORD-20261124-6619D9`) từ app sau khi mình nối lại cổng USB 8081 (cắm lại cáp làm mất `adb reverse`). DB: outbox +1 (`CAPTURE`, `ACKED`, 1 lần thử), Kitchen **đúng 1 phiếu** `Pending` không hold, 1 món khớp, 2 biên nhận `APPLIED` cùng trỏ một phiếu; đơn/phiếu/outbox 18→19, biên nhận 2→4; 16 dòng `NEEDS_REVIEW` cũ không đổi; 0 cảnh báo. Chưa xác nhận bằng mắt tab Quầy Bar; chuyển bàn thật vẫn NOT RUN. Đơn thử nằm trong dữ liệu thật (chưa thanh toán). Không commit/push.
- Dashboard kỳ 24/11 sau khi bật dispatcher: 114.000đ, 2 giao dịch, khớp Payments (32.000 + 82.000).

## 2026-11-24 — T4: bật Kitchen admission và chuyển bàn (người dùng duyệt kế hoạch)

- Backup 3 DB (`D:\ki9\sep490\backups\admission-transfer-20261124-104306\`). `GRANT SELECT, INSERT ON kitchen.order_admission_receipts TO kitchen_svc` (guard, kiểm sau; hoàn tác bằng REVOKE). Sinh hai khóa máy 64 ký tự (admission, chuyển bàn), lưu DPAPI ở `D:\ki9\sep490\secrets\`, không in/đưa vào Git. Chuyển bàn cần thêm `TableTransfer__MachineKey`.
- Tạo lại Kitchen, Payments, Ordering (script có kiểm tương đương cấu hình và rollback; container cũ giữ lại dừng). Cờ cuối: Ordering Capture + Dispatcher ON, **Reconciliation OFF**, TableTransfer Enabled + Dispatcher ON; Kitchen Receiver ON + TableTransfer ON; Payments TableTransfer ON.
- **Sự cố:** mình dự đoán sai là Reconciliation không đụng đơn cũ. Khi bật, nó tạo 18 dòng admission cho đơn cũ (2 ACKED, 16 NEEDS_REVIEW `admission.invalid_or_conflicting`), **đổi 1 phiếu từ ReadyForPickup sang Completed** (đơn `6cbd5103…` đã giao), và rơi vào vòng lặp thử lại không trần (44 → 58 lần/30s). Đã rollback cờ Reconciliation: số lần thử đứng yên (74), hết cảnh báo. Không xóa/sửa tay outbox. 16 dòng cần quyết định xử lý trước khi bật lại.
- Chưa kiểm: đơn mới đi trọn đường admission, chuyển bàn thật, Kitchen offline trên DB thật. Chi tiết [T4 mục 0b](CLAUDE_T4_RUNTIME_PARITY_20261124.md). Không commit/push.

## 2026-11-24 — T4: kết quả đọc DB thật sau khi bật Docker

- Người dùng duyệt bật Docker Desktop; 10 container chính chạy lại, Postgres/Redis healthy. Chỉ đọc (SELECT/catalog), không ghi.
- **Migration chuyển bàn và Kitchen admission đã áp đủ** trong DB thật (ghi chú Backend cũ "chưa áp" đã lỗi thời); các bảng có đủ, chuyển bàn/admission/cup claim **rỗng** (chưa từng chạy). Quyền `ordering_svc` đủ (theo cột, khớp proposal). **Thiếu quyền `kitchen_svc` trên `order_admission_receipts`** (không có quyền nào; code chỉ cần SELECT, INSERT). **`KitchenAdmission__MachineKey` để trống** ở Order và Kitchen. Cờ vẫn OFF.
- Chặn bật còn lại: GRANT Kitchen và khóa máy; gate chi tiết ở [T4 mục 0](CLAUDE_T4_RUNTIME_PARITY_20261124.md). Không bật cờ, không áp SQL, không tạo khóa, không đổi container. Không commit/push.

## 2026-11-24 — T4: đối chiếu chuyển bàn / Kitchen recovery / Dashboard (chỉ đọc)

- Docker Desktop tắt trong lúc làm nên **không đọc được DB thật** (history/bảng/ACL/machine key: NOT RUN); không tự bật vì sẽ khởi động lại stack. Ghi lệnh chỉ đọc để chạy khi Docker bật.
- Source (worktree `ba68a28`): đối chiếu migration chuyển bàn/admission/hủy/giảm giá, mặc định cờ đều tắt. Test source: `TableTransferAndSplitTests`, `KitchenAdmissionRecoveryTests`, `KitchenTests`, `CupServingPersistenceTests`, `MergeCupCompatibilityTests` **38 PASS / 0 FAIL / 18 SKIP** (HTTP/EF InMemory; 18 SKIP là bộ Kitchen admission cần PostgreSQL + Redis, không tính đạt).
- Gate bật chuyển bàn và Kitchen admission (backup/restore, SQL có checksum, ACL, machine key, thứ tự cờ Receiver → Capture → Dispatcher → Reconciliation, rollback) ghi sẵn, **chưa bật gì**. Dashboard/Reporting đã xong trong ngày. Không đổi code/schema/flag/container. [CLAUDE_T4_RUNTIME_PARITY_20261124.md](CLAUDE_T4_RUNTIME_PARITY_20261124.md).

## 2026-11-24 — Chẩn đoán check "Compose stack smoke test" của PR #50

- Đọc trạng thái PR #50 qua API công khai (chỉ đọc): mở, không draft, mergeable sạch (27 commit trước, 0 sau `main`), 265 file; 2 check fail: Dependency review (repo chưa bật Dependency graph) và Compose stack smoke test. Không merge.
- Từ log người dùng dán: smoke dừng ở "paying the wrong amount is refused" (mong 422, nhận 403). Nguyên nhân: `CashActorFilter` (commit `694aca0`, chỉ có trong PR) đòi thu ngân đã đổi mật khẩu lần đầu; `scripts/smoke-docker.sh` không đổi mật khẩu nên mọi lần thu tiền mặt bị 403 trước khi kiểm số tiền. Đây là script lỗi thời, không phải lỗi sản phẩm.
- Sửa trong worktree Backend (chưa commit): sau đăng nhập thu ngân thêm `change-password` (204) rồi đăng nhập lại. `bash -n` OK; chưa chạy được vì cần stack compose của CI, các bước sau có thể còn lệch. Cập nhật danh sách commit của Codex. Không commit/push/merge.

## 2026-11-24 — Bật dispatcher Payments → Reporting (người dùng duyệt kế hoạch)

- Backup `aicos_payment` + `aicos_reporting` ra `D:\ki9\sep490\backups\dispatcher-20261124-033950\`. Tạo lại **chỉ** `aicos-main-payment` (cùng image/mạng/alias/cổng/nhãn/user/restart, env giữ nguyên) với `CashierShifts__DispatcherEnabled=true`; script kiểm tương đương cấu hình trước khi start, có rollback tự động (không dùng đến). Container cũ giữ lại dừng: `aicos-main-payment-before-dispatcher-f63b6864`. Payments ngừng ~7 giây.
- Kết quả: outbox 0 chưa giao/12 (trước 10/12); Reporting `collection_facts` 12 dòng, **794.000đ** (258.000 + 536.000); bảng Reporting khác không đổi; 0 cảnh báo/lỗi, 0 restart; Gateway 401 không token cho payments/reporting; 8 container còn lại không restart. Không migration, không sửa dữ liệu thủ công. Dashboard kỳ 17–23/11 trên điện thoại chưa kiểm. Không commit/push. Chi tiết [T2 mục 8](CLAUDE_T2_DEVICE_ACCEPTANCE_20261124.md).

## 2026-11-24 — T3 (kill app) và đối soát Reporting ↔ Payments

- **T3:** chưa cần journal cục bộ: sau kill, GET của Backend trả operation (hủy) hoặc revision/operationId (giảm giá) và Backend chặn lệnh trùng (một operation/đơn; `expectedRevision`+fingerprint). App chưa có thư viện lưu trữ; Backend không có lookup theo key. Thêm nhóm test `app kill` (4 ca, repository mới trên cùng trạng thái máy chủ giả): `table_crud_command_recovery_test.dart` **14 PASS**, analyzer 0 issues; không đổi code sản phẩm, không chạy full suite, kill thật trên máy NOT RUN. Journal bền vững (cần thêm dependency, lookup contract) ghi thành gate chưa làm. [CLAUDE_T3_APP_KILL_RECOVERY_20261124.md](CLAUDE_T3_APP_KILL_RECOVERY_20261124.md).
- **Đối soát (chỉ đọc):** Payments `collection_outbox` 12 sự kiện, 2 đã giao, **10 chưa giao, 536.000đ** (17–23/11); `collection_facts` 2 dòng khớp 2 sự kiện đã giao. Nguyên nhân: dispatcher Payments tắt có chủ đích. Nhận lại ở Reporting an toàn (khóa `id`, so nội dung). Không ghi/phát lại dữ liệu; gate bật dispatcher (backup, tạo lại container Payments, rollback) chờ duyệt, ghi ở T2 mục 8. Không commit/push.

## 2026-11-24 — Bật Reporting cho Dashboard thu ngân

- Người dùng duyệt bật `aicos-main-reporting`. Chỉ `docker start` container có sẵn (không recreate, `MigrateOnStartup=false`, không sửa env/DB). Log: đăng ký 5 sự kiện, 0 lỗi; Gateway `/reporting/collections` không token trả **401** (trước đó 503); số dòng 3 bảng `aicos_reporting` không đổi (2/16/2); 9 container còn lại không restart. Workforce/Customer/AI vẫn tắt.
- Dashboard "Khoản thu đã xác nhận" trên điện thoại: **hiển thị được** sau khi bật Reporting (người dùng xác nhận và ảnh chụp: kỳ 24/11 hiện 0đ, 0 giao dịch; hết 503). Chưa kiểm kỳ có giao dịch. Không ghi/sửa ledger hay fact để khớp số liệu; lệch giữa `collection_facts` (2 dòng) và Payments (4 giao dịch tiền mặt) chưa đối soát. Tắt lại bằng `docker stop aicos-main-reporting`. Không commit/push. Chi tiết: [T2 mục 8](CLAUDE_T2_DEVICE_ACCEPTANCE_20261124.md).

## 2026-11-24 — T2: hủy sau Bar bị chặn, dọn stack TEST, đưa app về stack local

- Hủy sau khi Bar nhận (`TEST-SAU-BAR`): màn hủy hiện "Đơn không đủ điều kiện hủy trực tiếp..." và không có nút gửi; DB giữ đơn `Preparing`, không thêm operation/receipt. **PASS** trên máy thật.
- Kết thúc đợt thử: tạo file `STOP`, runner xóa 11 container + network TEST (0 còn lại); 22 container ban đầu giữ nguyên ID/tên, 9 container chính chạy liên tục. Xóa thư mục thông tin đăng nhập TEST, gỡ `adb reverse` cổng stack TEST (còn 8081), cài lại app trỏ `run-local.ps1` mặc định (Gateway local 8081). Người dùng phải tự đăng nhập tài khoản thật.
- Tổng kết, các ca NOT RUN và gate tiếp theo: [CLAUDE_T2_DEVICE_ACCEPTANCE_20261124.md](CLAUDE_T2_DEVICE_ACCEPTANCE_20261124.md) mục 6–7. Mọi thay đổi Mobile/Backend vẫn chưa commit/push.

## 2026-11-24 — T2: hủy đơn trước Bar trên máy thật (stack TEST)

- Người dùng hủy một đơn của `TEST-HUY-DON-1` từ menu ba chấm của thẻ lượt order (mục "Hủy / kiểm tra hủy đơn"; menu ba chấm của cả bàn không có mục này). DB stack TEST: đơn `Cancelled`, 1 operation `COMPLETED`, 1 receipt Kitchen `CANCELLED`, ticket `Cancelled`; đơn còn lại và phiên bàn giữ nguyên, 0 Payment. Ca B3 trước Bar: **PASS**.
- Chưa chạy: hủy sau khi Bar nhận (`TEST-SAU-BAR`), mất ACK/retry, sai quyền/chi nhánh, background. Điểm dùng khó đã ghi: mục hủy nằm trong menu từng lượt order nên dễ bị bỏ sót. Không đổi code, không commit/push.

## 2026-11-24 — Chọn nhanh mức giảm và lý do

- Theo "dùng mặc định": `session_discount_form.dart` thêm nút chọn nhanh (5/10/15/20%; 5.000/10.000/20.000/50.000đ ẩn khi ≥ tạm tính; lý do Khách thân thiết / Món lỗi / phục vụ chậm / Khuyến mãi tại quầy / Khác). Chỉ điền vào hai ô nhập cũ, cùng API, vẫn bắt lý do ≥ 5 ký tự và xác nhận; Backend không đổi, không thêm giới hạn theo vai trò (cần quyết định riêng).
- Test mới 2 ca; sửa 1 test cũ sang `scrollUntilVisible` vì form cao hơn. Analyzer 0 issues; 48 test PASS; không chạy full suite.
- Máy thật + stack TEST: DB ghi phiên bản 9 = `PERCENT 20`, lý do "Khách thân thiết" ⇒ nút chọn nhanh hoạt động. Ca vượt tổng/100%, PAID, đổi món, hủy đơn vẫn NOT RUN trên máy. Không commit/push.

## 2026-11-24 — Audit Manual Discount MVP và nút Gỡ giảm giá

- Yêu cầu "Triển khai Manual Discount MVP" trùng với tính năng đã DONE nên không viết lại: audit 9 yêu cầu với code/test/doc ([CLAUDE_MANUAL_DISCOUNT_AUDIT_20261124.md](CLAUDE_MANUAL_DISCOUNT_AUDIT_20261124.md)). Dine-in DONE (E2E cô lập, PostgreSQL scratch); Takeaway và Reporting gross/net BLOCKED chờ contract/chính sách.
- Mobile: thêm nút **Gỡ giảm giá** trong `session_discount_form.dart` (chỉ khi đang có giảm giá; kiểm lý do, gọi cùng lệnh giá trị 0, vẫn xác nhận). Test `remove button needs a reason and confirmation, then removes`. Thêm test K80 phiếu tạm tính hiển thị "Giảm giá" và tổng sau giảm. Analyzer 0 issues; 34 test giảm giá/CRUD/login PASS và `session_estimate_document_test.dart` 5 PASS; không chạy full suite, không đổi Backend/DB.
- Máy thật + stack TEST: giảm %/VND, thay thế và gỡ bằng nhập 0 xác nhận bằng DB (revision 1–6). Ca vượt tổng/100%, PAID, thêm-hủy món, nút Gỡ mới trên máy vẫn NOT RUN. Không commit/push.

## 2026-11-24 — Smoke máy thật và bàn giao kế hoạch cho Claude

- Người dùng cắm OPPO CPH2333/Android 13 và bật Docker. `run-local.ps1 -PrepareOnly` xác minh USB reverse 8081 và Android HTTP PASS; build debug 76,5 giây, cài 8 giây, chạy Main API thành công. Người dùng xác nhận đăng nhập Cashier. Tại mẫu log PID app đang chạy: 0 Flutter error, 0 fatal crash, 0 lỗi layout/assertion. Không coi đây là full CRUD E2E.
- Quan sát hóa đơn PAID nhưng chưa đủ phục vụ: đóng phiên bị khóa; danh sách hóa đơn hiển thị bàn S01 cần đối soát dữ liệu cũ. Không sửa/xóa legacy data hoặc tự xác nhận giao món, giảm giá, hủy hay thu tiền. Một chạm điều hướng theo ảnh cũ gặp màn đã đổi; đã dừng chạm tự động và hướng dẫn người dùng Quay lại, không bấm xác nhận. Ảnh/log thiết bị giữ ngoài Git, không công khai dữ liệu màn hình.
- Sau đó người dùng chuyển sang yêu cầu lập plan để Claude làm phần còn dở. Đọc checkpoint CRUD, Billing, Cup/Recovery, payOS và WIP V2 ở đúng worktree; không làm lại Phase 1 hoặc nhận phần DONE thành task mới.
- Tạo [CLAUDE_COMPLETION_HANDOFF_PLAN.md](CLAUDE_COMPLETION_HANDOFF_PLAN.md): repo/branch/database chuẩn, test baseline, T0–T12 với dependency/acceptance, các chính sách đã duyệt và gate chưa duyệt. Ghi rõ Mobile WIP chưa publish, BE `ba68a28`/PR #50 chưa merge, V2/payOS giữ riêng, real-provider và máy in không được báo PASS từ Mock.
- Sửa README để khớp source: Main API mặc định true; Demo dùng `AICOS_MAIN_API=false`. Lượt lập plan chỉ sửa Markdown; không đổi Dart/Backend/DB/flags, không chạy lại suite cho docs-only. Giữ checkpoint gần nhất Flutter 762 PASS/10 SKIP/analyzer 0 và Backend 1.031 PASS/69 SKIP; không cộng bằng chứng máy thật thành số test tự động. Không commit/push trong lượt này.

## 2026-11-24 — Máy thật: gỡ chặn Bill bàn S01 (legacy payment)

- Điện thoại 506e58f8 và Docker stack chính đã chạy. `scripts/run-local.ps1 -PrepareOnly` PASS (adb reverse 8081, Android HTTP Pass), sau đó cài và chạy debug app Main API trên máy thật.
- Tab Hóa đơn báo "Bàn S01: Có giao dịch hoặc đơn cũ cần đối soát". Không phải lỗi code: guard `billing.legacy_payment` (Ordering `SessionBillQuotes`, Payments `BillLedgerService`) chặn vì phiên S01 (mở từ 04/11) có đơn `ORD-20261104-E5137B` đã trả tiền mặt 208.000đ theo luồng cũ (payment `3d40949e-…`, 04/11 16:38). Hai đơn còn lại chưa trả.
- Người dùng duyệt tách đơn đã trả khỏi phiên. Backup `pg_dump -Fc` của `aicos_ordering` và `aicos_payment` ra `D:\ki9\sep490\backups\s01-legacy-20261124-013726\` (ngoài Git, header PGDMP hợp lệ). Một transaction `UPDATE ordering.orders SET table_session_id = NULL` có điều kiện đúng order_code/session/payment_id/Paid/Completed: 1 dòng, kiểm tra phiên còn đúng 2 đơn.
- Bản ghi `payment.payments` (208.000đ Cash, Succeeded) giữ nguyên, không thêm Payment/Bill, không đổi code, schema, migration hoặc cấu hình container. Rollback: restore backup hoặc gán lại `table_session_id` = `56c92d69-9a12-4a8a-811f-eeeeb7593fcd` cho đơn đó.
- Kiểm tra: DB xác nhận trạng thái sau cập nhật; người dùng tải lại Bill trên điện thoại và xác nhận thẻ lỗi S01 đã biến mất. Chưa thu tiền thử và chưa chạy lại test Flutter (không đổi Dart). Một lần chạm adb của tôi rơi vào cửa sổ game đang nổi trên máy, không ảnh hưởng app AICOS. Không commit/push.

## 2026-11-24 — Tiếp tục Mobile khi tạm hoãn Docker/điện thoại

- Người dùng chọn làm phần độc lập trước. Docker Engine đang tắt, ADB không có thiết bị; không khởi động lại runtime hoặc thử API trên đơn thật. Giữ kết quả runtime 23/11 như checkpoint lịch sử.
- Sửa `main_order_cancellation_screen.dart`: cảnh báo bản nháp dựa trên lý do đang nhập thay vì `view.canRequest` có thể mất khi GET lỗi. Sau khi gửi/retry và đọc lại thành công mới xóa bản nháp, kiểm tra mounted. GET lỗi không cho gửi theo view cũ, không tự xóa lý do.
- Hai màn hủy/giảm giá chỉ dùng thông báo tính năng chưa sẵn sàng cho 404/503 không có error code. Lỗi có cấu trúc dùng thông báo an toàn của `MainBackendClient`; ví dụ `dependency_unavailable` không còn báo nhầm chưa bật tính năng. Unknown outcome vẫn giữ key và hướng dẫn xác minh yêu cầu cũ.
- Thêm `test/table_crud_ui_safety_test.dart`: 10 widget tests PASS, dùng fixtures/MockClient, không phải live E2E. Bao gồm GET timeout giữ bản nháp, thoát sau ACK thành công, hai màn 503 và responsive 360/393/430px, chữ 200%, bàn phím 280px. Đã kiểm tra control hit-testable, không bỏ qua cảnh báo tap ngoài màn. Các lỗi finder/lazy list và pump trong lượt test đầu đã sửa trước PASS cuối.
- Formatter PASS, analyzer **0 issues**. Full regression `flutter test --dart-define=AICOS_MAIN_API=false --reporter expanded`: **762 PASS / 10 SKIP / 0 FAIL**, exit 0; log ngoài Git `%TEMP%/aicos-crud-ui-20261124-flutter-full.log`. 10 live-stack tests không chạy vì không có stack test tương ứng; không coi SKIP là PASS, không cộng dồn 10 focused vào full. Không sửa Backend/DTO/DB/quy tắc tài chính hoặc mở các contract BLOCKED. Không commit/push. Báo cáo [TABLE_CRUD_MOBILE_UX_VALIDATION.md](TABLE_CRUD_MOBILE_UX_VALIDATION.md).

## 2026-11-23 — Gate runtime CRUD local được duyệt: smoke PASS

- Người dùng duyệt bật runtime sau Gate SQL và bật Docker. Xác minh lại đúng PostgreSQL cluster `7703616372368646182`, tám SQL checksum và 31 bảng sau khi Docker khởi động lại. Không chạy lại migration/GRANT.
- Build ba image Ordering/Kitchen/Payments từ worktree BE tích hợp; bật guard Kitchen, guard-only Ordering, image Payments tương thích, rồi mới bật API hủy/giảm giá trên Ordering. Giữ container cũ dừng; khởi động đúng Identity/Menu/Table/Gateway/Redis hiện có, không tự bật Reporting/Workforce/Customer/AI.
- Key hủy riêng lưu DPAPI/private ACL ngoài Git. DB credentials/JWT và các cờ tài chính khác giữ nguyên; migration/seed/expiry/print worker OFF, Apriori background OFF. Không thêm feature QR/provider, CupV1 hoặc Item Transfer.
- **13 nhóm runtime smoke PASS**: sáu service live/ready, metadata qua Gateway, OpenAPI CRUD, thiếu/sai JWT trả 401 và Billing machine GET 200/401. Gateway chỉ có `/health/live`; probe `/health/ready` ban đầu 404 được sửa theo source, không đổi Gateway. Các guard runner lỗi stdin/Redis của Gateway/event đã ACK đều dừng trước startup và đã được hiệu chỉnh, không xóa dữ liệu để bỏ qua.
- Schema/data **31 bảng Ordering/Kitchen khớp snapshot trước startup**; sáu DB giữ fingerprint trong cửa sổ GET smoke đã hiệu chỉnh. Không có snapshot đủ bốn DB còn lại xuyên startup nên không báo quá phạm vi. 18 Bill event cũ đều ACK, ba audit/journal mới vẫn rỗng. Không gọi mutation/login, tạo JWT hoặc thao tác đơn thật.
- Không sửa code Flutter trong gate này; giữ kết quả trước rollout 752 PASS/10 SKIP, analyzer 0. ADB không thấy điện thoại, UI thực tế NOT RUN. Báo cáo [TABLE_CRUD_LOCAL_RUNTIME.md](TABLE_CRUD_LOCAL_RUNTIME.md); BE `TABLE_CRUD_LOCAL_RUNTIME_RESULT.json`. Không commit/push, không merge PR #50.

## 2026-11-23 — CRUD E2E và Gate SQL local đã duyệt: PASS

- Gateway E2E cô lập mới: **26 nhóm PASS / 1 nhóm BLOCKED**, gồm Flutter dùng HTTP thật qua Identity/Gateway/PostgreSQL/Redis. Test `test/table_crud_live_stack_test.dart` kiểm tra giảm giá và hủy đơn sau mất ACK; client chỉ làm mất response đã commit, không tạo response Backend giả. Nhóm BLOCKED tổng hợp các chính sách CRUD còn chưa duyệt, không tính là PASS.
- Sửa quyền thiếu ở Backend: hủy đơn luôn đọc journal chuyển bàn, nên proposal phải cấp SELECT `ordering.table_transfer_operations` cho `ordering_svc`. Đã cập nhật đúng checksum grant và kiểm thử PostgreSQL. Thêm tùy chọn dừng Apriori background; mặc định vẫn giữ hành vi main, runtime CRUD tiếp theo phải đặt `Apriori__BackgroundEnabled=false`.
- Kiểm thử mới: Flutter full **752 PASS / 10 SKIP / 0 FAIL**, analyzer **0 issues**; live Flutter trong runner **1 PASS** riêng, không cộng dồn. Backend focused **51 PASS / 0 SKIP**; exact cancellation SQL PostgreSQL **1 PASS**. Backend full 1.030/69 là checkpoint trước, không tuyên bố đã chạy lại toàn bộ sau thay đổi này.
- Theo phê duyệt riêng, đã chạy đủ **8 stage SQL/GRANT**, đúng Docker cluster **7703616372368646182**, chỉ trên `aicos_ordering`/`aicos_kitchen`, sau backup DPAPI và restore drill PASS. Thêm **6 bảng rỗng / 79 cột**, giữ nguyên **23 bảng nghiệp vụ / 208 dòng** và metadata 25 bảng cũ; chỉ thêm 4 marker EF history. Không sửa EF migration đã chốt hoặc chạy rollback tự động.
- Chỉ PostgreSQL được bật. **14 container còn lại vẫn dừng**, giữ ID/image/thời điểm khởi động. Không bật API/feature, không thử hủy/giảm giá/thanh toán trên đơn thật; không đổi credentials hoặc PostgreSQL Windows. Gate SQL không bao gồm gate runtime.
- Tài liệu: [TABLE_CRUD_LOCAL_SQL_GATE.md](TABLE_CRUD_LOCAL_SQL_GATE.md), [TABLE_CRUD_COMPLETION.md](TABLE_CRUD_COMPLETION.md); Backend `docs/TABLE_CRUD_LOCAL_GATE_RESULT_20261123.md`, `TABLE_CRUD_E2E_EVIDENCE.json` và `TABLE_CRUD_REMAINING_CONTRACTS_FOR_APPROVAL.md` trong worktree tích hợp. Không commit/push, không merge PR #50.

## 2026-11-23 — Tiếp tục hoàn thiện CRUD và xác minh schema runtime

- Sửa recovery hủy đơn: GET không xóa key/body POST mất ACK; giữ operation ID nếu đã ACK nhưng đọc lỗi, chặn operation/version/trạng thái không khớp. Giữ repository pending theo tenant/actor/branch/session/order khi quay lại màn hủy hoặc hai đường vào giảm giá.
- Thêm `CrudOperationPopScope` dùng chung; xác nhận bỏ nội dung/đóng màn chưa rõ kết quả, giảm giá xác nhận trước reload và dựng lại form từ Backend. Kiểm tra chi nhánh/actor ở repository trước request; không thay theme, Demo hoặc chính sách tài chính.
- File: operations/cancellation/discount repositories; hai màn hủy/giảm giá; caller Chi tiết bàn/Hóa đơn/action handler; discount form; common pop scope; `test/table_crud_command_recovery_test.dart` (10 tests mới).
- Full Flutter **752 PASS, 9 SKIP, 0 FAIL**, analyzer **0 issues**. Lượt focused ban đầu có hai lỗi test do chưa pump frame và viewport chưa dựng nút cuối; đã sửa, focused 32 PASS, full cuối bao gồm thêm test đổi actor và toàn bộ 10 case mới. Ba góp ý dấu ngoặc analyzer đã sửa trước kết quả 0 issues.
- BE bốn project **1.030 PASS/69 SKIP**; PostgreSQL scratch **25 PASS** (cluster 7711065178352738339), kiểm tra SQL/ACL/rollback và concurrency/lost ACK; có doubles Identity/JWT/transport, không coi là Gateway E2E. Lần no-restore đầu thiếu assets ba project đã restore/test đủ sau đó.
- Chỉ đọc cluster local 7703616372368646182: thiếu audit discount/cancellation và Kitchen receipt; history Apriori cũng thiếu. Preflight discount/Kitchen PASS, cancellation Ordering BLOCKED do prerequisite; không migration/GRANT/activation. Giữ các blocker sửa/hủy từng ly, ghép hai phiên, thu tiền nhóm và đóng phiên không thu tiền. Báo cáo [TABLE_CRUD_COMPLETION.md](TABLE_CRUD_COMPLETION.md).
- BE test harness: sửa LF attributes/manifest sau kiểm tra 8 SQL canonical giống HEAD và baseline exporter thiếu Apriori sau merge main. Gateway E2E cuối **44 nhóm PASS, 2 BLOCKED**, cluster 7711069510606344233; chuyển bàn Kitchen offline/restart, race hai Staff, nhóm nháp và Flutter real-HTTP/Bill test PASS. Hai blocker là gross/net/refund/Manager allocation và Item Transfer/Cup routing/group-payment policy. Không tính các lượt guard FAIL ban đầu là PASS; không coi là E2E hủy/giảm giá hoặc điện thoại thật. Runner giữ nguyên container có trước, đã dọn đúng stack test.
- Không commit/push, merge PR, thay secrets hoặc database vận hành. Giữ riêng WIP payOS/BE gốc. BE báo cáo `docs/TABLE_CRUD_VALIDATION_20261123.md`, evidence `docs/TABLE_TRANSFER_SPLIT_E2E_EVIDENCE.json` trong worktree tích hợp.

## 2026-11-23 — Dọn output build/test Backend

- Theo yêu cầu dọn file test nặng: đã xóa 68 thư mục `bin/obj` được Git ignore trong `AICOS-BE` và `AICOS-BE-local`, tổng 1.761.047.858 byte (khoảng 1,64 GiB). Không xóa source test, fixture, migration hoặc dữ liệu.
- SHA-256 của 1.706 file còn lại trước/sau khớp; Git status trước khi thêm báo cáo không đổi: BE gốc giữ 57 mục WIP, BE-local sạch. Worktree BE tích hợp PR và thư mục backup giữ nguyên.
- Báo cáo: `../AICOS-BE/docs/GENERATED_FILES_CLEANUP.md`. Chỉ bổ sung Markdown trong Mobile, không đổi Dart. Không chạy lại build/test/analyzer cho việc xóa output và ghi tài liệu; lần build sau sẽ tạo lại output. Không đụng database/container, không commit/push hoặc merge PR.

## 2026-11-23 — Mobile đã push main; Backend giữ PR #50 mở

- Mobile source/docs responsive + CRUD đã commit `c42874d1b778cf7934000ccd593237fce2587bd5` và push fast-forward `631f494 → c42874d` lên `origin/main`. Đọc lại remote SHA khớp, working tree sạch sau source push. Formatter 40 file Dart/0 đổi, staged diff check PASS; dùng kết quả đã chạy **742 PASS, 9 SKIP**, analyzer **0 issues** vì task Git không đổi Dart.
- [Backend PR #50](https://github.com/KushinoAkira/AICOS-BE/pull/50) đã mở từ nhánh remote `be/payment-main-integration-20261119` (`1f7de16`) vào `main` (`de7e011`). GitHub xác nhận mergeable và mô phỏng merge không xung đột; chưa thực hiện merge.
- Checkpoint CI: build-test PASS; build 10 service images .NET và AI PASS; NuGet audit, gitleaks, CodeQL Python, Trivy filesystem PASS. Compose smoke và CodeQL C# còn đang chạy tại thời điểm ghi. Check Dependency Review FAIL với annotation: repository chưa hỗ trợ/bật Dependency graph; không phải kết luận đã phát hiện dependency nguy hiểm. Tài khoản API có push=true, admin=false nên không tự sửa Settings hoặc bỏ qua check.
- Người dùng đã chọn **“Giữ PR mở, chưa merge”** sau khi được báo lỗi Dependency graph. Không bật auto-merge, không push trực tiếp/force Backend main, không sửa workflow để giấu lỗi. Source Backend `main` vẫn `de7e011` tại thời điểm xác minh; các thay đổi payOS và BE gốc đang dở giữ riêng.
- Task chỉ xuất bản Git/PR: không migration/GRANT, deploy runtime, thay secrets, bật payOS/tunnel hoặc thu tiền. Commit tài liệu tiếp theo chỉ ghi kết quả thực thi này, không đổi code đã kiểm thử.

## 2026-11-23 — Chuẩn bị commit/push Mobile và PR Backend vào main

- Người dùng duyệt thực hiện sau báo cáo Git. Fetch mới: Mobile `main`/`origin/main` cùng `631f494`; giữ đúng 46 thay đổi responsive/CRUD và tài liệu đã rà soát, không lấy file secrets/build. Bằng chứng gần nhất: Flutter **742 PASS, 9 SKIP**, analyzer **0 issues**; task Git không đổi code nghiệp vụ.
- Backend `origin/main` ở `de7e011`, nhánh tích hợp đã push `1f7de16` hơn 25 commit và chứa cả main. `merge-tree` exit 0, tree kết quả khớp tree đã commit. Đã mở [PR #50](https://github.com/KushinoAkira/AICOS-BE/pull/50), chờ CI trước khi merge; chưa coi kiểm tra Git là bằng chứng runtime an toàn.
- Giữ riêng 57 thay đổi BE gốc và 4 file chuẩn bị payOS chưa commit ở worktree tích hợp. Không apply migration/GRANT, bật feature, mở tunnel, ghi dữ liệu hoặc triển khai runtime trong task Git này.
- SHA commit/push và trạng thái PR sau thực thi được xác minh từ Git/GitHub, không suy ra từ kế hoạch này.

## 2026-11-22 — Tiếp tục CRUD: khôi phục chuyển bàn và bảo vệ nhóm tách nháp

- Đọc tiến độ CRUD và đối chiếu contract Ordering/Payments trong worktree BE tích hợp; không viết lại phần DONE. API hiện có đủ cho task này, không sửa Backend hoặc schema. Giữ WIP responsive và ghi chú payOS trước đó.
- `main_table_transfer_repository.dart` giữ nguồn/đích/key/body/actor, thêm pending metadata và resume: chưa ACK replay đúng POST, có operation ID chỉ GET. Single flight, kiểm tra branch/session/source/target/code/status, không xóa intent khi replay 409 chưa rõ kết quả. Người khác đăng nhập không được replay intent cũ.
- `MainTableDetailScreen` và action handler thêm card xác minh khi bàn nguồn đã trống, cho xem lịch sử theo bàn không cần session hiện tại. Chọn lịch sử kiểm tra GET/ACK rồi xác minh phiên vẫn ở đúng bàn đích trước điều hướng. `PendingTableTransfer`, card, history sheet tách file; dialog phân biệt chưa biết đã commit với đã commit/chờ Kitchen, chặn double tap và cuộn nội dung khi thiếu chiều cao.
- `MainSplitBillScreen` thêm cảnh báo bản nháp chưa lưu, xác nhận trước khi thoát hoặc thay bản nháp bằng GET mới sau 409; khi timeout vẫn khóa chỉnh sửa mới và cho retry đúng yêu cầu cũ. Không thanh toán theo nhóm. Repository hủy snapshot editable sau lỗi GET/PUT, GET mới nhất sau receipt ACK để không mở sửa từ receipt cũ khi Bill đã bị khóa/PAID.
- File chính: `lib/models/pending_table_transfer.dart`; repositories table-transfer/split-bill; screens main-table-detail/main-split-bill; `main_table_action_handler.dart`, `table_transfer_pending_dialog.dart`, `table_transfer_recovery_card.dart`, `table_transfer_history_sheet.dart`, `split_plan_leave_dialog.dart`. Test mới: `table_transfer_recovery_test.dart`, `split_bill_crud_safety_test.dart`; cập nhật fixture `table_transfer_split_test.dart` để GET phản ánh dữ liệu đã lưu.
- Targeted CRUD/menu/hủy đơn **47 PASS**. Full `flutter test --dart-define=AICOS_MAIN_API=false` **742 PASS, 9 SKIP, 0 FAIL**; analyzer cuối **0 issues**; formatter/diff check PASS. Có 23 test mới; targeted trùng regression nên không cộng dồn. Các lỗi test harness đầu (exception được bọc, cần cuộn đến nút) và 5 góp ý dấu ngoặc đã sửa; không tính lượt lỗi là PASS.
- Tests mới dùng MockClient; cold-start là tạo lại adapter và đọc journal mô phỏng, không phải kill/restart stack thật. Chưa PostgreSQL/Redis/Gateway/điện thoại E2E trong task này; 9 live tests SKIP. Không tự bật runtime, chạy migration, ghi dữ liệu vận hành, thay credentials, deploy, commit hoặc push.
- Thêm [TABLE_CRUD_RECOVERY.md](TABLE_CRUD_RECOVERY.md), cập nhật trạng thái thao tác/mục lục. Hủy cả đơn an toàn và giảm giá giữ source có sẵn, chưa mở deployment gate. Sửa/hủy riêng món sau submit/CupV1, ghép hai phiên có khách, thu tiền theo nhóm vẫn cần contract/quyết định/triển khai riêng; không dùng Demo hoặc hủy legacy để giả hoàn tất.

## 2026-11-22 — Responsive Mobile theo viewport, cỡ chữ và bàn phím

- Rà source Demo/Main và bổ sung `test/mobile_responsive_test.dart`: 28 nhóm UI × 10 cấu hình = **280 trường hợp**, viewport 320–1280 logical px, xoay ngang, chữ 100/130/200%, safe-area trên/dưới và bàn phím. Dùng fixtures/MockClient cho UI API, không gọi Backend/database thật. Thêm 3 test hành vi: đổi cột theo chữ, constraint 0/hẹp và xoay màn hình giữ số lượng món rồi lưu.
- Sửa `quick_actions_section.dart`, `responsive_two_column_wrap.dart`, `home_header.dart`, `support_requests_section.dart`, các widget `cashier/`, `cashier_overview_screen.dart`: tiêu đề/action xuống dòng, chia cột theo không gian/chữ, chart đủ chỗ, dropdown không tràn. `order_round_card.dart` giữ tổng tiền đầy đủ khi chữ lớn.
- `TableScreen` và `MainTableMapView` cho header/bộ lọc cuộn cùng nội dung; `CreateOrderScreen`/`ProductCatalog` dùng chung một CustomScrollView/SliverList, giữ loading/error/retry và lọc món. Bàn phím/màn hình thấp không làm phần cố định lấn hết viewport.
- Tách `AdaptiveSheetBody`, `ProductOptionsLayout`, `CartSheetHeader`, `CartSheetFooter`; tái sử dụng cho tùy chỉnh món Demo/API và giỏ hàng. Giữ controller kéo giỏ ổn định theo kích thước tối thiểu, không đổi Scrollable giữa gesture. Footer tùy chỉnh và thanh giỏ hàng xếp dọc khi cần; giữ đầy đủ thao tác và dữ liệu khi xoay màn hình.
- `login_input_field.dart`/`login_form_card.dart`: label/ví dụ/ghi nhớ ca tự xuống dòng ở chữ lớn. Không đổi auth/API hoặc chính sách tài chính.
- Kiểm thử cuối `flutter test --dart-define=AICOS_MAIN_API=false`: **719 PASS, 9 SKIP, 0 FAIL**. Analyzer **0 issues**; formatter 27 Dart file thay đổi/0 đổi; diff check PASS. 10 API-login viewport được kiểm tra lại riêng với fixture chi nhánh `Active`: PASS, không cộng dồn. 9 live-stack tests vẫn SKIP vì chưa bật môi trường tương ứng.
- Sau bước rút gọn danh sách widget Cash/QR: Dashboard + responsive behaviour **17 PASS**, analyzer cuối **0 issues**; có chồng lặp regression, không cộng dồn.
- Lượt regression sai mode ban đầu có 22 lỗi kỳ vọng Demo; lượt tiếp theo tìm thêm 2 lỗi layout Demo và một thao tác test chạm ngoài viewport. Đã sửa và chạy toàn bộ lại PASS. Scan formatter cả repo bằng `--output=none` còn một file cũ ngoài diff (`cashier_shift_summary.dart`), không tự sửa.
- Thêm [RESPONSIVE_MOBILE.md](RESPONSIVE_MOBILE.md), cập nhật mục lục. Chưa kiểm tra trên tất cả thiết bị vật lý/iOS/notch ngang, máy in hoặc Backend E2E trong lượt này. Giữ nguyên WIP payOS trong log; không sửa Backend/DB/Gradle, không mở tunnel, nhập khóa, deploy, commit hoặc push.

## 2026-11-20 — Mở lại console nhập khóa payOS

- Người dùng chưa nhập xong; kiểm tra chỉ metadata thấy chưa có file DPAPI và console cũ đã đóng. Mở lại một console prompt ẩn PID 24104; không đọc/hiển thị khóa, không tạo trùng console hoặc cấu hình provider/tunnel. Không đổi code Flutter nên không chạy lại tests/analyzer. Chờ người dùng nhập đủ bốn trường.

## 2026-11-20 — Tiếp tục payOS thật, giới hạn Nguyễn Huệ Q.1

- Người dùng yêu cầu tiếp tục và chọn chi nhánh Nguyễn Huệ Q.1; hai chi nhánh khác chưa bật QR thật. Đọc tenant/branch bằng transaction READ ONLY, không đọc mật khẩu/ghi dữ liệu.
- Xác minh Payments local đúng image/container đã rollout, migration OFF, creation chưa bật; Gateway return không orderCode 302/read-only/no-store, port proxy 18081 trống. Tải cloudflared portable chính thức 2026.11.1 ngoài Git, SHA256 khớp GitHub release, version PASS; không cài service/đổi Firewall.
- Backend thêm `scripts/Start-PayOsLocalTunnel.ps1`: mặc định plan, `-Check` chỉ đọc PASS, `-Run` có guard image/flags/network/port/route, tạo riêng proxy và hidden cloudflared, ghi PID/URL ngoài Git. 18 container cũ chưa thay đổi. Parser PASS.
- Helper nhập khóa thêm số tài khoản nhận tiền dạng prompt ẩn/DPAPI. Sentinel self-test PASS; đã mở console tương tác PID 9268, chưa đọc khóa hoặc cấu hình provider. Không gửi credentials qua chat/args/log.
- **Auto-review chặn lệnh mở public HTTPS**, lý do cần phê duyệt rõ ingress Internet thay vì chỉ chuẩn bị. Lệnh chưa chạy, không đi đường vòng; tiếp tục phần preflight/input độc lập. Backend `docs/PAYOS_LIVE_SETUP_PROGRESS.md` ghi chính xác command/tác động/kiểm tra/cách dừng để xin duyệt.
- Chưa mở URL, gọi API payOS/register webhook, bật provider, tạo link/Order, thử tiền hoặc migration. Không commit/push. Mobile chỉ Markdown; không đổi Dart nên không chạy lại tests/analyzer, 40 focused PASS/analyzer0 và full 436 PASS/9 SKIP là các kết quả trước đó.

## 2026-11-20 — Commit/push đã xác minh và hoàn tất dọn cache

- Source Mobile commit `71adebe6ca102ed562d6dd3c891aaa4da296e9e4` đã push fast-forward lên `origin/main`; remote SHA khớp. Source Backend merge commit `427335de5d6d2a2bbf37839729422c00929d7686` đã push lên `origin/be/payment-main-integration-20261119`; remote SHA khớp. Không merge/push Backend main. Hai worktree được chốt sạch sau source commit; worktree BE gốc còn WIP được giữ nguyên.
- Dọn thêm 32 bin/obj của worktree tích hợp sau tests/push, khoảng 554,7 MiB; tổng artifact đã xóa khoảng **3.231,6 MiB (~3,16 GiB)**. Đều Git-ignored, không có tracked file/reparse và nằm trong root đã xác minh. Tests tạo lại một phần cache; con số không phải cam kết tăng đúng dung lượng trống của host. Giữ source/Git/worktree/DB/volume/backup/rollback image và cache Docker dùng chung.
- Runtime Payments local mới PASS, 10 DB fingerprint không đổi; 16 container khác giữ nguyên. Backend 1.030 PASS/69 SKIP, Mobile focused 40 PASS/analyzer0; public tunnel/ngân hàng thật/remote GitHub CI chưa kiểm thử. payOS vẫn OFF, không nhập keys hoặc thu tiền. Cập nhật Markdown này để ghi kết quả thực tế sau source push.

## 2026-11-20 — Payments local mới, chuẩn bị commit/push và dọn build/cache

- Người dùng yêu cầu tiếp tục, xử lý Git và dọn dung lượng; ưu tiên main nếu an toàn, còn rủi ro thì nhánh riêng. Mobile local/origin main khớp `4b77d34`, Backend giữ branch `be/payment-main-integration-20261119`, không merge main hoặc chạm Item Transfer WIP của worktree Backend gốc.
- Build và cập nhật riêng Payments local image `e5b000fe7265`, container mới `f84c1a138acd`; giữ container/image cũ stopped để khôi phục. Health/Gateway/read-only return 200/302, Bill thiếu JWT 401. Environment/credentials/ports/network giữ nguyên, MigrateOnStartup=false; payOS chưa bật, provider PayOS=0, không public tunnel/keys/thu tiền.
- Backup Payments mới ngoài Git, SHA/TOC PASS; chưa restore-drill trong gate này. Fingerprint **10 database service** trước/sau không đổi; 16 container khác không đổi lifecycle. Không migration/seed/SQL DML/API nghiệp vụ ghi. Backend evidence `docs/PAYOS_LOCAL_RUNTIME_RESULT.json`, `PAYOS_LOCAL_RUNTIME_AND_GIT.md`.
- Backend full mới **1.030 PASS, 69 SKIP**, không lỗi. Mobile focused chạy lại sau dọn cache **40 PASS/0 SKIP**, analyzer **0 issues**; full 436 PASS/9 SKIP là kết quả lịch sử cùng source Dart. PostgreSQL scratch 25 PASS và Nginx 9/9 PASS là evidence riêng, không ngân hàng thật E2E.
- Dọn khoảng **2.676,9 MiB** build/cache có thể tái tạo: Flutter build/flutter_build/hooks_runner và 114 bin/obj của bốn worktree test cũ. Kiểm tra absolute roots, Git-ignore/tracked files/reparse trước xóa; xử lý đường dẫn Windows dài bằng .NET. Focused tests tạo lại một phần cache. Giữ source/Git/worktrees/backup/volume/rollback image; không prune Docker toàn cục vì cache dùng chung chưa chứng minh thuộc riêng AICOS.
- 50 hash WIP hủy đơn ở worktree bảo toàn vẫn PASS. Chưa stage/commit DB dump/DPAPI/.env. Commit và push sẽ được xác minh từ Git cuối lượt; không suy ra thành công từ kế hoạch. Chưa bật enforcement hoặc payOS thật.

## 2026-11-20 — Hai browser GET payOS chỉ đọc theo phê duyệt

- Backend candidate sửa `PayOsEndpoints.cs`: Staff Takeaway chỉ đọc trạng thái đã lưu kể cả flag tạo mới OFF; proxy ép legacy return thành chỉ đọc bằng header, direct Web FE legacy vẫn giữ hành vi cũ. URL giả `status=PAID` không xác nhận tiền, không gọi provider hoặc phát sự kiện thu tiền. Thêm safe capability probe không orderCode, header phản hồi `X-Aicos-Return-Mode: read-only` và no-store.
- Proxy thêm đúng GET `/api/v1/payments/payos/return` và `/payos/result`; bỏ GET body/auth/cookie, chống client ghi đè header readonly. Trang HTML tiếng Việt tĩnh không phản chiếu query/không tự báo PAID, có no-store/CSP/no-referrer/nosniff. Mount HTML chỉ đọc trong Compose/test runner.
- Tests mới trong `PayOsTests.cs`, `TakeawayPayOsTests.cs` và fixture proxy. Backend focused **83 PASS/0 FAIL/SKIP**, actual Nginx HTTP transport **9/9 PASS**, network `aicos-payos-proxy-test-456e07010e` internal/no host port. Đã dọn scratch; 17 container cũ giữ nguyên ID/image/StartedAt/trạng thái. Provider/Gateway/auth/DB trong Backend test là doubles; không gọi ngân hàng thật hoặc DB vận hành.
- Python chỉ là HTTP fixture stdlib trong Backend tests, dùng executable từ image AI có sẵn với entrypoint thay thế; không viết Payment bằng Python, không đưa vào Mobile/khởi động AI thật. Các lượt kiểm thử trước và sửa temp-dir/cache/harness giữ trong runbook, không cộng vào tổng mới.
- Backend runtime chưa thay image: phải kiểm tra capability bằng GET không orderCode qua proxy trước khi công khai để tránh image cũ bỏ qua header. Chưa mở tunnel, nhập keys, bật feature hoặc thu tiền. Không migration/deploy/commit/push. Mobile chỉ đổi Markdown, không chạy lại Flutter tests/analyzer; 436 PASS/9 SKIP/analyzer 0 issues là kết quả lịch sử code Flutter hiện có.

## 2026-11-20 — Proxy webhook payOS kiểm thử thật trong Docker cô lập

- Backend candidate thêm `scripts/Test-PayOsWebhookProxy.ps1`, hai Python fixture stdlib tại `tests/fixtures/payos-webhook/`, evidence `docs/PAYOS_WEBHOOK_PROXY_TEST_RESULT.json`. Không thêm proxy/Backend code vào Mobile, không sửa Dart/Gradle.
- Kết quả cuối **6/6 nhóm PASS, 0 FAIL/SKIP** với Nginx thật: body UTF-8/chunked nguyên vẹn, loại Authorization/Cookie/forwarding/custom headers, chặn 7 method và route ngoài phạm vi/query/encoded/traversal; giới hạn 32 KiB. Fake upstream, không phải Gateway/ngân hàng E2E.
- Sửa FastCGI/uWSGI/SCGI temp paths vào tmpfs `/tmp` để giữ UID 101/non-root và filesystem read-only. Image cache cũ lỗi binary kể cả chạy bare được giữ nguyên; tải official Nginx stable 1.30.7 amd64 riêng, pin digest `caf4e1e...`. Harness đã sửa binding mảng tham số và snapshot JSON PowerShell trước lượt PASS; không che các lượt lỗi.
- Internal network scratch `aicos-payos-proxy-test-478cbfa1f1`, không host port/volume/credentials; đã dọn và query độc lập không còn scratch. **17 container có sẵn giữ nguyên ID/image/StartedAt/trạng thái**. Không truy cập DB nên không báo fingerprint DB PASS.
- Cập nhật runbook Backend đề xuất hai browser GET route an toàn; chưa code/mở rộng allowlist, chưa mở tunnel, nhập keys hoặc bật tiền thật. Không migration/deploy/commit/push. Chỉ Markdown Mobile thay đổi nên không chạy lại Flutter tests/analyzer; 436 PASS/9 SKIP và analyzer 0 issues là kết quả code trước đó.

## 2026-11-20 — Chuẩn bị tunnel payOS theo phê duyệt riêng

- Người dùng duyệt chuẩn bị tunnel HTTPS tạm, chưa duyệt mở công khai hoặc bật tiền thật. Backend candidate thêm `compose.payos-webhook.yml`, `infra/payos-webhook/nginx.conf`, `docs/PAYOS_LOCAL_WEBHOOK_TUNNEL.md`; không tạo proxy/server trong Mobile.
- Dự kiến chỉ POST đúng raw path webhook, chặn đường/method/query khác; không forward auth/cookie/headers nguồn, không retry/log body, port proxy loopback 18081, user không root, filesystem chỉ đọc, không credentials/DB mounts. Compose độc lập, yêu cầu image digest và network Gateway được review; không restart/recreate app.
- Compose parse PASS với digest/network giả và `--env-file NUL`, không gọi Engine/start/pull. Có warning không đọc được Docker user config trong sandbox; không coi đây là runtime readiness. Nginx thực thi, DNS, body forwarding, tunnel HTTPS và payOS thật NOT RUN. Chưa cài cloudflared/ngrok, mở URL, nhập keys hoặc thay runtime/feature/database.
- Return/result route vẫn chặn: cần review GET-only/read-only trước khi đáp ứng eligibility tiền thật; không công khai toàn Gateway hoặc bỏ guard. Các bước bật proxy/tunnel/cấu hình provider/thử tiền sẽ trình riêng sau preflight. Không migration/deploy/commit/push.

## 2026-11-20 — Source payOS Bill và Takeaway, chưa kích hoạt tiền thật

- Chốt validation: PostgreSQL bản cuối 25 PASS/0 SKIP, exit 0, cluster `7709937460186411043`, private network/tmpfs; đã dọn scratch. 26 checksum SQL/EF proposal PASS; 50 hash WIP được bảo toàn. HTTP payOS che toàn bộ headers/không follow redirect. Lượt lặp focused bổ sung chưa chạy do auto-approval đạt usage limit; 78 PASS là focused trước dòng che headers, các stage PostgreSQL cuối đã build/test cấu hình này. Không coi hạn chế tool là lỗi test hoặc cố chạy vòng qua approval.

- Đọc main `de7e011`, tái sử dụng PayOsGateway/callback. Main vẫn localhost; local chưa có provider PayOS/keys/URL công khai. Không suy ra đã sẵn sàng ngân hàng từ việc đã liên kết kênh.
- Backend candidate `be/payment-main-integration-20261119`: QR Bill dùng BillAttempt/journal/PAID outbox; Takeaway V3 dùng Payment theo orderId, không tạo Bill mới. Kiểm tra tenant/channel/recipient, signed create response/webhook, amount/code/HTTPS checkout, pending intent trước provider I/O, chống retry/duplicate, query và hold khi chưa đối soát. Không migration mới, flag mặc định OFF.
- Mobile cập nhật model/repository Bill và Takeaway, màn QR/chi tiết đơn/Bill và panel; tách QR widget/URL guard dùng chung. Backend chọn provider Bill; Main Takeaway dùng PayOS V3. Khôi phục qua GET, query chủ động, không tự PAID/đóng phiên hoặc thay Cash khi chưa đối soát. QR là URL checkout, chưa phải payload ngân hàng trực tiếp.
- File mới: `lib/utils/payment_checkout_urls.dart`, `lib/widgets/billing/payment_checkout_qr.dart`, `test/payos_payment_test.dart`, `docs/PAYOS_STAFF_INTEGRATION.md`. File sửa cụ thể được liệt kê trong tài liệu; giữ phần hủy đơn đang dở riêng.
- Flutter full **436 PASS, 9 SKIP**, focused **34 PASS**, analyzer **0 issues**, formatter PASS; responsive 360/393/430px. Backend full **1.024 PASS, 69 SKIP**, focused bản cuối **78 PASS/0 SKIP**. PostgreSQL scratch **25 PASS/0 SKIP**, provider/auth/service HTTP doubles, không phải Gateway/Redis/ngân hàng/Reporting E2E.
- Helper prompt ẩn/DPAPI ngoài Git: parser và sentinel self-test PASS, chưa nhập khóa thật. Backend `docs/PAYOS_STAFF_PAYMENTS.md` ghi gate provider, URL công khai và thử giá trị nhỏ. Không lộ credentials, gọi payOS thật, thay runtime/database/feature, deploy/commit/push. S01 đã thu Cash cũ vẫn cần đối soát riêng.

## 2026-11-19 — Chẩn đoán Bill báo thay đổi liên tục do giao dịch cũ

- Logs đối chiếu: GET Payments Bill 409 do Ordering `billing.legacy_payment`, nhưng HttpBillOrderingClient runtime biến mọi 409 thành `billing.stale`. Do đó Mobile báo sai thành “hóa đơn đã thay đổi” dù người dùng chỉ tải Bill.
- Query READ ONLY xác minh phiên S01 `56c92d69-9a12-4a8a-811f-eeeeb7593fcd` mở 04/11: 3 đơn, 1 Completed/Paid và 2 Ready/Unpaid, chưa có Session Bill aggregate. Payment Cash của đơn cũ `ORD-20261104-E5137B` đã Succeeded **208.000đ**, refunded=0. Không sửa/xóa dữ liệu hoặc thu lại tiền. Một Bill aggregate khác có POST Cash HTTP 200 trong logs lúc 16:31:32 UTC, không kết luận toàn bộ thanh toán bị lỗi.
- Sửa source Backend client Quote/Freeze truyền allowlist lý do đúng (legacy/empty/closed/discount review/cancel pending); lỗi lạ vẫn fallback stale, không leak raw upstream detail. Giữ nguyên fingerprint validation và toàn bộ guard chống thu trùng. Source ở candidate và worktree runtime-base hotfix; chưa thay Payments runtime vì phê duyệt trước chỉ cho Ordering.
- Mobile dùng mapping tiếng Việt đã có, không sửa UI/luồng tiền. Bổ sung `test/session_bill_backend_integration_test.dart`: phân biệt legacy/stale, không mở form Cash/checkout và không POST khi Bill chưa hợp lệ. Flutter focused **19 PASS**, formatter 0 thay đổi, analyzer **0 issues**.
- Backend trước fix tái hiện **6 FAIL/6 PASS**; sau fix runtime-base focused **41 PASS/0 SKIP**, có 12 HTTP typed-client Quote/Freeze cases. Candidate focused **12 PASS/0 SKIP** (chồng lặp); Docker build `aicos/payment:bill-conflict-reason-20261119` PASS, image `8615677d1358`, chưa start/thay container. Đây là EF InMemory/service/auth/HTTP doubles, không phải PostgreSQL/Gateway/ngân hàng E2E; không cộng focused vào full regression cũ.
- Phiên S01 cũ vẫn cần kế hoạch đối soát tài chính riêng, không bỏ guard hoặc tự loại đơn đã thu tiền ra Bill. Cập nhật Payments chỉ sửa thông báo, không tự hoàn tất/đóng phiên. Báo cáo Backend `docs/SESSION_BILL_LEGACY_CONFLICT_DIAGNOSIS.md`. Không migration, bật feature, thay credentials, deploy thêm hoặc commit/push.

## 2026-11-19 — Đã áp dụng hotfix Ordering local theo phê duyệt

- Người dùng duyệt cập nhật riêng Ordering local. Thay đúng image hotfix đã build/test từ runtime revision `396b7e8`; container mới `df05d9c1e342`, image `4938a60a4ee2`, bắt đầu `2026-11-19T16:24:54.499551321Z`. Không đưa Backend main candidate vào runtime.
- Live/ready và Gateway Orders metadata HTTP **200**; thiếu/sai JWT HTTP **401** ở cả direct và Gateway. USB điện thoại `506e58f8` → Gateway Android HTTP **PASS**. Không cần rebuild Flutter; người dùng thử lại giỏ hàng đang giữ.
- Giữ nguyên environment/credentials/JWT/ports/network/feature flags; MigrateOnStartup=false. Các container khác không có lifecycle restart/recreate theo Docker events. Container/image Ordering cũ giữ stopped tên `aicos-main-order-before-pos-hotfix-818fff49` để khôi phục khi cần. Không migration, seed, API nghiệp vụ ghi, commit/push hoặc thay các service khác.
- Verifier lần đầu dừng do so sánh labels quá chặt, không chấp nhận nhãn image mới `aicos.hotfix`; ứng dụng vẫn startup/health thành công. Sửa verifier cho phép đúng nhãn đó và kiểm tra lại read-only PASS, không recreate lần hai. Hash dữ liệu trước startup chưa được persist ở lượt đầu nên **không báo before/after fingerprint PASS**; chỉ ghi current fingerprint 13 bảng. Kết quả: Backend hotfix `docs/FIRST_POS_SESSION_RUNTIME_RESULT.json` và `docs/FIRST_POS_SESSION_HOTFIX.md`.
- Không tự tạo/gửi lại đơn thật để test. Tests code trước đó 29 PASS trên runtime-base, 38 PASS candidate và PostgreSQL cô lập 23 PASS vẫn là bằng chứng sửa guard; chưa coi là điện thoại E2E. Chỉ cập nhật Markdown Mobile nên không chạy lại Flutter analyzer/tests trong lượt runtime này.

## 2026-11-19 — Lỗi HTTP 409 khi gửi đơn đầu tiên từ bàn trống

- Gateway/Ordering logs xác nhận POST `/api/v1/orders/` tới Backend rồi bị `qr.session_changed` trong SessionBillingWriteGuard. CounterOrderRequests tạo phiên EF Added và Order trong cùng transaction; guard chỉ query session đã lưu nên từ chối phiên mới hợp lệ. Đây là lỗi Backend, không phải kết nối USB hay Bar chưa nhận.
- Sửa tại Backend candidate `be/payment-main-integration-20261119`: chỉ dùng session Added cùng Order Added nếu khớp Id/tenant/branch/table và OPEN; session cũ vẫn query dưới PostgreSQL lock, giữ guard PAID/đang thu tiền/phiên đóng. Không sửa DTO/API, Payment, schema/migration hoặc UI.
- Tạo hotfix độc lập `fix/first-pos-session-20261119` trong `%TEMP%/aicos-first-order-hotfix-20261119`, từ đúng revision runtime `396b7e8`, tránh kéo main mới còn thiếu migration. Application-source diff chỉ một guard, kèm `FirstTableOrderTests.cs`. Image `aicos/order:first-pos-session-20261119` build PASS, chưa chạy/chưa thay container.
- Test trước sửa tái hiện 1 FAIL/4 PASS. Sau sửa candidate focused **38 PASS/0 SKIP**; hotfix runtime-base focused **29 PASS/0 SKIP**; PostgreSQL scratch **23 PASS/0 SKIP**, có tám request đầu tiên cùng key chỉ tạo một Order/một session. Cluster `7709916023582572579`, đã dọn scratch; HTTP/auth/Menu bridges vẫn doubles. Không coi là điện thoại/Gateway/Redis E2E.
- Chưa thay image runtime theo giới hạn không deploy đã đặt; cần duyệt chỉ cập nhật Ordering local, giữ nguyên môi trường/ports/credentials/flags và MigrateOnStartup=false. Không gửi lại đơn thật, không apply migration, không commit/push. Báo cáo Backend `docs/FIRST_POS_SESSION_HOTFIX.md`.
- Mobile chỉ cập nhật Markdown nên không chạy lại formatter/analyzer/Flutter tests. GET Bill 409 do legacy payment là vấn đề riêng, không bỏ qua guard để làm test/gửi đơn thành công.

## 2026-11-19 — Khôi phục kết nối USB Backend trên điện thoại thật

- Chẩn đoán thực tế: Docker Engine 29.7.2 hoạt động; Gateway/Identity trả HTTP 200, các container aicos-main vẫn Up. Điện thoại CPH2333 (`506e58f8`) đã authorized nhưng `adb reverse --list` trống; app mặc định `http://127.0.0.1:8081` nên không đến được Gateway trên máy tính.
- Dùng helper hiện có `scripts/run-local.ps1 -PrepareOnly -DeviceId 506e58f8 -WaitSeconds 0` khôi phục riêng mapping `tcp:8081 -> tcp:8081`. Sau sửa: Android HTTP health PASS và GET danh sách chi nhánh qua điện thoại trả HTTP 200. Không restart/recreate Backend, không migration/DML/secret change.
- Không sửa code ứng dụng; formatter/analyzer/Flutter tests không chạy lại cho thay đổi Markdown và mapping USB này. Chưa tự đăng nhập hoặc gọi API ghi dữ liệu. Khuyến nghị chạy `powershell -NoProfile -File .\scripts\run-local.ps1` thay `flutter run` trực tiếp để helper kiểm tra kết nối và watcher phục hồi mapping khi chạy app; rút/cắm USB hoặc reset ADB có thể làm mất mapping.

## 2026-11-19 — Adapter ZaloPay sandbox và review schema local

- Triển khai API V2 `/staff/takeaway/{orderId}/online` GET/POST và `/{paymentId}/query` trong Backend candidate. Reuse OnlinePaymentCreation/PaymentProcessor/callback đã có; single-attempt guard chạy dưới Order lock, replay không tạo provider intent mới sau mất ACK hoặc trạng thái terminal. Không tạo bảng/Bill/migration mới cho adapter.
- Mặc định OFF; chỉ Development + flag server + ZaloPay Sandbox mode + đúng sb-openapi.zalopay.vn + TestPage=false + merchant hợp lệ. Không bật runtime hoặc dùng production credentials. Quyền Counter + live actor/tenant/branch/amount được kiểm tra tại BE.
- Nối repository QR với providerCode ZaloPay, version/scope/payload HTTPS validation; tái sử dụng màn QR, GET polling và POST đối soát riêng. MainOrderDetail mở màn xem giải thích kể cả chưa bật backend; không cho tạo giao dịch khi CanCreate=false. Mock V1/Demo vẫn giữ.
- Audit catalog trên aicos-main-postgres cluster 7703616372368646182 bằng transaction READ ONLY: Payment không pending; Ordering 3, Kitchen 1, Customer 1, Workforce 2 migration pending. Không DDL/DML/GRANT/seed, không restart/recreate container. Báo cáo Backend `LOCAL_SCHEMA_REVIEW_20261119.md`.
- Flutter full **427 PASS/9 SKIP**; sau thay đổi cuối cho nút QR mở trang giải thích, focused UI **16 PASS**, analyzer **0 issues**. Backend solution **993 PASS/66 SKIP** (BuildingBlocks 15, Identity 210, Integration 718/66 SKIP, Smoke 50). PostgreSQL scratch **22 PASS/0 SKIP**, gồm 2 test sandbox mới cho concurrent create và lost create ACK; cluster `7709907286060032035`, container `aicos-billflow-postgres-2caf7153f9`, đã dọn scratch. Các số focused/PG không cộng vào tổng regression vì có chồng lặp.
- SQL/locking dùng PostgreSQL thật nhưng provider/Identity/Menu/HTTP service transports vẫn là doubles. Chưa chạy ZaloPay sandbox bên ngoài, Gateway/Redis/điện thoại hoặc đối soát Reporting cho adapter mới. Không coi các test này là bank E2E. Diff check phần thay đổi PASS; giữ 50 hash WIP Backend gốc không đổi. Tài liệu `TAKEAWAY_ZALOPAY_SANDBOX.md`.

## 2026-11-19 — Đối chiếu và kết hợp Payment mới trên main

- Fetch Backend main `de7e011`, xác nhận PR #40/`31ecd64` đã có payOS, MoMo test và ZaloPay sandbox theo orderId. Không viết lại Payment đã có.
- Tạo candidate riêng `be/payment-main-integration-20261119` tại `%TEMP%/aicos-payment-main-integration-20261119`; merge `--no-commit`, sao chép CRUD WIP và xác minh 50 hash bản gốc không đổi. Giải quyết snapshot giữ cả Apriori và cancellation; chỉ đồng bộ TargetModel migration cancellation chưa apply, không sửa migration đã commit.
- Build PASS; Backend full 986 PASS/64 SKIP, focused compatibility/provider/Takeaway/cancellation 67 PASS (có chồng lặp); PostgreSQL scratch 20 PASS. Không dùng credentials/database vận hành. Báo cáo chi tiết Backend: `docs/PAYMENT_MAIN_INTEGRATION_REVIEW.md` trong candidate.
- Không sửa UI hoặc repository API Mobile trong task này. QR Takeaway V1 hiện vẫn Mock; Session Bill chưa có contract callback cho provider thật. Đề xuất ZaloPay sandbox trước, phân biệt AICOS TestPage nội bộ với sandbox ZaloPay thật; chưa chọn/bật provider runtime hoặc gọi ngân hàng.
- Main mới có migration Apriori và worker ghi dữ liệu sau startup, nên chưa được thay image runtime trước khi review schema/ACL/worker. Không apply migration/GRANT, deploy, commit/push hoặc thay secrets. Candidate còn MERGE_HEAD chờ commit theo yêu cầu riêng.
- Kiểm tra Mobile mới: Cash/QR Takeaway/Session Bill **32 PASS** (MockClient), analyzer **0 issues**, formatter không đổi. Full 424 PASS/9 SKIP ở task CRUD là kết quả trước đó; không báo thành provider E2E mới. Whole staged Backend diff có whitespace AI docs sẵn từ upstream; không sửa file không liên quan.

## 2026-11-19 — CRUD: hủy cả đơn an toàn trước khi Bar nhận

- Người dùng duyệt phạm vi trước-Bar; triển khai menu từng lượt → kiểm tra Backend → lý do/hộp thoại → operation/retry. Giữ Demo Mode; không mở hủy riêng món/CupV1, ghép bàn có khách hoặc thu tiền nhóm.
- File mới: `models/order_cancellation.dart`, `repositories/main_order_cancellation_repository.dart`, `screens/main_order_cancellation_screen.dart`, `test/order_cancellation_test.dart`, `docs/SAFE_ORDER_CANCELLATION.md`.
- Nối Main/TableDetailScreen, TableOrdersSection/OrderRoundCard; TableModel/repository hiển thị hủy đang chờ; BaristaTicket/Screen chặn thao tác khi Kitchen giữ phiếu. SessionBackendBill chặn form thu tiền lúc pending; bổ sung error mapping.
- Backend chỉ ở worktree reviewed `be/cashier-dashboard-main-sync`: operation/receipt, reserve/apply/commit/abort, worker retry, live authorization, legacy/financial/session guards. Hai migration additive chưa apply database đang dùng; feature OFF, không deploy/commit/push.
- Kiểm thử cuối: Flutter full `flutter test --dart-define=AICOS_MAIN_API=false` **424 PASS, 9 SKIP**; responsive 360/393/430px. Lượt đầu thiếu cờ Demo có 22 test Demo thất bại (402 PASS/9 SKIP), không tính là PASS và không sửa UI để chiều test sai mode. Analyzer cuối **0 issues**; formatter 14 file/0 đổi, diff check PASS.
- Backend solution regression **900 PASS, 64 SKIP**: BuildingBlocks 15, Identity 206, Services Integration 629/64 SKIP, Smoke InMemory 50. Sau tinh chỉnh guard cho phép heartbeat nhưng vẫn chặn chuyển/đóng phiên, focused cancellation **9 PASS** (chồng lặp, không cộng dồn). Hai cảnh báo test cũ CS0628/CS8620 vẫn tồn tại.
- PostgreSQL scratch cuối **20 PASS, 0 SKIP**: Bill 6, projection 1, discount 6, cancellation 6, SQL/ACL/rollback 1. Cluster `7709828010957238313`, loopback 59881, container `aicos-billflow-postgres-88b64e3677`, tmpfs/network riêng; runner đã dọn container riêng. Bộ SQL được áp dụng/lặp lại chính xác vào hai database service chỉ bên trong cluster test. Không kết nối database vận hành.
- Tests PostgreSQL dùng HTTP TestServer và SQL thật, nhưng Identity/JWT/Menu/service transports/ACK fault injection là doubles. Không tuyên bố Gateway/Redis/điện thoại/Web FE hoặc process-kill E2E đã PASS. EF model Ordering/Kitchen không còn pending changes. Hai migration cũ manual-discount giữ nguyên bytes; chỉ cập nhật checksum snapshot do thêm migration mới.
- Blocker: migration/ACL cần duyệt; hủy riêng món/Cup và override sau pha chưa có contract; đóng phiên sau hủy hết món chưa có chính sách không thu tiền.

## 2026-11-18 — Rà soát gói thay đổi để commit/push theo yêu cầu

- Người dùng yêu cầu commit và push phần đã ổn. Mobile giữ nhánh main; Backend dùng nhánh reviewed `be/cashier-dashboard-main-sync`, chưa merge Backend main. Remote đã fetch, không phân kỳ ở thời điểm kiểm tra.
- Gói Mobile gồm QR Takeaway test/recovery, receipt revalidation, Bill checkout/menu/Dashboard và giảm giá phiên bàn. Backend gồm QR recovery, local runtime helper/evidence, manual discount + migration/SQL proposal và tests. Không đưa hai thư mục dashboard export/tạm vào Git; không thêm secrets DPAPI/backup/private files.
- Dùng kết quả gần nhất của đúng code: Flutter 413 PASS/9 SKIP, analyzer 0 issues; Backend 620 PASS/57 SKIP và focused compatibility 31 PASS (chồng lặp), PostgreSQL scratch 13 PASS. Diff check và rà soát literal credential/private key trên file dự kiến PASS; không coi đây là audit bảo mật đầy đủ.
- Commit/push source không apply migration hoặc triển khai runtime. Giảm giá vẫn OFF, schema/GRANT/activation còn cần duyệt; CRUD món/ghép phiên/group payment chưa được báo là đã xong. Chưa xác minh CI của commit mới trên GitHub.

## 2026-11-18 — Triển khai giảm giá phiên bàn Backend/Mobile, dừng trước deployment

- Người dùng duyệt Cashier nhập %/VND kèm lý do, không cộng dồn khuyến mãi/không Bill 0đ; gọi thêm/hủy thì thu ngân kiểm tra và lưu lại mức giảm, không tự áp thêm.
- Backend worktree `be/cashier-dashboard-main-sync`: thêm GET/PUT manual-discount, Identity live authorization (cả role Cashier bổ sung), scope tenant/branch, khóa PostgreSQL cùng Add Order/Transfer/Freeze, fingerprint/revision/idempotency, phân bổ VND nguyên chính xác bằng BigInteger và append-only audit. Reuse discount_amount; không sửa giá/quantity/Cup/Claim/Sticker hoặc tạo Ledger mới.
- Sinh migration additive `20261118143317_OrderingSessionManualDiscount`: một bảng audit 13 cột, không thêm cột Order/không sửa migration cũ. Proposal gồm SQL expand, GRANT, READ ONLY preflight/verify, rollback chặn audit không rỗng, guard đúng database/cluster, timeout, SQL/EF checksum. Chưa apply vận hành. Cả SessionDiscount Enabled/GuardEnabled mặc định OFF; sau dùng phải giữ guard/image mới khi tạm tắt mutation.
- Mobile thêm `session_discount.dart`, `main_session_discount_repository.dart`, `main_session_discount_screen.dart`, `session_discount_form.dart`; menu Main mở form/API thật, 503/404 không giả lưu. Có xác nhận, lý do, thay thế/gỡ bằng 0, loading/retry; mất ACK giữ body/key, ACK xong GET lại current state để không sửa từ receipt cũ sau PAID.
- Shared Bill Quote thêm flag review additive, **chỉ serialize khi true**. `SessionBackendBill.canCollect` chặn trước form Cash khi cần duyệt lại; Bill panel có nút Kiểm tra giảm giá. Ordering Freeze kiểm tra lại; Payments chỉ allowlist mã lỗi review, không đổi Ledger. Giữ UI/theme/Demo.
- Backend regression **620 PASS / 57 SKIP / 0 FAIL**; focused actor/client/discount **31 PASS** sau annotation compatibility cuối (chồng lặp, không cộng). PostgreSQL riêng **13 PASS** (7 Bill + 6 discount), cluster **7709530390205382691**, loopback port 54201, aicos_billflow_test/tmpfs/network riêng; scratch dọn đúng ID/label. Kiểm tra concurrency/replay, Cash race/review, rollback/ACL. Identity/JWT/Menu/transport trong harness có doubles; không gọi đây là Gateway/device E2E. EF offline: model không còn thay đổi chưa có migration.
- Flutter targeted **36 PASS**, full **413 PASS / 9 SKIP / 0 FAIL**, analyzer **0 issues**, formatter/diff check PASS. Full stack real Identity/Gateway, Web FE và thiết bị thật cho tính năng này **NOT RUN**.
- Chi tiết: `docs/SESSION_MANUAL_DISCOUNT.md`; Backend `docs/SESSION_MANUAL_DISCOUNT_IMPLEMENTATION.md`, `docs/proposals/session-discount/`. Backend local vẫn image cũ, chưa bật giảm giá; cần gate migration/quyền và activation riêng. Sửa/hủy món sau submit, ghép phiên có khách và group payment vẫn BLOCKED contract; không tuyên bố toàn bộ CRUD đã xong.
- Không thay đổi database/quyền/credentials/flags vận hành, không restart/recreate app container, deploy, commit/push trong task này. Chưa cài bản mới lên điện thoại.

## 2026-11-18 — Menu thao tác Chi tiết bàn và đối chiếu CRUD/giảm giá

- Audit source Mobile và Backend worktree main-sync: Main chỉ cho menu Chuyển bàn/Lịch sử; chưa có API sửa/hủy riêng món sau submit, ghép phiên có khách hoặc giảm giá thủ công theo phiên. API hủy Order legacy không phải luồng an toàn theo trạng thái/Cup mới; không dùng để bypass Bar/Claim. Split API chỉ lưu phân bổ nháp, chưa thu từng nhóm.
- `main_table_detail_screen.dart`, `table_detail_screen.dart`, `table_detail_app_bar.dart`: thêm các lối vào menu và ghi nhãn trạng thái rõ ràng, giữ Demo. Kết thúc phiên mở Session Bill hiện có để Backend xác minh và user xác nhận, không tự đóng.
- `main_table_action_handler.dart`: nối menu tách bill tới Bill thật đúng phiên/chi nhánh và `MainSplitBillScreen`/repository có sẵn; session thay đổi thì chặn, 503 thì hiện lỗi và không giả phân bổ. Chưa bật SplitBill runtime. Chuyển bàn giữ guard/idempotency/đồng bộ Kitchen hiện có.
- `main_table_action_notice.dart`: thông báo chính xác phần Backend thiếu cho ghép bàn/giảm giá, không chạy mutation Demo hoặc trừ tiền cục bộ. `order_round_card.dart` đổi nhãn unavailable đúng nguyên nhân. **Chưa hoàn thành CRUD món/ghép bàn/giảm giá thật.**
- Người dùng chọn Cashier nhập % hoặc VND kèm lý do, chưa tự giảm theo hạng khách. Ghi đề xuất column/audit/idempotency/khóa quote trong Backend `docs/TABLE_OPERATIONS_AND_MANUAL_DISCOUNT_PROPOSAL.md`; đây là proposal, chưa tạo/apply migration, chưa code hoặc kích hoạt mutation. Còn cần chốt cộng dồn với promotion và Bill về 0đ.
- Thêm `test/main_table_menu_test.dart`: 7 test với MockClient, responsive 360/393/430px, role, không phát sinh ghi khi đọc notice/điều hướng đóng phiên, split 200/503. Targeted đầu 14 PASS; regression 6 file Main/Demo/transfer/split **72 PASS**, analyzer **0 issues**, formatter và `git diff --check` PASS. Không tính MockClient thành PostgreSQL/Gateway E2E; không chạy lại toàn bộ suite trong task UI này.
- Chi tiết: `docs/TABLE_DETAIL_OPERATIONS_STATUS.md`. Không thay database, credentials hoặc flags, deploy, commit/push. Chưa cài/chạy bản thay đổi này trên điện thoại.

## 2026-11-18 — Khôi phục USB Backend trên điện thoại thật

- Docker có đủ 13 container đang chạy, PostgreSQL/Redis healthy; Identity qua Gateway 8081 trả HTTP 200. Điện thoại 506e58f8 authorized nhưng `adb reverse --list` trống, khiến địa chỉ localhost của app không tới được Backend trên máy tính.
- Chạy helper sẵn có `scripts/run-local.ps1 -PrepareOnly -DeviceId 506e58f8 -WaitSeconds 0`: khôi phục reverse, xác minh Android HTTP PASS. Không restart/recreate container, đổi flags/credentials, migration hoặc gọi API ghi dữ liệu.
- Không sửa code ứng dụng nên không chạy lại analyzer/test suite; đây là kiểm tra đường kết nối thực tế, chưa kiểm thử đăng nhập hoặc thanh toán. Khi chạy app nên dùng `scripts/run-local.ps1 -DeviceId 506e58f8` để helper chuẩn bị và theo dõi USB thay vì chỉ `flutter run`. Chưa commit/push.

## 2026-11-17 — Bật Bill/Cash local theo phê duyệt và sửa checkout tại bàn

- Xác minh cuối: toàn bộ Flutter **392 PASS, 9 SKIP, 0 FAIL**, analyzer **0 issues**, `git diff --check` PASS. Lượt regression đầu 4 FAIL vì test tìm selector cũ; đã cập nhật test responsive/QR theo checkout mới, targeted hai file 25 PASS rồi full suite PASS. Không coi các live tests bị SKIP là E2E đã chạy.
- Build APK debug Main API thành công (`build/app/outputs/flutter-apk/app-debug.apk`, Gateway USB 8081). Chưa cài/chạy bản mới trên máy thật: ADB không thấy thiết bị ở hai lần kiểm tra cuối. Helper readiness ban đầu timeout Identity; kiểm tra lại Identity HTTP 200 và 13 container vẫn chạy, không restart thêm. Chưa thử thu tiền thật hoặc đóng phiên; QR local vẫn OFF, Collections dispatcher vẫn OFF.
- Người dùng xác nhận duyệt bật Bill/Cash local sau preflight/backup. Đã xác minh cluster 7703616372368646182, năm bảng Bill rỗng/quyền theo cột đủ, 6 phiên mở; giữ chặn riêng S01 có Order đã thanh toán legacy, không reset tiền hoặc đóng phiên.
- Backend worktree main-sync thêm one-shot `Enable-LocalBillCash.mjs`: backup bốn database private/ACL/SHA256 trước activation, machine key DPAPI riêng, thay đúng bốn container cùng image/credentials/JWT/ports; SessionBilling/Cash ON, QR và migration OFF, Barista API ON/worker in OFF. Machine auth/health/Gateway PASS, mọi fingerprint bảng và container khác không đổi. Không payment POST hoặc login smoke; không migration/GRANT/seed.
- Mobile sửa `paymentRequested` bị bỏ quên: vào thẳng `BillPaymentScreen` dùng chung Takeaway sau khi xác minh, xử lý một lần; PENDING QR chỉ mở status, Bill lỗi/PAID/thiếu quyền không mở thu mới. Ẩn selector cũ trong Bill Main, Demo giữ nguyên.
- Client/repository/controller giữ mã lỗi nghiệp vụ và thông báo đối soát đúng bàn, bỏ phiên rỗng nhưng không giả Bill 0đ hay giấu các Bill hợp lệ khác; QR OFF được mô tả đúng trạng thái.
- Targeted tests 46 PASS rồi 35 PASS (chồng lặp), analyzer 0 issues; giữ minh bạch lượt đầu compile fail do thiếu import PaymentMethod, đã sửa và chạy lại. Chi tiết: `BILL_CHECKOUT_LOCAL_FIX.md`. Không commit/push.

## 2026-11-17 — Khôi phục API Barista local cho điện thoại thật

- Phát hiện `/api/v1/kitchen/barista/tickets` trả 503 vì runtime `BaristaWorkflow__Enabled=false`; Gateway/queue API vẫn kết nối được. Schema `aicos_kitchen.kitchen` trên cluster 7703616372368646182 đã có migration Barista từ lần triển khai được duyệt trước.
- Theo yêu cầu xử lý Barista, chỉ recreate Kitchen trên cùng image/credentials/JWT/ports, đổi Barista API ON; giữ worker in OFF, migration OFF, Admission/CupV1/Billing OFF. Không build image, migration, GRANT, seed hoặc API ghi dữ liệu.
- Script `AICOS-BE/scripts/Restore-LocalBaristaApi.mjs` (worktree main-sync) preflight/health/auth/snapshot PASS. Kitchen/Gateway 200, GET thiếu/sai JWT 401; fingerprint mọi bảng Kitchen và container khác giữ nguyên. Bỏ container Kitchen cũ đã dừng/không có mounts sau xác minh, không xóa volume.
- Lưu local runtime overlay Barista ON/worker OFF và Markdown/evidence Backend. Không tạo JWT/tài khoản, tự đăng nhập hoặc nhận/hoàn thành phiếu trên dữ liệu thật; user cần refresh Barista để kiểm tra phiên đăng nhập hiện có. Chưa bật máy in thật hoặc tính năng tài chính Bill, chưa commit/push.

## 2026-11-17 — Chẩn đoán thông báo Bill chưa khả dụng trên điện thoại

- Kết nối USB/Gateway đã hoạt động. Logs Payments ghi GET `/api/v1/payments/bills` trả **503**; Ordering/Payments đều cấu hình `SessionBilling__Enabled=false`, dispatcher OFF. Source `SessionBillEndpoints` cố ý trả 503 ở feature gate; không phải thiếu toàn bộ API hoặc lỗi mạng.
- Kiểm tra Docker PostgreSQL bằng transaction **READ ONLY**: `aicos_payment.payment` đã có bốn bảng Session Bill; `aicos_ordering.ordering` có `session_checkouts` và `table_sessions`. SELECT/INSERT có sẵn; UPDATE theo cột lần lượt attempts=4, events=5, bills=7, checkouts=2, khớp proposal quyền hiện tại. Không suy ra thiếu UPDATE từ kết quả table-level vì quyền được cấp theo cột.
- Environment của Ordering/Payments/Kitchen chưa có `SessionBilling__MachineKey`; không hiển thị, tạo hoặc thay secrets. Chưa xác minh mọi nguồn cấu hình ngoài environment.
- Bước cần chuẩn bị riêng: preflight dữ liệu/schema đầy đủ, backup và cấu hình machine key liên service, sau đó duyệt bật Bill/Cash local. Không chỉ bật flag mù; chưa cho phép migration, GRANT, recreate hoặc mở tính năng tài chính ở môi trường đang dùng trong lần chẩn đoán này.
- Chỉ truy vấn metadata/config và đọc logs, không gọi API ghi, đăng nhập, thu tiền, sửa code nghiệp vụ, commit/push.

## 2026-11-17 — Khôi phục kết nối OPPO thật sau khi mất reverse

- CPH2333/506e58f8 được ADB nhận và authorized; Docker Engine 29.7.2, 13 container Backend main đang chạy. Gateway publish loopback 8081; cấu hình Main API của Mobile vẫn `http://127.0.0.1:8081`.
- Phát hiện `adb reverse --list` trống. Chạy helper có sẵn `scripts/run-local.ps1 -PrepareOnly -DeviceId 506e58f8 -WaitSeconds 0`; khôi phục USB 8081 → 8081, HTTP từ Android đến Gateway PASS.
- Khi chạy app, ưu tiên `scripts/run-local.ps1 -DeviceId 506e58f8` để kiểm tra Backend, chuẩn bị reverse và theo dõi kết nối. `flutter run` trực tiếp không gọi watcher của helper này.
- Không sửa code/config/credentials, restart/recreate container, gọi login hoặc ghi dữ liệu, bật feature QR vận hành, commit/push. Đây là connectivity check, không phải E2E đăng nhập/thanh toán trên điện thoại.

## 2026-11-17 — Takeaway QR contract và tích hợp thử nghiệm

- Đọc lại audit QR, Payment/Settlement, khóa/idempotency, callback, Reporting và source Mobile. Triển khai contract additive test-only theo orderId trong Payments worktree riêng; không tạo Bill mang về, migration hoặc sửa SessionBilling/Item Transfer V2.
- Mobile thêm `MainTakeawayQrRepository`, `TakeawayQrPaymentScreen`, entry QR theo capability thật trong Order Detail/ActionBar. Giữ Cash precheck/QR không yêu cầu ca, trạng thái Creating/Pending/Confirmed/Failed/Unknown, GET phục hồi trước create và key ổn định theo actor/Order. Không tự PAID hoặc đóng phiên.
- Thêm `qr_flutter`/`qr` để render token Mock từ Backend; luôn ghi rõ thử nghiệm, không phải QR ngân hàng. Kiểm tra scope/amount/proof/payload trước hiển thị.
- Backend contract bước đầu 3 PASS; Flutter QR doubles 5 PASS. Đang hoàn tất E2E PostgreSQL/Redis/Gateway và live Flutter, không dùng doubles để tuyên bố E2E PASS. Chi tiết và blocker chính sách FAILED/Manager tại `TAKEAWAY_QR_INTEGRATION.md`.
- Không đổi database vận hành/production secrets, không bật feature vận hành, deploy hoặc commit/push. Giữ nguyên sửa preview K80 đang có trước task.

### Kết quả cuối — Takeaway QR

- Flutter regression tuần tự **389 PASS, 9 SKIP**, analyzer **0 issues**. 5 QR doubles nằm trong regression; live QR chạy riêng qua Gateway thật, không cộng chồng thành test count mới.
- Backend Services integration regression **589 PASS, 51 SKIP**, gồm 4 case contract QR; các test PostgreSQL không có env vẫn SKIP. E2E mới **27 nhóm PASS, 0 FAIL**, cluster **7709126715418345513**, dữ liệu/credentials riêng, không publish port database. Ledger/Reporting khớp +70.000đ, QR không vào két; backup/restore Payment/audit/outbox khớp, container vận hành giữ nguyên và stack test đã dọn.
- Fix harness gồm HTTP post-frame chạy ngoài FakeAsync và cold-reopen sau callback; không coi các lượt FAIL/timeout trước là PASS. Combined legacy SessionBilling đã có một lượt durable-sync timeout; không thay code/timeout tài chính để che lỗi. Chi tiết tại `TAKEAWAY_QR_INTEGRATION.md`.
- BLOCKED: cho thu lại sau FAILED/Manager/finality; provider ngân hàng và rollout production. SIGKILL mọi commit boundary và điện thoại thật chưa chạy. Không cần migration mới. Backend được sửa trong worktree `be/cashier-dashboard-main-sync` của AICOS-BE, không đặt trong Mobile hoặc ghi đè nhánh V2 đang dở.

## 2026-11-17 — Không giữ preview hóa đơn cũ sau revalidation lỗi

- Tiếp tục phần Bill: sửa shared `customer_receipt_preview.dart` cho cả Dine-in/Takeaway. Nếu Backend không xác minh lại được dữ liệu trước in/export, gỡ preview cũ và khóa thao tác đến khi tải lại thành công. Lỗi printer sau khi xác minh thành công vẫn cho retry, không phát sinh Payment.
- Mở rộng `customer_receipt_k80_test.dart`: kiểm tra giữ preview khi printer lỗi; gỡ preview/khóa in khi proof lỗi; retry chưa phục hồi; đọc thành công rồi in lại. Tải lại cũng xóa thông báo in cũ.
- K80/API/Session Bill screen **22 PASS, 0 FAIL** sau khi sửa import test; không phải PostgreSQL/device E2E. Formatter PASS, analyzer **0 issues**, diff check PASS. Không đổi Backend, schema, dữ liệu vận hành, feature flags hoặc Payment/Bill ledger. Tham khảo `CUSTOMER_RECEIPT_K80.md`.

## 2026-11-17 — Chuẩn bị commit/push theo yêu cầu

- Người dùng cho phép commit/push phần Mobile đã hoàn thiện. Rà soát nhánh `main` đồng bộ `origin/main`, không cần merge/rebase; không đưa build APK, credentials hoặc file môi trường vào commit.
- Phạm vi gồm UI Cash/QR hiện có, receipt K80, logo chính thức và guard route/custody Cup đã có test; không bật tính năng vận hành hoặc thay Backend/database. Bỏ thay đổi dòng trống không liên quan trong repository chi tiết bàn.
- Dùng kết quả kiểm thử vừa hoàn thành: regression 382 PASS/8 SKIP, thêm 2 test receipt API PASS, analyzer 0 issues, Android debug build PASS. Máy in thật/Apple vẫn chưa kiểm thử; QR Mock không phải tích hợp ngân hàng thật.

## 2026-11-17 — Logo chính thức và hóa đơn khách K80

- Dùng nguyên ảnh logo người dùng cung cấp trong asset chung; thay logo đăng nhập, Home, Cashier, Bill/Payment, preview tem/hóa đơn; cập nhật 32 icon nền tảng và splash Android/iOS. Chi tiết/hash: [BRANDING.md](BRANDING.md).
- Chuẩn hóa snapshot hóa đơn Dine-in/Takeaway, món/SL/đơn giá/thành tiền và tùy chỉnh dài; phân biệt tạm tính với PAID có bằng chứng Backend. Nối GET branch thật, kiểm tra lại proof trước in/in lại, không in “Còn phải thu”, QR giả hoặc phí tự tạo.
- Tái sử dụng ba preview bằng widget chung, bổ sung loading/error/retry và Android PrintManager K80; chỉ báo mở dialog, không giả lập đã in. Không thay Payment/Session hoặc gọi endpoint tăng print count.
- Files: shared logo; customer receipt model/repository/widgets/printer; ba document adapters; Session Bill/Takeaway callers; optional Cash tender/change parser; Android print adapter/MainActivity; assets/icon/splash/pubspec; test K80/API và các kỳ vọng title/button liên quan.
- Flutter regression **382 PASS, 8 SKIP**; test contract mới **2 PASS** riêng (không PostgreSQL thật); K80 **9 PASS** nằm trong regression. Giữ nguyên các thay đổi CupV1/V2 và Cash/QR có trước task. Chi tiết phạm vi, giới hạn driver/hardware và dữ liệu: [CUSTOMER_RECEIPT_K80.md](CUSTOMER_RECEIPT_K80.md).
- Không sửa Backend, migration/database, bật feature, deploy hoặc commit/push. Máy in K80 thật và nền tảng Apple chưa kiểm thử.
- Kiểm tra cuối: formatter PASS, analyzer **0 issues**, Android debug APK **build PASS**, `git diff --check` PASS. Ảnh asset khớp SHA256 nguồn, không dựng lại logo.

## 2026-11-17 — Kết nối OPPO và tiếp tục QR theo Bill

- CPH2333 đã kết nối USB/authorized, HTTP Android → Gateway 8081 PASS qua helper có sẵn. Build/install/launch Main API PASS, foreground đúng app và không thấy startup error riêng PID. Chưa đăng nhập, tạo dữ liệu thử hoặc xác nhận thu tiền trên điện thoại.
- Start lại 13 container local hiện có theo dependency, giữ ID/image/env, migration/seed/SessionBilling/worker giữ OFF. Snapshot READ ONLY 10 database của cluster 7703616372368646182 khớp trước/sau; không đổi credentials/quyền/schema/dữ liệu.
- Thêm trang QR read-only về nghiệp vụ tài chính: mở sau createQr hoặc xem lại, polling GET 15 giây/on-resume, lỗi đọc/retry, PENDING/PAID từ proof Backend. Dùng lại panel/scope/repository, không tự xác nhận QR hoặc đóng phiên. Cảnh báo Mock ngay trước tạo QR vì contract hiện chỉ hỗ trợ Mock.
- Thêm widget tests và live test guard; Backend chỉ đổi test harness để callback ký do fixture giữ, không gửi webhook secret cho Flutter. Không đổi API/migration. Xem `SESSION_QR_PAYMENT_PROGRESS.md`.
- Kết quả regression và live QR được bổ sung sau khi chạy thực tế; không dùng kết quả Cash/E2E của checkpoint trước làm bằng chứng QR mới.

### Kết quả chốt — tiếp tục QR

- Full regression cuối trên code GET-only: **373 PASS, 8 SKIP**, `flutter test --dart-define=AICOS_MAIN_API=false`; QR widget suite cuối riêng **5 PASS** (chồng lặp, không cộng dồn). Analyzer **0 issues**, formatter/diff check PASS.
- E2E thật mới: **58 nhóm PASS, 0 FAIL, 3 BLOCKED**, exit 0, cluster test **7709090157328588841**. Flutter tạo một PENDING qua UI, Payments restart giữ attempt, chỉ hiển thị PAID sau fixture server ký callback; một attempt/một provider receipt, không Cash/đóng phiên tự động. Cash/shift/Serving/session close/retry/outbox và Reporting/Dashboard offline-recovery vẫn PASS, fixture 245.000đ Cash + 70.000đ QR Mock không đổi.
- Lần QR trước cluster 7708830465671856169 có **36 PASS/1 FAIL** ở live test sau callback Backend. Đã sửa harness chờ repository hết loading, pump frame và scroll control lazy; fresh E2E PASS là bằng chứng hiện tại, không coi callback-only là UI PASS. Bước kiểm tra từng bị quota auto-review chặn đã được chạy lại, không bỏ qua approval.
- Dọn đúng 11 test containers/network cũ đã stopped/mất tmpfs bằng guard label/name/network/no-volume trước run mới, không restart để giả giữ cluster. Runner mới tự dọn stack của mình; snapshot toàn bộ container có sẵn khớp ID/image/start/status/restart, không sửa database vận hành.
- Backend chỉ đổi hai file test harness và thêm `docs/SESSION_QR_UI_E2E.md`; không đổi service/API/EF migration hoặc bật feature chính. JSON `CASH_PRECHECK_E2E_EVIDENCE.json` là lần chạy cuối, 58 PASS/3 BLOCKED, unchanged=true.
- Điện thoại từng build/install/startup/connectivity PASS ở đầu bước, nhưng lần kiểm tra ADB sau cùng không còn thấy thiết bị. **Chưa cài bản QR cuối và chưa Cash/QR E2E trên điện thoại thật**. Không đổi Gradle, không chạy máy ảo hoặc thu tiền thử trên dữ liệu đang dùng.
- Các phần còn chờ: QR Takeaway cần duyệt Backend contract (`TAKEAWAY_QR_CONTRACT_REVIEW.md`); ngân hàng thật NOT RUN; 3 BLOCKED của suite là gross/net/refund/Manager, Identity đa role SERVER+CASHIER thật và global Bill counts. Item Transfer V2/printing/refund không mở lại, không commit/push/deploy.

## 2026-11-17 — Bill Detail và trang thanh toán Cash/QR

- Tái sử dụng màn Bill phiên, thêm `BillPageHeader`, `BillItemsCard` và `BillPaymentScreen`. Tách trạng thái bàn/thanh toán; giữ nhiều Order, customization, ghi chú, giá từ quote và các khoản chưa xác minh. Chỉ Cash/QR, không thẻ ngân hàng.
- Dine-in thu Bill/session; Takeaway vẫn dùng Order settlement. `CashCollectionForm` dùng chung, gợi ý tiền động, giới hạn số nguyên 100 triệu, checkbox nhận đủ và khóa xác nhận lặp. Đã bỏ dialog Session Bill không còn caller.
- Cash Precheck trước form, điều hướng mở ca/recheck hiện có, loading/error/retry; đối chiếu quote/phiên trước thu. Giữ idempotency/uncertain retry, QR PENDING/Backend confirmation, PAID không tự đóng phiên. Split mặc định ẩn; không kích hoạt transfer/group payment.
- Files: `lib/screens/{bill_payment_screen,session_bill_detail_screen,main_order_detail_screen}.dart`, `lib/widgets/billing/{bill_page_header,bill_items_card,cash_collection_form,session_bill_content,session_bill_payment_details}.dart`, public `OrderItemImage`; cập nhật widget/live test callers theo route mới. Giữ nguyên các sửa CupV1/V2 có sẵn trước task.
- Kiểm tra ban đầu: 50 test liên quan PASS, analyzer 0 issues. Full regression cần `--dart-define=AICOS_MAIN_API=false` vì test login/Demo mặc định mong dữ liệu Demo; lần chạy thiếu flag đã FAIL các kỳ vọng Demo và nhãn header cũ, đã sửa caller của nhãn mới. Kết quả regression/E2E cuối được bổ sung bên dưới.
- Không đổi Backend contract/code nghiệp vụ, không migration/ghi database vận hành, không bật feature production, không commit/push. Tham khảo `CASHIER_BILL_PAYMENT_UI.md`.

### Kết quả cuối 17/11 — Bill UI

- Formatter PASS, `flutter analyze`: **0 issues**; diff whitespace check PASS.
- Full regression `flutter test --dart-define=AICOS_MAIN_API=false`: **368 PASS, 7 SKIP**. Targeted suite sau khi đổi nút Thanh toán toàn hàng: **58 PASS** (có chồng lặp với regression, không cộng dồn).
- PostgreSQL/Redis/Gateway cô lập: **57 nhóm PASS, 3 BLOCKED**, exit 0. Cluster test **7708822047128227881**, PostgreSQL không publish host port, credentials/fixtures riêng; snapshot container hiện có giữ nguyên. Runner đã dọn toàn bộ container/network của lần test, không đụng volume vận hành.
- Flutter HTTP thật PASS: Cash Precheck thiếu ca → mở màn ca hiện có → recheck → form; phiên Bill nhập 50.000đ/thối 15.000đ → một PAID Bill/receipt; Takeaway qua precheck → một Order payment/receipt. Dashboard đúng khi Reporting offline rồi phục hồi ở 360/393/430px. Thu xác nhận cuối: Cash **245.000đ** + QR Mock **70.000đ**, tổng **315.000đ** trong fixture test, không phải doanh thu vận hành.
- API thật PASS: một Bill/nhiều Order, mất HTTP response + cùng-key retry, hai thu ngân race, gọi món/thu tiền đồng thời, PAID/chưa phục vụ đủ không đóng phiên, duplicate signed callback, Redis/service restart, outbox replay, Payment/Reporting/Dashboard đối soát, backup/restore dữ liệu test và từ chối rollback tài chính không rỗng.
- 3 BLOCKED kế thừa: chính sách gross/net/refund/Manager; tài khoản Identity thực tế đồng thời SERVER+CASHIER (request hiện lưu một role chuẩn, chỉ có Mobile unit contract đa role); tổng số Bill toàn chi nhánh chưa có contract. Không tự bổ sung role/JWT hoặc doanh thu giả để biến BLOCKED thành PASS.
- Chẩn đoán minh bạch: lần E2E đầu FAIL ở live UI timer/FakeAsync; đã sửa harness để post-frame HTTP precheck được khởi chạy ngoài FakeAsync. Lần hai FAIL health HTTP timeout 10s khi chạy cùng regression. Lần cuối chạy riêng đã qua health và UI thật. Không sửa timeout/contract Backend để che lỗi.
- QR ngân hàng thật, Flutter QR end-to-end và QR Takeaway mới: **NOT RUN/BLOCKED theo contract**. QR Mock chỉ chứng minh callback/state Backend. Không kiểm tra máy in hoặc điện thoại thật trong task này. Chưa phê duyệt/bật feature thanh toán phiên ở môi trường vận hành.
- Evidence máy đọc: Backend reviewed worktree `docs/CASH_PRECHECK_E2E_EVIDENCE.json` (57 PASS/3 BLOCKED, unchanged=true). Chỉ sinh test evidence, không đổi Backend code/API.

## 2026-11-16 — Khôi phục runtime Backend đầy đủ, giữ phạm vi Backend-only

- Người dùng yêu cầu bật runtime còn lại, sau đó chọn chỉ kiểm tra Backend. Đã start chín container hiện có theo phụ thuộc, không recreate/đổi image/config; PostgreSQL/Redis/Payments/Reporting đang chạy giữ nguyên start time. **13 container running**, health runtime PASS, không restart.
- Gateway **http://127.0.0.1:8081**: metadata mười downstream/public GET 200; chín protected GET trả 401 khi thiếu/sai token. Không tạo JWT/đăng nhập để ép dữ liệu 200, không gọi API ghi tiền hoặc mở ca.
- Waiter ban đầu chọn sai cổng AI 8011, thực tế publish 5211; đã sửa script lấy mapping HostConfig, xác minh AI khỏe và chỉ tiếp tục Gateway, không đổi config hoặc restart service đã PASS. AI business vẫn placeholder, Gateway ready/Swagger N/A theo source.
- Snapshot READ ONLY chín service DB/schema/ACL/history và role metadata khớp trước/sau mỗi startup; hai khoản lịch sử **2 outbox/2 facts/2 ACK, 258.000đ** giữ nguyên. Reporting role SELECT ngày 16/11 Việt Nam cho **0đ hôm nay**, đúng vì nguồn thu thuộc 04/11 và 06/11; không tạo dữ liệu giả cho Dashboard.
- CashierShifts ON cho Payments/Reporting; dispatcher/RequireOpenForCash/SessionBilling và worker/feature khác đang OFF giữ nguyên. Phần Bill phiên vẫn có thể báo chưa bật; chưa xác minh Dashboard có token thật hoặc RBAC/branch bằng API nghiệp vụ.
- Theo lựa chọn Backend-only, không chạy app/máy ảo/ADB reverse hay thay UI/Dart/test. Một test tùy chọn đang chuẩn bị đã được rút lại về đúng bản gốc; chỉ hủy shell formatter/test của lượt này, không dừng Dart process có sẵn. Không báo Flutter test/analyzer PASS khi chưa chạy; source V2 trước đó giữ nguyên.
- Báo cáo Backend docs/CASHIER_DASHBOARD_RUNTIME_RESTORED.md và docs/CASHIER_DASHBOARD_RUNTIME_RESTORE_RESULT.json. Tiếp theo kiểm thử API Dashboard có tài khoản hợp lệ trong phạm vi được duyệt; không tự bật worker, thu tiền hoặc SessionBilling.


## 2026-11-16 — Gate B đồng bộ hai khoản Cash lịch sử PASS

- Người dùng duyệt riêng đúng hai nguồn Cash **258.000đ** theo fingerprint plan. Preflight đầu dừng vì toàn bộ 13 container đã stopped (exit 0, không OOM, khoảng 19:44); không có ghi tài chính trong lần dừng đó. Chỉ bật lại PostgreSQL/Redis/Reporting/Payments hiện có, giữ ID/image/config, chín container còn lại vẫn dừng.
- Preflight mới xác nhận đúng cluster Docker 7703616372368646182, role/key/flags/quyền, bằng chứng tiền và trạng thái phiên gốc, không writer. Backup mới riêng Payment/Reporting theo cửa sổ không ghi và fingerprint trước/sau; restore scratch **5/5 PASS**. Không áp dụng schema, GRANT hoặc restore vào nguồn.
- Chạy đúng một one-shot đã kiểm thử: **2 collection_outbox, 2 Reporting facts, 2 ACK**, tổng **258.000đ** (208.000đ + 50.000đ). Giữ original Payment/OrderId, cashier/reference/PaidAtUtc tới vi giây; Recovered=true, ShiftId=null. Không thu lại tiền, tạo Payment/Bill/Order/ca mới hoặc đóng/mở lại phiên.
- Toàn bộ bảng ngoài hai ledger, schema/ACL/history và role metadata khớp baseline; trạng thái container khớp sau bước dependency start. Dispatcher OFF được theo dõi thêm 12 giây, không có record/ca phát sinh thêm. Không tự retry/rollback hoặc chạy lại main chỉ để chứng minh idempotency.
- Backend báo cáo docs/CASHIER_COLLECTION_RECOVERY_EXECUTION.md cùng execution/restore/dependencies JSON. Bộ 19 nhóm PostgreSQL/HTTP và 18 regression in-memory thuộc bước chuẩn bị trước, không tính thành test chạy mới hoặc E2E Mobile ở Gate B.
- Gateway/Identity/Menu/Table/Ordering/Kitchen/Workforce/Customer/AI vẫn dừng nên Mobile chưa dùng được toàn luồng. SessionBilling và các worker khác OFF, phiên legacy OPEN chưa chuyển đổi; hai khoản cũ giữ ngày 04/11 và 06/11, không cộng vào hôm nay.
- Mobile chỉ cập nhật Markdown, không đổi UI/Dart hoặc chạy Flutter suite. Không đọc/rotate secrets mới, không sửa PostgreSQL Windows, không deploy feature khác; giữ riêng source V2 đang dở.


## 2026-11-16 — Chuẩn bị one-shot Cash recovery Gate B

- Backend thêm ApprovedCollectionRecovery/CollectionRecoveryProbe trong test StackTools, hai dòng phân luồng mode và runner test scratch. Không sửa source service, API công khai, EF migration hoặc image/container vận hành. Không viết Backend trong Mobile.
- One-shot bắt buộc duyệt ghi riêng, fingerprint plan, đúng cluster/DB/role, allowlist hai nguồn Cash tổng **258.000đ**, original Payment/OrderId/actor/reference/UTC timestamp. Recovered=true, BillId/ShiftId=null; từ chối source/refund/scope/payload thay đổi. Capture theo transaction có khóa, commit trước HTTP; chỉ ACK 200 đúng EventId mới đánh dấu Delivered.
- PostgreSQL + receiver HTTP/Kestrel dùng production handler, role hạn chế và fixtures/keys riêng trong network internal/tmpfs, không host port: **19 nhóm PASS**. Bao gồm concurrent process, retry, crash sau commit, lost/wrong/202 ACK, machine auth, payload/source drift và quyền DELETE/UPDATE tiền bị cấm; bảo toàn vi giây. Scratch tự dọn đúng container/network có label, container vận hành không đổi.
- Regression mới CashierShift/CashPrecheck **18 PASS, 0 FAIL, 0 SKIP**, HTTP harness/in-memory/test doubles. Không cộng lẫn nhóm PostgreSQL với test case, không gọi đây là Mobile/Gateway full-stack E2E. Redis N/A cho đường recovery PostgreSQL/HTTP này, không tuyên bố Redis recovery PASS.
- Private proposed plan đã lưu ngoài Git từ preview cũ đã review, summary/hash ở Backend docs/CASHIER_COLLECTION_RECOVERY_PLAN.json; chỉ là kế hoạch, cần preflight mới và duyệt Gate B trước khi chạy. Không đọc/rotate key Gate A, không ghi collection thật, không tạo ca/khách hàng/JWT hoặc Bill giả.
- Báo cáo Backend docs/CASHIER_COLLECTION_RECOVERY_READINESS.md và docs/CASHIER_COLLECTION_RECOVERY_TEST_RESULT.json. Gate A giữ nguyên CashierShifts ON, dispatcher OFF, SessionBilling/worker khác OFF. Phiên legacy OPEN chưa được chuyển đổi hoặc tự đóng.
- Mobile chỉ cập nhật Markdown, không đổi UI/Dart hoặc chạy lại Flutter analyzer/test trong bước test tooling Backend này; source V2 đang dở giữ nguyên.


## 2026-11-16 — Gate A cấu hình CashierShifts PASS

- Người dùng duyệt tạo key Collections riêng và chỉ recreate Payments/Reporting. Preflight đúng Docker cluster 7703616372368646182, image đã kiểm thử, không thấy writer/request nghiệp vụ gần đây; không kết nối PostgreSQL Windows.
- Key random 32 byte lưu current-user DPAPI và backup config hai container được mã hóa ngoài Git, ACL current user/SYSTEM; roundtrip PASS. Key chỉ truyền qua env tiến trình/container, không ghi plaintext vào source/file/log. Không đổi DB credentials, JWT hoặc key Payment hiện có.
- Reporting rồi Payments đều **PASS** health live/ready, Swagger, Gateway metadata và 401/401 khi thiếu/sai token. Giữ nguyên image ID; chỉ thay flag CashierShifts Enabled và thêm MachineKey như đã duyệt. Các container khác, schema/data/ACL/history và role flags giữ nguyên.
- CashierShifts **ON** cho hai service, dispatcher **OFF**, RequireOpenForCash=false. Theo dõi thêm 12 giây: outbox/Reporting facts/ca vẫn **0**, hai nguồn Cash lịch sử giữ nguyên **258.000đ**. Không thu tiền, mở ca, tạo JWT hoặc ghi historical recovery.
- SessionBilling, expiry/recovery/print và feature khác tiếp tục OFF. Chưa kiểm thử đọc dữ liệu bằng token hợp lệ hoặc E2E Mobile; vùng Bill phiên có thể vẫn chưa khả dụng. Không xem 401 hoặc dữ liệu rỗng là Dashboard E2E PASS.
- Backend báo cáo docs/CASHIER_DASHBOARD_GATE_A_EXECUTION.md và docs/CASHIER_DASHBOARD_GATE_A_RESULT.json. Tiếp theo chuẩn bị/test cô lập one-shot recovery, rồi cần duyệt Gate B riêng trước ghi đối soát. Mobile chỉ cập nhật Markdown, không đổi Dart/UI hoặc chạy lại Flutter suite; V2 đang dở giữ riêng.


## 2026-11-16 — Preview đối soát Dashboard, chưa activation tài chính

- Audit tiếp CollectionDispatcher/CashierLedger/Reporting/SessionBill guards; truy vấn READ ONLY đúng Docker cluster 7703616372368646182, không thay đổi database, credentials, container hoặc flags.
- Hai khoản Cash thiếu collection tổng **258.000đ** (208.000đ + 50.000đ), số tiền khớp Order và scope thu ngân. Một record thuộc phiên legacy OPEN có ba Order, record còn lại thuộc phiên CLOSED; chưa có Session Bill tương ứng. Chi tiết IDs lưu private ngoài Git, tài liệu công khai chỉ dùng alias.
- Đề xuất giữ original Payment ID/OrderId/PaidAtUtc, Recovered=true, ShiftId=null; không tạo Bill giả, thu lại tiền, đóng/mở lại phiên hoặc đưa tiền cũ vào ca mới. Các khoản có ngày thanh toán 04/11 và 06/11, không đổi thành thu hôm nay để làm Dashboard có dữ liệu.
- Backend cập nhật docs/CASHIER_DASHBOARD_ACTIVATION_PLAN.md và thêm docs/CASHIER_DASHBOARD_ACTIVATION_REVIEW.md, docs/CASHIER_DASHBOARD_ACTIVATION_PREVIEW.json. Tách gate cấu hình key/enable API với gate ghi historical recovery; worker scan rộng chưa có one-shot allowlist nên chưa được phép tự bật.
- Regression mới CashierShiftTests/CashPrecheckTests **18 PASS, 0 FAIL, 0 SKIP**, HTTP harness/in-memory và test doubles, không phải PostgreSQL/Redis E2E. Không chạy Flutter analyzer/test vì chỉ sửa Markdown, không đổi Dart/UI; giữ nguyên source V2 đang dở.
- Chưa tạo machine key hoặc bật feature/dispatcher. Gate A cấu hình riêng Payments/Reporting đang chờ người dùng duyệt; SessionBilling, expiry/recovery/print và các feature khác vẫn OFF. Chưa tuyên bố Dashboard nghiệp vụ đã hoàn thành.


## 2026-11-16 — Hoàn tất migration bổ sung và Backend smoke feature OFF

- Người dùng duyệt riêng ba SQL Menu/Customer/GRANT sau preflight. Backup mới tám DB và restore cô lập **11/11 PASS**, **22 checksum PASS**, đúng cluster Docker 7703616372368646182, không có writers; PostgreSQL Windows không kết nối/thay đổi.
- **3/3 SQL COMMIT và xác minh PASS**: Menu mở rộng image_url; Customer thêm member_orders cùng bốn cột voucher, **backfill 0 dòng**; role Customer chỉ có SELECT/INSERT và UPDATE ba cột cancellation/audit trên bảng mới. Dữ liệu cũ, role flags, owner và cấu trúc cũ giữ nguyên. Không chạy lại SQL hoặc rollback.
- Verifier ban đầu dừng sau GRANT do ACL schema NULL được PostgreSQL materialize thành đúng ACL mặc định của owner. Đã chẩn đoán và xác minh lại toàn bộ READ ONLY; quyền hiệu lực không vượt phạm vi được duyệt. Ghi rõ lần dừng này trong báo cáo, không xem SQL thất bại hoặc tự replay.
- Tiếp tục gate runtime đã duyệt: **11/11 ứng dụng PASS**, PostgreSQL/Redis hiện có healthy, không recreate; Gateway metadata/DNS/TCP tới mười downstream PASS; chín protected GET routes đều 401 khi thiếu/sai token. Schema/ACL/data/history mười DB không đổi trong smoke, không tạo tài khoản/JWT hoặc gọi API ghi dữ liệu.
- Feature/worker tài chính, expiry, recovery, print và migration/seed giữ OFF. **Dashboard nghiệp vụ chưa bật**, hai khoản thu lịch sử và machine keys tài chính vẫn cần gate activation riêng. Không tuyên bố Mobile thanh toán/E2E hoặc production-ready từ runtime smoke.
- Báo cáo Backend: docs/RUNTIME_COMPATIBILITY_EXECUTION.md và docs/CASHIER_DASHBOARD_RUNTIME_SMOKE_EXECUTION.md cùng JSON bằng chứng. Mobile chỉ cập nhật Markdown; không đổi Dart/UI hoặc chạy lại Flutter/business regression; giữ riêng V2 đang dở.


## 2026-11-16 — Runtime smoke được duyệt, dừng trước ứng dụng do thiếu schema

- Đã bật đúng PostgreSQL/Redis hiện có, không recreate; health và Redis AUTH PING PASS. **0/11 ứng dụng được khởi động/thay thế** vì preflight phát hiện Menu image_url còn varchar(1000), model cần varchar(400000), và Customer thiếu member_orders cùng bốn cột voucher.
- Backend tái sử dụng hai EF migration pending ProductPictureUpload/HuntVouchers, chuẩn bị SQL có guard và một GRANT Customer riêng; chưa áp dụng vào Docker main hoặc PostgreSQL Windows. Backfill Customer từ loyalty note hiện có 0 ứng viên, proposal bắt buộc giữ kết quả 0; không tự xóa dữ liệu hoặc chạy rollback.
- Kiểm thử PostgreSQL tổng hợp cô lập **13 nhóm PASS**; backup tám database và restore vào cluster riêng **11 nhóm PASS**, fingerprints/schema/history khớp. Bổ sung Customer vào exporter model và mở rộng helper backup/restore; không sửa source ứng dụng, UI hoặc migration đã chốt.
- Báo cáo Backend: docs/CASHIER_DASHBOARD_RUNTIME_SMOKE_EXECUTION.md, docs/proposals/runtime-compatibility/README.md và các JSON bằng chứng tương ứng. Cần duyệt riêng hai expand và GRANT trước khi tiếp tục gate smoke runtime đã được duyệt; không xin lại quyền khởi động trong cùng phạm vi.
- Financial/recovery/expiry features/workers vẫn OFF; chưa đối soát hai khoản thu lịch sử, tạo JWT hoặc gọi API nghiệp vụ. Không chạy lại Flutter/business regression trong bước tooling/SQL proposal này; các count trước là checkpoint cũ. Giữ riêng code V2 đang dở.

## 2026-11-16 — Chuẩn bị phần tiếp theo khi chờ gate runtime

- Gate khởi động/thay container runtime đang chờ xác nhận riêng; lượt này không bật PostgreSQL/Redis/app, không đổi flags, secrets hoặc dữ liệu.
- Đối chiếu contract Payments/Reporting/Mobile, lập Backend `docs/CASHIER_DASHBOARD_ACTIVATION_PLAN.md`: tái sử dụng API/ledger/outbox hiện có, không cần endpoint hoặc migration mới cho phần này.
- Ghi rõ `CashierShifts:Enabled` vừa mở API đọc vừa ảnh hưởng capture trong payment; dispatcher có thể tạo collection lịch sử trước khi kiểm tra key gửi Reporting. Do đó không xem việc bật flag là thay đổi chỉ đọc hoặc tự bật dispatcher khi thiếu key.
- Phương án giữ recovered Cash ngoài ca mới, QR theo chi nhánh, metric confirmed collections khác net sales; cần preview hai record lịch sử và duyệt riêng trước ghi. Không sửa Bill/Payment business code, không tự tạo machine keys hoặc gán tiền cũ vào ca mới.
- Chỉ thay Markdown; không chạy lại Flutter/Backend tests hoặc dùng kết quả cũ như test mới. Sau smoke, tiếp tục các phần độc lập theo kế hoạch, giữ các gate tài chính đã chốt.

## 2026-11-16 — Chuẩn bị runtime Backend sau migration/GRANT

- Backend bổ sung `BackgroundJobs:ExpiryEnabled` cho ba worker hết hạn Order/phiên/Payment, **mặc định true giữ behavior cũ**; smoke đặt false để không tự sửa dữ liệu. Không đổi API/DTO, schema, cách tính tiền hoặc UI. Sáu host test mới PASS; full Backend **856 PASS, 51 SKIP, 0 FAIL**. Lượt test đầu dùng điều kiện đăng ký service có 2 FAIL do thời điểm nạp config của factory; implementation cuối kiểm tra ở ExecuteAsync và đã PASS toàn bộ.
- Thêm overlay `docker-compose.dashboard-smoke.yml`, chưa áp dụng: migration/seed/expiry/financial/recovery/print workers và feature flags OFF. **11/11 image candidate build PASS**, tag/label source pin `396b7e8596bb1d993272d6fe7c0620b6c62db7c4`, không đổi image/tag `:local` hoặc container đang có.
- Credentials hiện tại của **9 service đăng nhập PostgreSQL thật READ ONLY PASS**, đúng database/schema. JWT/Payment encryption key/DB/Redis config được giữ nguyên, không đổi mật khẩu. AI vẫn placeholder; Redis live auth/Docker DNS/HTTP smoke chưa chạy vì Backend chưa được bật.
- Backup config/credentials của 13 container bằng DPAPI ngoài Git, ACL Windows riêng; roundtrip PASS, không lưu plaintext. Audit thấy **2 khoản thu cũ chưa có collection**; các machine key tài chính chưa cấu hình. Chưa bật dispatcher hoặc tự tạo receipt/đối soát.
- Báo cáo Backend: `docs/CASHIER_DASHBOARD_RUNTIME_READINESS.md`, `docs/CASHIER_DASHBOARD_RUNTIME_READINESS_RESULT.json`, `docs/CASHIER_DASHBOARD_CANDIDATE_IMAGES.json`. Bước kế tiếp cần duyệt runtime smoke với feature OFF; không tự coi đó là duyệt bật Dashboard/tài chính. Gateway candidate dự kiến loopback 8081, khác binding cũ 0.0.0.0; chưa áp dụng.
- Mobile chỉ cập nhật Markdown, không đổi Dart/UI hoặc chạy lại Flutter tests; các kết quả Flutter/E2E trước đó là checkpoint cũ. Mọi container local còn stopped, source V2 đang dở giữ riêng.

## 2026-11-16 — Áp dụng riêng ba GRANT Dashboard trên Docker local

- Người dùng duyệt Ordering/Payments/Reporting; **3/3 file GRANT COMMIT và xác minh PASS** trên cluster `7703616372368646182`. Dùng proposal Payments mới, không chạy file cũ; Kitchen đã đủ quyền nên bỏ qua. 17 checksum SQL giữ nguyên, không đổi credentials/ownership/feature flags hoặc chạy migration.
- Đã lưu raw ACL/schema/table/column/owner/grantor và fingerprints trước/sau trong thư mục private ngoài Git, ACL Windows current user/SYSTEM. Bổ sung đúng 46 ACL entries Ordering, 44 Payments, 2 Reporting; không xóa quyền cũ, thêm grant option hoặc cấp quyền ngoài allowlist.
- **15 bảng mới** có SELECT/INSERT, **58 cột UPDATE** được kiểm tra; các cột bất biến trên bảng mới không thêm UPDATE, DELETE/TRUNCATE vẫn bị từ chối. SELECT thực tế dùng SET LOCAL ROLE; INSERT/UPDATE xác minh qua catalog, không ghi dữ liệu nghiệp vụ hoặc dùng mật khẩu service để đăng nhập trong bước này.
- Cả sáu DB vẫn **64 bảng/807 cột**, dữ liệu/fingerprint/history/constraint/index/owner không đổi; ACL Kitchen/Identity/Workforce và role metadata giữ nguyên. PostgreSQL bật cho maintenance rồi dừng; các container khác không đổi, Backend/Dashboard chưa bật.
- Lượt preflight đầu dừng trước GRANT do aclexplode không chấp nhận ACL array rỗng 0 chiều; đã tái hiện READ ONLY và sửa xử lý NULL, xác nhận 0 stage trước khi chạy lại đầy đủ guard. Không GRANT nào thất bại, không rollback/REVOKE tự động.
- Báo cáo Backend: `docs/CASHIER_DASHBOARD_GRANTS_EXECUTION.md` và `docs/CASHIER_DASHBOARD_GRANTS_EXECUTION_RESULT.json`. Bước tiếp là kiểm tra cấu hình/image/credentials/workers và kế hoạch rollout riêng. Không sửa Dart/UI hoặc chạy lại business regression; các kết quả E2E ở mục trước là checkpoint cũ.

## 2026-11-16 — Chuẩn bị quyền Dashboard sau migration

- Audit Backend READ ONLY xác nhận history mới, CONNECT/USAGE và role flags của Ordering/Kitchen/Payments/Reporting; Identity/Workforce đã có quyền bảng bao phủ các cột upstream. Không chạy GRANT/REVOKE hoặc đổi mật khẩu trên Docker local; PostgreSQL bật để audit rồi dừng, các container khác giữ nguyên.
- Proposal Payments mới chỉ bổ sung RefundToBankAccount vào history guard, giữ nguyên toàn bộ GRANT body; 16 checksum SQL cũ không đổi, thêm 1 checksum proposal mới. Đề xuất chỉ chạy 3 file cần thiết cho Ordering/Payments/Reporting; Kitchen đã đủ quyền nên bỏ qua.
- PostgreSQL cô lập với 4 role LOGIN thật, không sở hữu bảng: **26 nhóm PASS, 1 N/A**, kiểm tra guard sai đích/history/approval, quyền SELECT/INSERT trên 15 bảng mới, UPDATE từng cột, chặn immutable/DELETE/TRUNCATE/DDL/history write và cross-database CONNECT; chạy lại GRANT idempotent. INSERT/UPDATE dùng `WHERE false` để kiểm chứng quyền, không coi là business E2E. Kitchen không có bảng mới nên nhóm đó N/A.
- Backend bổ sung exporter offline và runner test; build/export, Node syntax, checksum và diff whitespace PASS. Hai lượt phát triển runner lỗi readiness/FATAL formatting được sửa, không tính thành PASS; chỉ kết quả cuối được báo cáo. Không sửa Dart/UI hoặc chạy lại Flutter/business regression trong task này.
- Báo cáo: Backend `docs/CASHIER_DASHBOARD_PERMISSIONS_REVIEW.md`, `docs/CASHIER_DASHBOARD_PERMISSIONS_AUDIT.json`, `docs/CASHIER_DASHBOARD_PERMISSIONS_TEST_RESULT.json` và `docs/proposals/cashier-dashboard-permissions/`. Chưa áp dụng quyền hoặc bật Backend/Dashboard. Ownership/quyền rộng trên bảng cũ được giữ nguyên, chưa phải hardening toàn hệ thống.

## 2026-11-16 — Áp dụng riêng bảy SQL migration Docker local

- Người dùng duyệt bước migration-only. Đã chạy tuần tự 4 expand Dashboard và 3 proposal upstream trên cluster Docker `7703616372368646182`; **7/7 stage PASS**, exit 0/COMMIT, không thay đổi PostgreSQL Windows. Trước chạy: backup sáu DB mới, restore 9/9, ACL backup, 16 checksum SQL, đầy đủ history và fingerprints đều PASS.
- Tổng sáu DB: **49 → 64 bảng, 626 → 807 cột**, thêm 15 migration IDs. Dữ liệu/cột cũ và history cũ giữ nguyên; 15 bảng nghiệp vụ mới rỗng; Identity UPDATE đúng **0 dòng**. Sau từng stage đã xác minh metadata EF và constraint validated.
- Một lần preflight dừng trước SQL do runner so sánh ID container ngắn/đầy đủ; đã sửa phép so sánh, xác nhận 0 stage/commit và chạy lại toàn bộ guard. Không stage SQL nào thất bại, không rollback tự động.
- PostgreSQL bật cho maintenance rồi dừng; các container khác giữ nguyên. **Chưa GRANT, đổi image, bật tính năng hoặc chạy API nghiệp vụ trên local**. GRANT Payments cũ phải cập nhật guard để nhận migration RefundToBankAccount rồi kiểm thử/duyệt riêng.
- Báo cáo Backend: `docs/CASHIER_DASHBOARD_SEVEN_SQL_EXECUTION.md` và `.json` tương ứng. Mobile không đổi Dart/UI; không chạy lại business regression cho task thao tác SQL/tài liệu. Các count test ở mục trước không phải lượt kiểm thử mới này.

## 2026-11-16 — Backup/restore đủ sáu database cho Dashboard

- Theo yêu cầu tiếp tục, mở rộng helper Backend bằng `-IncludeUpstream` để backup thêm Identity/Workforce, giữ mặc định bốn DB. PostgreSQL local chỉ bật trong lúc backup READ ONLY rồi dừng lại; không khởi động ứng dụng Backend.
- Backup thật đủ sáu DB lưu riêng ngoài Git, ACL chỉ current user/SYSTEM; restore trên PostgreSQL cô lập **9/9 nhóm PASS, 0 FAIL**, dữ liệu/fingerprint/cột/PK/FK/CHECK/index/history khớp. Kiểm tra manifest sai danh sách bị từ chối trước Docker PASS; parser PowerShell, PLAN và Node syntax PASS; **16 checksum SQL không đổi**.
- Chưa apply SQL/GRANT hoặc bật Dashboard; các gate đó vẫn cần duyệt riêng. Báo cáo Backend: `docs/CASHIER_DASHBOARD_SIX_DB_BACKUP_REVIEW.md`, evidence `docs/CASHIER_DASHBOARD_SIX_DB_RESTORE_RESULT.json`. Restore dùng `--no-owner/--no-acl`, không thay cho kiểm tra quyền vận hành.
- Không đổi Dart/UI; không chạy lại Flutter/Backend business suites cho thay đổi script backup và tài liệu. Các count regression ở mục trước là kết quả trước đó. Source V2 đang dở vẫn được giữ riêng.

## 2026-11-16 — Dashboard tương thích Backend main mới

- Ghép Backend `origin/main` vào nhánh review riêng, giữ nguyên source V2 đang dở. Fixture HTTP E2E xác nhận thương hiệu chờ thanh toán gói không được đăng nhập, sau đó kích hoạt bằng API thật với dữ liệu test cô lập.
- Mobile hiển thị thông báo tiếng Việt cho `tenant.awaiting_payment` và `tenant.deleted`, giữ trạng thái chưa đăng nhập. Sửa test fixture dùng đúng trường `errorCode`; không đổi UI Dashboard.
- Kiểm tra: Flutter **362 PASS, 7 SKIP**, analyzer **0 issues**, formatter 2 file không đổi; Identity/Dashboard targeted **25 PASS**. Backend regression **850 PASS, 51 SKIP**; full-stack Dashboard có enforcement **54 nhóm PASS, 3 BLOCKED**, PostgreSQL/Redis/Gateway thật và Flutter HTTP trên 360/393/430px. QR chỉ dùng provider Mock, không phải ngân hàng production.
- Tiền xác nhận cuối: Cash **210.000đ**, QR theo chi nhánh **70.000đ**, tổng **280.000đ** khớp ledger/Reporting/Dashboard. Không đưa QR vào két Cash. Blocker: chính sách net sales/refund, Identity cấp đa role thực tế và số lượng Bill toàn chi nhánh.
- Backend có thêm proposal riêng cho 5 migration upstream; không áp dụng lên database vận hành. Full restore cũ chỉ bao phủ 4 DB; Identity/Workforce cần backup/restore riêng trước rollout. Backend local vẫn stopped, chưa triển khai image/schema/features mới.
- Chi tiết Backend: `docs/DASHBOARD_MAIN_SYNC_RESULT.md`, `docs/proposals/cashier-dashboard-upstream/README.md`. Không trộn source Item Transfer V2 vào commit Dashboard.

## 2026-11-16 — Commit/push và backup/restore full

- Đã push Mobile main `945a467`; Backend review branch `be/cashier-dashboard-migration-review`: `3f57e79` gói SQL chuẩn bị và `98c2783` kiểm chứng backup full. Không merge/force-push Backend main; source V2/runtime chưa hoàn tất vẫn ngoài commit.
- Full restore cuối 7/7 nhóm PASS trên cluster test mới: bốn dump SHA256/size khớp, dữ liệu/fingerprint/schema/PK/FK/CHECK/index/history khớp. Backup private ngoài Git, không công bố dữ liệu hoặc credentials. Checker chuẩn hóa CHECK/index qua PostgreSQL TEMP tables, không bỏ qua constraints.
- Chưa apply migration/GRANT hoặc bật feature. Kiểm tra runtime cuối: các container aicos-main đang stopped, exit 0; Gateway không truy cập được. Restore test không start/recreate main và không xác định được tác nhân đã dừng stack. Trạng thái Gateway 200 trong báo cáo backup là checkpoint trước đó, không phải trạng thái hiện tại.
## 2026-11-16 — Phạm vi commit/push Dashboard và tiếp tục backup

- Người dùng yêu cầu commit/push phần đã kiểm chứng và duyệt backup/restore full, chưa migration. Mobile đưa tài liệu Dashboard/kết nối USB vào commit; source V2, ghi chú Barista local và thay đổi ngoài phạm vi giữ nguyên trong working tree.
- Backend origin/main đã có thay đổi mới và diverge với local; gói Dashboard gửi lên nhánh review `be/cashier-dashboard-migration-review`, chưa merge/force-push main hoặc áp dụng schema. Cần đối chiếu contract/migrations upstream trước rollout.
## 2026-11-16 — Chuẩn bị SQL Dashboard local và kiểm thử cô lập

- Backend tạo gói proposal theo đúng predecessor của bốn database Docker local: 10 migrations đã có, 15 bảng/5 cột; SQL forward/grants/unused rollback có guard database/schema/cluster, toàn bộ history và approval riêng. Không thêm bảng V2, không sửa migration EF đã chốt hoặc code nghiệp vụ.
- Rehearsal cuối PostgreSQL thật cluster `7708462343496974377`: 16 nhóm PASS/0 FAIL, schema-only main + dữ liệu mẫu tự tạo; kiểm tra 4 role LOGIN/ACL, sai đích/history dù count/max giống nhau, repeat refusal, backup/restore clone, unused rollback và refusal khi có dữ liệu mới. 24 bảng gốc trong bốn main DB giữ nguyên count/fingerprint; các container có trước giữ nguyên.
- Chuẩn bị `AICOS-BE/scripts/Backup-LocalCashierDashboard.ps1`: parser/PLAN PASS; full-data backup/restore main NOT RUN, cần maintenance riêng. SQL/schema/quyền/rollout local vẫn chờ duyệt, app vẫn có thể báo chưa khả dụng cho tới khi triển khai.
- Kiểm tra: StackTools build 0 warning/error; 32 test Backend liên quan PASS/0 SKIP, Flutter Dashboard 13 PASS, analyzer 0 issues, formatter 0 changes, diff whitespace và 13 SQL checksum PASS. Không coi widget/host doubles là HTTP E2E hoặc fixture restore là full main restore.
- Báo cáo và file đầy đủ: `AICOS-BE/docs/CASHIER_DASHBOARD_LOCAL_MIGRATION_REVIEW.md`, `AICOS-BE/docs/proposals/cashier-dashboard-local/README.md`, `REHEARSAL_RESULT.json`. Chỉ cập nhật Markdown trong Mobile; không restart services, apply/GRANT main, bật feature, deploy hoặc commit/push.

## 2026-11-16 — Dashboard local trả 404 do image cũ và schema chưa có

- Xác minh Gateway 200 nhưng logs Payments/Reporting trả 404 cho cashier-shifts/bills/collections. OpenAPI thật không có các route đó; các image đang chạy chưa chứa API Dashboard mới. Không phải lỗi kết nối điện thoại trong lượt này.
- Audit metadata ba database Docker bằng transaction READ ONLY, pin container/cluster: còn thiếu 6 bảng Ordering, 8 bảng Payments và 1 bảng Reporting trong tập prerequisite đã kiểm tra; không chạy SQL thay đổi. Chi tiết API, migration history và điều kiện rollout ghi tại [CASHIER_HOME_DASHBOARD.md](CASHIER_HOME_DASHBOARD.md).
- Chưa bật feature hoặc thay image vì schema/ACL cần duyệt trước. Không sửa business code, database, credentials, container hoặc commit/push. Không coi E2E trên stack test là đã triển khai local; không chạy lại Dart tests cho thay đổi Markdown.

## 2026-11-16 — Khôi phục kết nối Backend qua điện thoại USB

- Lần kiểm tra hiện tại: Docker/stack main đang chạy, Gateway `http://127.0.0.1:8081/health/live` HTTP 200; điện thoại `506e58f8` authorized nhưng ADB reverse trống. Không phải bằng chứng Backend chưa được khởi động trong lần lỗi này; chưa xác định thao tác làm mất mapping.
- Chạy runner hiện có `scripts/run-local.ps1 -DeviceId 506e58f8 -PrepareOnly -WaitSeconds 0`: Gateway/Identity PASS, thiết lập `tcp:8081 → tcp:8081`, HTTP từ Android thật PASS. Không cài lại app, không đăng nhập, không restart/recreate container hoặc thay đổi dữ liệu/schema/feature flags.
- Khi chạy từ terminal, dùng `scripts/run-local.ps1 -DeviceId 506e58f8` để có watcher khôi phục mapping trong phiên Flutter; `flutter run` trực tiếp không kích hoạt watcher. Chưa chứng nhận thao tác đăng nhập/thanh toán trong UI của phiên app đang mở.
- Kiểm tra cuối `scripts/check-local.ps1`: Gateway/Identity Ready, mapping PASS, Android HTTP 200. Formatter cấu hình 0 thay đổi, Flutter analyzer 0 issues, 13 test đăng nhập/chi nhánh PASS (HTTP doubles; không phải đăng nhập thật trên điện thoại). Diff whitespace PASS; không commit/push.

## 2026-11-16 — Cup transfer V2: route, guard và kiểm thử cô lập

- Người dùng duyệt chặn trộn phiên Staff V2 với đơn legacy/QR PayFirst; không tự chuyển dữ liệu cũ. Backend xử lý trong `AICOS-BE`, không đặt logic Backend vào Mobile.
- Mobile đọc route/bàn đích/reservation từng ly, khóa thao tác khi đang chuyển và gửi `expectedRouteVersion`. Giữ nguyên intent khi retry sau lỗi mạng; stale 409 không tự gửi lại bằng version mới. Nút chuyển món vẫn ghi rõ chưa bật.
- Files: `lib/models/main_cup_serving.dart`, `lib/repositories/main_cup_serving_repository.dart`, `lib/widgets/serving/main_cup_card.dart`, `lib/screens/main_table_detail_screen.dart`, `lib/services/main_backend_client.dart`, `test/main_cup_serving_test.dart`. Không đổi Demo Mode hoặc thiết kế Cashier Dashboard.
- Full Flutter regression 360 PASS/7 SKIP; lượt cuối formatter 6 file không đổi, analyzer 0 issues và 9 test Cup PASS. Có kiểm tra 360/393/430px. Đây là widget/repository tests; live test SKIP không tính PASS.
- Backend có saga/reservation/lease/fencing, exact unit Quote/Freeze/PAID, durable receipt và fulfillment theo owner hiện tại; ba migration additive/sáu bảng chỉ rehearsal trên PostgreSQL cô lập. Kết quả cuối, SQL/ACL và bằng chứng Gateway ghi trong `AICOS-BE/docs/ITEM_TRANSFER_V2_IMPLEMENTATION.md`.
- Kết quả Backend cuối: regression 866 PASS/52 SKIP/0 FAIL; V2 suite 25/25 PASS (24 host doubles + 1 PostgreSQL thật), Gateway stack 25 nhóm PASS/1 BLOCKED. SQL guarded expand/empty rollback/reapply và quyền service-role được kiểm chứng trên scratch/restored clones. Không cộng các lượt chạy trùng thành test mới; QR trong E2E là Mock.
- Mobile command UI, settlement coverage/list theo owner hiện tại, Web FE thực tế và Manager/tem in còn chưa hoàn tất. Xem [ITEM_TRANSFER_V2_INTEGRATION.md](ITEM_TRANSFER_V2_INTEGRATION.md). Chưa đủ điều kiện bật vận hành; không thay database chính, deploy hoặc commit/push.

## 2026-11-15 — Chốt Cash Precheck và kiểm tra điều kiện chạy local

- Người dùng cho phép commit phần Precheck đã hoàn tất và chuẩn bị checkout Backend sạch; không push. Giữ riêng phần V2 và ghi chú Barista local đang dở.
- Kiểm tra lại formatter 7 file Dart không có thay đổi, analyzer 0 issues, 11 test Precheck PASS. Kết quả regression/E2E đầy đủ của task Precheck vẫn được ghi ở mục dưới, không tính chúng là kiểm thử trên điện thoại thật.
- Audit PostgreSQL Docker local bằng transaction READ ONLY: cluster `7703616372368646182`, 7 database theo service, 48 bảng tính cả EF history; số dòng và fingerprint trước/sau không đổi. Không phải PostgreSQL Windows `aicos_db`. Chỉ bật PostgreSQL sẵn có để đọc rồi trả về trạng thái dừng ban đầu; chưa khởi động Backend.
- Runtime còn dùng image cũ và thiếu 15 bảng/5 cột so với EF model Backend sạch, gồm Session Billing/Cashier Shift và các prerequisite Ordering. Chưa chạy bản mới với dữ liệu local, chưa bật enforcement hoặc apply migration. Chi tiết/schema thiếu và bước chờ duyệt tại `AICOS-BE/docs/LOCAL_PRECHECK_DEPLOYMENT_READINESS.md`.

## 2026-11-15 — Precheck ca trước form Cash

- Thêm repository precheck và helper điều hướng dùng chung cho Session Bill/Mang về: loading, fail closed, nhắc mở ca qua màn hiện có, GET lại khi quay về, refresh Bill/Order rồi mới hiển thị form. Không đổi Dashboard hoặc Demo, không gọi precheck cho QR/replay kết quả chưa rõ.
- Backend thêm GET Payments cash-precheck và HTTP Identity /auth/me verifier cho precheck/cả hai POST Cash. Giữ guard transaction/actor lock và idempotency hiện có; không migration hoặc truy cập database xuyên service. Quyền/tài khoản đổi được đọc lại thay vì tin JWT cũ. Chi tiết tại `docs/CASH_PRECHECK.md`.
- Test regression: solution Backend **842 PASS/51 SKIP** (Services 574/51, BuildingBlocks 15, Identity 203, Smoke 50); Flutter **358 PASS/7 SKIP**, 11 test precheck tập trung PASS, formatter PASS/analyzer 0 issues. E2E ON/OFF đều **56 nhóm PASS/3 blocker cũ**, exit 0. ON đối soát 315.000đ/7 receipt, OFF 420.000đ/10 receipt khớp Payment/Reporting/Dashboard. Dine-in mở ca qua điều hướng rồi recheck và Takeaway UI đều PASS; JWT cũ bị chặn sau role/branch change. Không tính probe Takeaway lỗi do bấm khi nút còn disabled là PASS; đã sửa chờ enabled và chạy lại. Stack test cuối đã dọn, container có trước không đổi. Source V2/Barista local giữ ngoài phạm vi; không commit/push theo yêu cầu task mới.

## 2026-11-15 — Mở/kết ca bằng UI qua Backend thật

- Thêm `test/cashier_shift_live_stack_test.dart`: hai probe OPEN/CLOSE dùng Identity/Gateway HTTP thật, kiểm tra nút xác nhận, chưa mutation trước checkbox, đúng actor/branch, một ca OPEN, kiểm đếm/ghi chú và reload lịch sử.
- Runner Backend dùng UI mở ca trước Cash test, kiểm tra PostgreSQL stale version 409, rồi dùng UI kết ca/retry không đổi số liệu đã chốt. Không thêm/sửa API, schema hoặc code nghiệp vụ.
- Dùng worktree từ `27ab924`, giữ riêng V2/Barista local. Không chạm DB vận hành. Báo cáo hiện trạng và phân biệt test SKIP/hạ tầng tại `docs/CASHIER_SHIFT_UI_E2E.md`.
- Formatter PASS; analyzer 0 issues; regression Flutter 347 PASS, 6 SKIP. E2E cuối **53 nhóm PASS, 3 BLOCKED, 0 FAIL**, exit 0, cluster `7708345966499213353`; OPEN/CLOSE UI và PostgreSQL stale version 409 PASS. Cash 210.000đ + QR 70.000đ = 280.000đ/6 receipt khớp ba nguồn. Container có trước không đổi; stack test cuối đã dọn. Các lượt Engine tắt hoặc probe animation bị lỗi không tính PASS; sửa clock của test, không đổi luồng ứng dụng.

## 2026-11-15 — Cashier Dashboard full-stack validation

- Thêm `test/cashier_dashboard_live_stack_test.dart`: Identity/Gateway HTTP thật, Home/Overview/ca/navigation, 360/393/430px, no-shift/OPEN/CLOSED, khoảng ngày UTC+7, Reporting offline/recovery và xóa dữ liệu controller sau đổi actor. Không dùng Demo/MockClient để báo API thành công.
- Bổ sung test thao tác Cash UI thật trong `test/session_bill_live_stack_test.dart`: Bill 35.000đ, khách đưa 50.000đ, hiển thị trả lại 15.000đ, checkbox xác nhận và receipt PAID từ Backend. Probe này chỉ chạy khi runner cấp `AICOS_CASH_UI=true`.
- `lib/services/main_backend_client.dart` dịch hai mã lỗi yêu cầu ca; `test/cashier_shift_test.dart` thêm hai case kiểm tra thông báo. Không thay theme, screen/business flow hoặc Demo Mode.
- Backend diff riêng: cờ `CashierShifts:RequireOpenForCash` mặc định false; authoritative guard trong transaction/actor lock, fail closed nếu cờ yêu cầu bật nhưng service ca tắt. Không thêm migration hoặc endpoint, giữ QR và receipt recovery ngoài két. Không viết Backend trong Mobile.
- Chuẩn hóa LF/manifest SQL để checksum portable; không đổi DDL/EF migration. E2E test dùng PostgreSQL tmpfs/Redis/network/JWT riêng, không chạm Windows PostgreSQL hoặc `aicos_db`. Giữ nguyên V2 đang dở, test source ổn định `9161e23` + diff Cashier trong worktree tạm.
- Kiểm tra hiện có: Backend solution **832 PASS, 51 SKIP** (Services **564/51**, BuildingBlocks **15**, Identity **203**, Smoke **50**); Flutter **347 PASS, 4 SKIP**, analyzer **0 issues**, formatter PASS. Các SKIP hạ tầng không được tính là PostgreSQL hoặc HTTP E2E đã chạy.
- Stack bật yêu cầu ca ON: **49 nhóm PASS, 3 BLOCKED**; Cash 175.000đ + QR 70.000đ = 245.000đ. OFF: **50 nhóm PASS, 3 BLOCKED**, exit 0; Cash 315.000đ + QR 70.000đ = 385.000đ/9 receipt. Cả ba nguồn Payments/Reporting/Dashboard khớp; Cash UI thật PASS sau sửa FakeAsync của test. Container có trước không đổi; toàn bộ tài nguyên lượt cuối đã dọn. Không tính lượt bị ngắt/lỗi là PASS. Chi tiết/file/API/checklist tại `docs/CASHIER_DASHBOARD_E2E_VALIDATION.md`.
- Blocker: Identity thật chỉ lưu một role; thiếu tổng Bill toàn chi nhánh; gross/net/refund/Manager policy chưa chốt. QR ngân hàng, máy in và thiết bị Android thật NOT RUN. Không mở Item Transfer V2/group payment, không bật feature vận hành/deploy.
- Người dùng bổ sung yêu cầu commit phần hoàn tất sau kiểm thử. Chỉ stage diff task đã xác minh trong từng repo; loại V2/local Barista rollout khỏi commit; chưa push.

## 2026-11-15 — Cashier Home Dashboard

- Người dùng đổi ưu tiên: tạm dừng Cup-Level Contract V2 và thực hiện Dashboard theo prompt/hình mới. Giữ nguyên code Backend V2 đang dở, không reset/xóa/commit; phần đó còn lỗi build và không được dùng để báo cáo E2E Dashboard thành công.
- Triển khai Home Thu ngân: header nâu AICOS, avatar chữ đầu/tên/email thật từ session, branch theo quyền; card ca OPEN/CLOSED/chưa mở, thời lượng động; Cash trong ca và tiền két; summary khoản thu chi nhánh theo khoảng ngày; thao tác nhanh; Bill chờ đã tải; hoạt động và điều hướng.
- Thêm Overview với lọc ngày UTC+7 tối đa 93 ngày, donut Cash/QR/khác, lọc lịch sử; không tạo growth, không cộng QR vào két, không gọi khoản thu là lợi nhuận. Các section lỗi độc lập, kiểm tra scope/tổng/receipt, bỏ response cũ sau đổi phạm vi và không tự phát mutation khi refresh.
- Bottom navigation Cashier: Home/Bàn/Hóa đơn/Ca thu ngân/Cá nhân. Tái sử dụng màn ca, Session Bill Detail, Orders/Serving/Takeaway; giữ đường vào Barista cho tài khoản kiêm nhiệm. Demo và navigation không có quyền Counter giữ nguyên. Mở Bill kiểm tra lại đúng session, không thanh toán riêng order bàn.
- File mới: `models/cashier_dashboard_data.dart`, `repositories/main_cashier_dashboard_repository.dart`, `controllers/cashier_dashboard_controller.dart`, `screens/cashier_overview_screen.dart`, các widget trách nhiệm riêng trong `widgets/cashier/`, `test/cashier_dashboard_test.dart`. Sửa `main_staff_screen.dart`, `app_bottom_navigation.dart`, `order_session_bill_navigation.dart` và assertion Header trong `main_staff_flow_widget_test.dart`.
- API giữ nguyên: Identity me/branch, Payments shifts, Reporting collections theo from/to/branch, Ordering sessions/capabilities/transfers, Payments Bill theo session. Đọc Bill theo đợt sáu phiên; không tải toàn bộ lịch sử. Không thêm API, không viết Backend trong Mobile, không bật feature hoặc sửa ledger.
- Blocker/giới hạn: chưa có enforcement flag ca OPEN cho Cash, tổng Bill toàn chi nhánh, Bill orderId Takeaway, feed tách/gộp nhóm hoặc ảnh/mã nhân viên. Giữ thông báo chưa xác minh; shortcut thanh toán nhóm chưa khả dụng. Các số liệu trong hình không được hardcode vào app.
- Kiểm thử mới: **13/13 PASS** gồm read-only/scoping/feature OFF/multi-role/ba kích thước/navigation khi Table API lỗi và loading không giả định chưa có ca. Không coi MockClient là integration PostgreSQL thật. Chi tiết tại `docs/CASHIER_HOME_DASHBOARD.md`.
- Kiểm chứng cuối: formatter PASS; `flutter analyze` **0 issues**; `flutter test --no-pub --dart-define=AICOS_MAIN_API=false` **345 PASS, 2 SKIP**, không FAIL. Hai test live HTTP cần môi trường riêng vẫn SKIP; chưa chạy PostgreSQL/Gateway E2E Dashboard. Lượt chạy đầu sai Demo test mode và assertion Header cũ đã được xử lý, không tính lượt FAIL đó là PASS. Không commit/push, deploy, thay Gradle hoặc bật feature.

## 2026-11-15 — Xác minh thiết kế chuyển món thật theo CupId

- Người dùng đồng ý nguyên tắc MVP: ly chưa pha/chưa Claim, hai phiên OPEN cùng chi nhánh, giữ Order/ticket/CupId, không sửa PAID, bảo toàn tiền và không tự release khi timeout. Lượt này hoàn thiện thiết kế/kiểm chứng cô lập, không triển khai API hoặc UI chuyển món vận hành.
- Đối chiếu code thực tế: Quote chọn toàn Order theo TableSessionId; PaidAsync yêu cầu cùng phiên gốc và Amount=FinalAmount rồi đánh dấu cả Order; Kitchen PAID đánh dấu cả ticket; Close xét phục vụ theo Order. Vì vậy đổi TableId hoặc Quantity giao diện không đủ an toàn.
- Thiết kế nghĩa vụ tài chính: một bản phân bổ hiện tại/CupId thuộc Ordering; Payments freeze manifest unit unique. Giữ nguồn Order/OrderItem/giá bất biến, không tạo Order/ticket/tem mới. Quote V2/PAID V2 và unit fulfillment phải chứa unit identity, allocation/route version và hash để không có một ly trong hai Bill.
- Backend chuẩn bị sáu bảng SQL prototype với guard chính xác database/cluster: ba bảng Ordering, hai Kitchen, một Payments. Không sửa EF model hoặc migration đã chốt; chưa tạo EF migration V2 và không apply database vận hành. Có proposal ACL theo cột, checksum và rollback chỉ khi bảng mới rỗng, từ chối khi có audit.
- PostgreSQL/Redis test riêng: **15 nhóm PASS, 2 BLOCKED, 1 NOT RUN**; ví dụ nguồn 150.000đ giảm 50.000đ, đích 40.000đ tăng 50.000đ, tổng giữ 190.000đ. Đã thử unique Cup/ordinal, replay/hash conflict, race reservation, transaction rollback, Redis restart, nguồn admission không đổi, serving query theo phiên hiện tại, ACL và rollback có guard. Đây là transaction sketch/fixture và CupAdmissionWriter thật, **không phải API Cash/QR/Serving/Close V2 đã hoạt động**.
- Compatibility/CupV1/Bill: **48 PASS, 9 SKIP**; integration regression Backend: **561 PASS, 51 SKIP**. Hai test mới xác nhận Quote/PAID V1 từ chối manifest phần ly; không dùng PASS phát hiện giới hạn làm bằng chứng đã sửa chức năng.
- File Backend mới: `tests/AICOS.Billing.StackTools/ItemTransferDesignProbe.cs`, `tests/AICOS.Services.IntegrationTests/ItemTransferCompatibilityTests.cs`, hai runner `scripts/tests/item-transfer-design*.mjs`, `docs/proposals/item-transfer/`, `docs/ITEM_TRANSFER_TECHNICAL_VALIDATION.md`, evidence JSON; nối mode test-only từ `AICOS.Billing.StackTools/Program.cs`. Không đăng ký endpoint/worker vận hành.
- Mobile chỉ cập nhật tài liệu `ITEM_TRANSFER_APPROVAL_SUMMARY.md` và log này; không đổi Dart/UI. Blocker: contract Quote/Freeze/Unit PAID V2, reservation guard Barista/Serving, serving projection và đóng phiên theo unit. Process-kill/HTTP lost ACK, Web/Mobile E2E chuyển món, PayFirst/relabel/khuyến mãi/refund chưa hoàn tất.
- Toàn bộ container có trước giữ nguyên theo evidence; runner dọn đúng tài nguyên test của nó. Không kết nối/ghi database chính hoặc PostgreSQL Windows, không thay credentials/JWT, không bật feature, deploy, commit/push.
- Kiểm tra cuối Mobile: analyzer **0 issues**, regression liên quan **14/14 PASS** (`table_transfer_split_test.dart`, `main_operational_completion_test.dart`); không sửa Dart/UI. Hai file C# test mới đã chạy formatter; proposal SHA256 và Git diff whitespace checks PASS. Bằng chứng SQL cuối dùng cluster **7708093778038202403**. Báo cáo Backend đã sửa xong encoding tiếng Việt sau khi công cụ xét duyệt hoạt động trở lại.

## Chuyển bàn bền vững và phân nhóm Bill — đã kiểm thử cô lập

- Chuyển bàn thật dùng journal/outbox tại Ordering, giữ SessionId và Bill gốc; Kitchen ACK sau commit. Mobile phân biệt `PENDING_SYNC` và `COMPLETED`, giữ key/body khi retry, chặn thao tác trùng, chọn bàn theo khu vực, xem lịch sử và điều hướng đến bàn đích khi xác minh xong.
- Hóa đơn phiên bàn có quản lý nhóm: thêm/đổi tên, phân bổ số lượng theo OrderItemId, gộp không mất món, xóa nhóm rỗng, lưu version/fingerprint và audit. Backend tính tạm tính món; không tạo Bill gốc thứ hai, không thu tiền nhóm. Draft stale cần xác nhận lập lại, không dùng để thanh toán.
- Người dùng yêu cầu **chuyển món thật, trình thiết kế để duyệt**. Đã viết `AICOS-BE/docs/ITEM_TRANSFER_DESIGN_FOR_APPROVAL.md`; chưa triển khai CRUD nháp thay thế. Chuyển món liên phiên, CupV1 routing và chính sách thanh toán nhóm còn BLOCKED.
- File Mobile: hai repository `main_table_transfer_repository.dart`, `main_split_bill_repository.dart`; `main_operations_repository.dart`; các screen Chi tiết bàn/Hóa đơn phiên bàn và `main_split_bill_screen.dart`; widget chọn bàn, pending transfer, nhóm/số lượng; `request_id.dart`; `test/table_transfer_split_test.dart` và test vận hành hiện có. Chi tiết tại `docs/TABLE_OPERATIONS_INTEGRATION.md`.
- Backend chuẩn bị ba migration additive: một bảng chuyển bàn, một cột version Kitchen, hai bảng phân nhóm/audit. SQL preflight, GRANT proposal, rollback có guard và SHA256 tại `docs/migrations/table-transfer-split/`. Chưa apply database vận hành, deploy, bật feature, commit hoặc push.
- Flutter regression **332 PASS, 2 SKIP**, analyzer **0 issues**. Sau bổ sung mã bàn, test mới **6/6 PASS** và analyzer chạy lại **0 issues**; kiểm tra UI 360/393/430px. Hai live HTTP test vẫn SKIP trong regression thường nếu thiếu môi trường; không tính SKIP là PASS.
- Backend integration chạy lại **559 PASS, 51 SKIP** sau sửa lỗi snapshot object/array gây HTTP 500 ở history/status. BuildingBlocks **15 PASS**, Identity **203 PASS**, smoke **50 PASS**. Test host/mock transport không được tính là PostgreSQL thật.
- Lượt E2E đầu phát hiện BOM SQL export; lượt tiếp phát hiện history/status HTTP 500. Đã sửa và chạy lại stack test riêng thành công như kết quả bên dưới. Không tính test thất bại trước đó là recovery PASS.
- Kết quả E2E cuối: **43 nhóm PASS, 2 BLOCKED, 0 FAIL**, cluster tạm **7708082595661221929**. Đã kiểm tra checksum/ACL, backup-restore trên bản sao, rollback chưa dùng rồi reapply, từ chối rollback khi có audit; chuyển bàn khi Kitchen offline, Ordering/Kitchen restart, một ticket gốc, replay cùng key, hai actor tranh một phiên chỉ một người thắng và người kia 409. Toàn bộ container có trước giữ nguyên ID/image/start/status/restart count; runner đã dọn tài nguyên test riêng.
- Hai nhóm BLOCKED: chuyển món thật/CupV1/thanh toán nhóm cần duyệt; gross/net sales/refund/Manager allocation còn thiếu chính sách. Bộ test host Flutter dùng HTTP thật của Bill/ca thu ngân chạy **2/2 PASS** trong stack; chưa chạy luồng chuyển bàn/phân nhóm end-to-end trên điện thoại thật. Sau chỉnh câu lỗi tiếng Việt, focused tests **14/14 PASS**, analyzer **0 issues**. Tổng bốn suite Backend là **827 PASS, 51 SKIP**; số integration riêng vẫn là 559 PASS.
- Bản trình duyệt chuyển món bằng tiếng Việt: `docs/ITEM_TRANSFER_APPROVAL_SUMMARY.md`. Dừng phần chuyển món thật chờ duyệt; giữ feature vận hành OFF, không commit/push.

## 2026-11-14 — Ca thu ngân và đối soát khoản thu

- Đọc source hai repo: cash closing Workforce gắn attendance/payroll, nên giữ nguyên để tương thích Web. Thêm ca tiền thuộc Payments, không dùng dữ liệu chấm công hoặc ca Demo để tính két tiền.
- Home API Mode có mục Ca thu ngân cho Counter roles; triển khai mở ca, số tiền đầu ca, xem ca/giao dịch, kiểm đếm/thừa thiếu/ghi chú, kết ca, lịch sử theo trạng thái/từ ngày, và khoản thu Cash/QR theo chi nhánh. Manager xem ca theo quyền, không sửa receipt hay đóng thay người giữ két.
- Người dùng chốt: QR **chưa phân bổ vào ca**, báo cáo riêng theo chi nhánh. Không bắt buộc mở ca trước khi thu tiền. `qrCollected=null` không phải 0đ; không cộng QR vào két. Refund/chi ra và Manager approval chưa đủ chính sách: báo BLOCKED, không tự tạo trạng thái/quy tắc hoặc điều chỉnh tài chính bù.
- Repository ràng buộc actor/branch, giữ key/body khi timeout và chặn request mới chưa rõ kết quả. Backend dùng actor advisory lock; Cash mới tăng version ca trong cùng transaction, kết ca bằng số liệu cũ trả 409; ca đã đóng giữ nguyên snapshot kiểm đếm.
- File mới: `repositories/main_cashier_shift_repository.dart`, `screens/main_cashier_shift_screen.dart`, hai widget `billing/cashier_shift_money_form.dart` và `cashier_shift_summary.dart`, `test/cashier_shift_test.dart`. Nối `main_staff_screen.dart`, `main_home_view.dart`; bổ sung HTTP live test trong `session_bill_live_stack_test.dart`. Chi tiết: `docs/CASHIER_SHIFT_MANAGEMENT.md`.
- Backend thêm `CollectionReceipt`, durable outbox cùng transaction thanh toán, HTTP M2M consumer/inbox chống trùng, worker retry và quét receipt thiếu không giới hạn tuổi. Recovered receipt không gán ngược vào ca cũ; Reporting không truy cập DB Payment và không cộng legacy OrderFacts vào collection totals.
- Hai migration additive, **ba bảng mới**, SQL preflight/expand/GRANT/empty-only rollback/checksum tại `AICOS-BE/docs/migrations/cashier-shifts/`. Chỉ kiểm thử schema trên cluster tạm; không apply database vận hành, không bật feature, deploy, đổi secrets, commit hoặc push. Các file Barista local từ task cũ giữ nguyên ngoài phạm vi.
- Kiểm thử: Flutter regression **326 PASS, 2 SKIP**, analyzer **0 issues**, 8 test ca thu ngân PASS trên 360/393/430px. Hai test HTTP live bị SKIP khi thiếu môi trường trong regression thường, nhưng đã chạy **2/2 PASS** qua Gateway test thật; không gọi đó là E2E thiết bị thật.
- Backend regression cuối **555 PASS, 51 SKIP**, CashierShiftTests có **5 test PASS**, gồm timeout worker không ACK nhầm và Bill đang đối soát chặn kết ca. Test timeout dùng HttpMessageHandler giả, không được tính là PostgreSQL thật. Stack PostgreSQL/Redis/Gateway cô lập cluster **7708060898147119145**: **37 nhóm PASS, 1 BLOCKED**, gồm ACL, schema/restore/rollback clone, M2M, Cash/QR Mock, idempotency, concurrent close, phục hồi/restart/replay, không double-count và giữ nguyên container vận hành.
- Fixture khoản thu **210.000đ** đã khớp collection report mới. GrossRevenue legacy vẫn **0đ**, được giữ riêng chờ hợp đồng phân bổ gross/net sales/refund; sổ attendance Workforce không bị sửa để giả lập khớp. Không tuyên bố toàn bộ kế toán đã xong. Lượt E2E bị ngắt, lỗi quoting guard rollback và fixture đổi mật khẩu lần đầu đã được phát hiện trên test riêng, sửa và chạy lại; không che FAIL thành PASS.

## 2026-11-14 — Cashier Order Detail và Session Bill

- Dine-in giữ `tableSessionId` gốc và điều hướng sang Session Bill hiện có; không hiển thị thu tiền/lịch sử tài chính theo từng order. Phân biệt tổng lượt gọi món với tổng Bill, chặn dùng phiên mới cho đơn cũ.
- Cash dùng form chung: nhập/chọn nhanh tiền nhận, tính tiền trả lại, bắt buộc xác nhận nhận đủ tiền. Retry Bill giữ actor/key/body; Takeaway sau mất ACK ưu tiên xác minh yêu cầu cũ trước nút in PAID, không tạo giao dịch mới.
- Thêm lịch sử Bill, tên thu ngân khi Identity cho phép; hiển thị Bill ID, phương thức, mã giao dịch. Close eligibility lỗi không xóa bằng chứng PAID; đóng phiên vẫn phải do Backend xác nhận, không fallback đóng kiểu cũ khi Bill API chưa sẵn sàng.
- Takeaway preview từ Order + settlement + payment proof đúng scope và tổng tiền; escape HTML, không ghi “Còn phải thu”, không gọi GET receipt cũ có tác dụng tăng bộ đếm in. Không giả lập Bill orderId hoặc ngân hàng xác nhận tiền.
- File chính: `models/main_operations.dart`, `models/main_identity.dart`, `models/session_backend_bill.dart`, `repositories/main_session_bill_repository.dart`, hai screen chi tiết đơn/Bill, `navigation/order_session_bill_navigation.dart`, các widget trong `widgets/billing/`, `widgets/serving/`, hai service xuất HTML. Chi tiết contract và blocker: `docs/CASHIER_ORDER_DETAIL_AND_BILL.md`.
- Backend ở repository AICOS-BE: API GET history additive, thêm optional cashierUserId, không cần migration mới. SessionBilling vận hành vẫn OFF; task không deploy, apply migration vận hành, thay credentials, commit hoặc push. Các thay đổi Barista local ở mục trước là công việc riêng đã duyệt trước đó.
- Kiểm tra: formatter PASS; analyzer **0 issues**; Flutter regression **318 PASS, 1 SKIP, 0 FAIL**. Sau đó tăng cỡ chữ lên 130% cho test mới và chạy lại hai file Cashier/Cash: **19/19 PASS**. Test nền tảng Flutter dùng HTTP mock; không gọi chúng là ngân hàng hoặc thiết bị E2E.
- Backend regression **550 PASS, 51 SKIP, 0 FAIL**, focused Bill **14/14 PASS**. Stack PostgreSQL/Redis/Gateway cô lập cluster **7708001629431062581**: **29 nhóm PASS, 1 BLOCKED**, gồm migration/ACL/backup-restore, Cash lost ACK, concurrent cashiers, Add Order race, QR Mock restart/callback trùng, phục vụ/đóng phiên, API history và Flutter HTTP thật render PAID **1/1 PASS**.
- Reporting/ca vẫn BLOCKED: fixture Bill đã thu **210.000đ**, gross revenue và ledger ca đều **0**. Không chế sự kiện từng order hoặc tự thay cách tính doanh thu. QR ngân hàng thật, Bill orderId Takeaway và máy in thật chưa hoàn thành. Container có trước giữ nguyên ID/image/start/status/restart count; runner chỉ dọn container/network test của nó.

## 2026-11-14 — Đã bật Barista trên Backend local sau phê duyệt

- Người dùng duyệt thêm bốn migration nền tảng và migration Barista. Đã áp dụng vào **Docker `aicos_kitchen.kitchen`**, không phải PostgreSQL Windows `aicos_db`. Backup mới ngoài Git, restore/migration thử trên bản sao trước khi ghi local.
- Schema Kitchen 4 → 12 bảng (gồm history), history 2 → 7 migration. Dữ liệu cũ giữ nguyên theo fingerprint từng cột gốc: 14 phiếu, 14 dòng món, 13 tem. Không tạo đơn, tiếp nhận, thanh toán hoặc job in giả để smoke test.
- Cập nhật riêng Kitchen: Barista ON; CupV1/claim flags OFF; MigrateOnStartup=false; credentials/JWT giữ nguyên. Các service khác giữ nguyên ID/image/start time/status. Không thay đổi Payment/Bill.
- Health/Gateway HTTP 200, OpenAPI đã có route Barista, GET bảo vệ trả 401 khi thiếu/sai JWT. Điện thoại kết nối lại: ADB reverse PASS, Android HTTP **200**. Người dùng bấm tải lại trên app để sử dụng API mới; chưa thử thao tác nghiệp vụ bằng app trên dữ liệu thật.
- Chưa có máy in thật: job có thể FAILED/printer_not_configured, không bật Mock để báo in thành công. Báo cáo: `AICOS-BE/docs/BARISTA_LOCAL_DEPLOYMENT.md`, bằng chứng `BARISTA_LOCAL_DEPLOYMENT_RESULT.json`. Không commit/push cho lượt triển khai này.

## 2026-11-14 — Preflight bật Barista local: phát hiện dependency migration

- Sau khi người dùng đồng ý bật luồng, kiểm tra database Docker hiện tại `aicos_kitchen.kitchen`: mới có hai migration KitchenTickets/TicketRemake, thiếu bốn prerequisite trước migration Barista. Chưa apply SQL, cấp quyền, đổi ownership hoặc restart service vận hành.
- Tạo backup Kitchen ngoài Git với ACL hạn chế; thử bốn prerequisite và Barista trên bản restore trong PostgreSQL container cô lập. **4 nhóm kiểm tra PASS**, giữ nguyên dữ liệu gốc: 14 phiếu, 14 dòng món, 13 tem. Container test đã dọn; container có trước giữ nguyên.
- Phần phát sinh cần duyệt: thêm 6 bảng nền tảng và 8 cột trước hai bảng Barista; quyền đọc Cup tasks và buffer Early Payments của Kitchen. CupV1/Payment/Bill không được bật hoặc thay đổi. Runtime local có ownership rộng của kitchen_svc; chưa tự harden/quyền lại.
- Báo cáo/SQL chính xác: `AICOS-BE/docs/proposals/barista-local-prerequisites/README.md`. Chờ phê duyệt phạm vi bổ sung; máy in thật chưa cấu hình và không dùng Mock để báo in thành công.

## 2026-11-14 — Khôi phục kết nối điện thoại thật tới Backend

- Docker Engine 29.7.2 và stack `aicos-main` đang chạy. Gateway `8081`, Identity public, Menu/Kitchen metadata đều HTTP 200; lỗi thực tế là điện thoại `506e58f8` thiếu ADB reverse `tcp:8081`.
- Chạy `scripts/run-local.ps1 -PrepareOnly -DeviceId 506e58f8` để khôi phục mapping bằng tooling có sẵn. Kiểm tra lại `scripts/check-local.ps1`: host Gateway/Identity Ready, mapping PASS, Android HTTP **200**.
- Không sửa code kết nối, restart/recreate Backend hoặc thay đổi database. App đang mở có thể bấm Thử lại. Khi chạy mới, dùng `./scripts/run-local.ps1 -DeviceId 506e58f8` để chuẩn bị và theo dõi mapping trong lúc Flutter chạy; mapping ADB không bền qua mọi lần ngắt USB/ADB.

## 2026-11-14 — Role Barista: tiếp nhận, pha chế, phiếu và tem

- Thêm model/repository, hai screen Barista và widgets riêng trong `lib/widgets/barista/`; routing theo quyền, giữ Demo Mode và luồng thu ngân. Tài khoản kiêm nhiệm mở được Quầy Barista từ màn Staff.
- Nối API Kitchen thật cho danh sách/chi tiết/tiếp nhận, thống kê, lịch sử, sơ đồ bàn chỉ xem và job in. Chỉ tạo phiếu khi tiếp nhận, tem phải chọn món/số lượng rồi xác nhận. Không in khi GET/mở màn/hủy sheet; tem không có số thứ tự hoặc giá.
- Retry giữ key/body/nhân viên cũ, 409 tải lại; metadata/statistics lỗi không giấu phiếu. CupV1 chỉ Start/Ready theo từng ly khi Backend hỗ trợ; không thêm quyền phục vụ hoặc thanh toán cho Barista. Giờ đặt từ Ordering và giờ xuống Bar được phân biệt; UTC+7; khu vực cập nhật theo Backend.
- Kết quả cuối: Flutter **309 PASS / 1 SKIP**, analyzer **0 issues**; Barista riêng **13 PASS** (HTTP mock, responsive toàn màn Home/Detail và chọn tem ở 360/393/430). Backend **548 PASS / 51 SKIP**, 16 test Barista/adapter; stack PostgreSQL/Redis/Gateway/Mock printer **24 nhóm PASS, 0 BLOCKED**. Những lượt bị gián đoạn/lỗi test runner không tính PASS; xem báo cáo bằng chứng cuối. Backend regression chạy với hot-reload cấu hình test tắt sau lỗi FileSystemWatcher Windows trong lượt trước.
- Backend ở repository riêng, migration mới hai bảng Kitchen và SQL guarded/GRANT/rollback đã chuẩn bị. Chỉ thử database tạm; feature vận hành OFF, chưa duyệt migration chính, chưa in máy thật. Không deploy/commit/push.
- Chi tiết và file liên quan: [BARISTA_WORKFLOW_INTEGRATION.md](BARISTA_WORKFLOW_INTEGRATION.md); báo cáo Backend `docs/BARISTA_WORKFLOW_IMPLEMENTATION.md`.

## 2026-11-14 — Migration validation và live-stack Bill E2E

- Thêm `test/session_bill_live_stack_test.dart`: opt-in qua environment do runner test cung cấp, đăng nhập Identity thật, đọc dữ liệu bằng repository thật và render `SessionBillDetailScreen` PAID / 105.000đ qua Gateway test. Không dùng HTTP mock; không đưa mật khẩu/token vào argv hoặc tài liệu.
- Test dùng socket/timer thật trong `tester.runAsync`; không tự chạy nếu thiếu môi trường test. Không thay đổi UI hoặc cấu hình vận hành của app.
- Kết quả: **296 PASS, 1 SKIP** ở regression thường; live-stack test chạy riêng **1/1 PASS**; analyzer **0 issues**. SKIP là test live yêu cầu stack riêng, không phải bằng chứng đã chạy mặc định.
- Backend full-stack đạt **28 nhóm PASS, 1 BLOCKED**. Đã sửa race Redis Started/Ready ghi đè trạng thái Ordering, không cần migration mới; PostgreSQL Bill hiện **7/7 PASS**, Backend **526 PASS / 51 SKIP**.
- Blocker thực tế: Bill ledger đã thu 210.000đ trong fixture cuối nhưng Reporting gross và sổ ca Workforce còn 0. Không bật feature trước khi duyệt hợp đồng receipt/phân bổ/refund/ca và xử lý đồng bộ. QR chỉ là Mock test, không phải ngân hàng thật.
- Chi tiết: `AICOS-BE/docs/SESSION_BILL_MIGRATION_AND_E2E_VALIDATION.md` và `docs/SESSION_BILL_STACK_TEST_EVIDENCE.json`. Tất cả database/container test riêng đã được dọn; container vận hành giữ nguyên ID/image/start time/status. Không apply database chính, deploy, commit hoặc push.

## Hoàn thiện source Bill Backend và tích hợp Mobile — chờ duyệt migration

- Chi tiết tại [SESSION_BILL_INTEGRATION.md](SESSION_BILL_INTEGRATION.md). Các ghi chú P0/chưa có API ở checkpoint cũ bên dưới là lịch sử, không mô tả trạng thái source hiện tại.
- Thêm model Bill xác thực snapshot, repository quản lý Cash/QR/retry/đóng phiên và widget riêng cho nhận tiền, trạng thái Backend, hóa đơn PAID. Cập nhật `session_bill_detail_screen.dart`, `main_table_detail_screen.dart`, repository chi tiết bàn và action bar; giữ Demo Mode/theme.
- Cash chỉ ghi nhận sau xác nhận nhận đủ tiền. QR PENDING không tự thành công. Dữ liệu PAID và invoice lấy từ Backend; cùng key/body khi retry; không cho gọi thêm trên checkout đã khóa.
- Đóng phiên phải đủ phục vụ và xác minh Payments/Ordering; bản hóa đơn cho khách không có “Còn phải thu”. Chỉ xuất preview/HTML, chưa chạy máy in thật.
- Kiểm tra: formatter; Flutter **296 PASS**, analyzer **0 issues**; 13 test Bill mới dùng HTTP mock, có responsive 360/393/430px. Backend PostgreSQL riêng **6/6 PASS**, không dùng database vận hành.
- Backend có hai migration additive và SQL/rollback/GRANT proposal riêng trong `AICOS-BE`; chưa apply vận hành, feature mặc định OFF. QR thật và E2E toàn stack còn BLOCKED/NOT RUN, không báo hoàn thành giả lập.
- Không thay đổi Gradle, deploy, commit hoặc push. Các thay đổi tooling kết nối có sẵn được giữ nguyên.

## 2026-11-13 — Triển khai P0 Backend và bản in tạm tính độc lập

- Task mới đã cho phép sửa Backend; code BE nằm tại `AICOS-BE`, không đưa vào
  Mobile. Không deploy/migrate/commit/push hoặc ghi database vận hành.
- Backend bỏ auto-close dựa payment; used session hiện fail-closed vì chưa có
  authoritative Bill/fulfillment permit. QR checkout và close cùng table lock,
  recheck phiên/bàn. Online intent commit trước provider I/O; unresolved pending,
  expired/cancelled không cho thay attempt hoặc thu Cash. Deadline local không
  phát payment failure để hủy Order. DTO thêm `requiresReconciliation` additive.
- Chốt chính sách: Bill PAID không gọi thêm; phục vụ xong, đóng phiên rồi mở mới.
  Guard legacy theo round đã có cho Mobile/QR, còn cần durable Bill checkout fence
  và xử lý Web legacy unscoped trước khi mở thanh toán theo phiên.
- Thêm model `session_close_eligibility.dart`, GET adapter trong
  `main_operations_repository.dart`, ghép vào review repository/model/panel.
  Hiển thị lý do Backend, giữ unknown khi lỗi/404/sai scope, không dùng advisory
  để tự đóng phiên hoặc bật thanh toán. Client localize các conflict codes.
- Thêm `session_estimate_document.dart`, `session_estimate_export.dart`, nối vào
  preview cũ: HTML snapshot có món/tùy chỉnh/SL/đơn giá/thành tiền, escape text,
  không external assets/script, không Còn phải thu/paid balance. Xuất clipboard
  có single-flight và retry; chưa gọi driver hoặc ghi nhận in thành công.
- Kiểm thử: Flutter **283 PASS / 0 FAIL**, analyzer **0 issues**. Backend full
  **511 PASS / 44 SKIP / 0 FAIL** (555 cases), PostgreSQL scratch **13 PASS / 0 SKIP**.
  PostgreSQL tests dùng DB/network/container mới RAM-only; các dependency khác
  vẫn có test doubles. Không gọi đây là full Bill/provider/Redis E2E.
- Responsive Bill/preview 360/393/430 có test; test export và review scope mới nằm
  tại `session_estimate_document_test.dart`, `session_payment_review_test.dart`.
- Cash/QR theo Bill, invoice PAID, máy in thật và safe close used session còn
  **BLOCKED/NOT IMPLEMENTED**. SQL proposal 4 bảng Payments chỉ là draft để review,
  chưa EF migration/schema rollout; Ordering fence/inbox còn cần chuẩn bị.
- Báo cáo chi tiết: `AICOS-BE/docs/SESSION_BILL_P0_IMPLEMENTATION.md` và
  [audit Mobile](SESSION_BILL_BACKEND_AUDIT.md). Các thay đổi connection tooling
  từ task trước được giữ nguyên, không tính là chức năng hoàn tất mới trong lượt này.

## 2026-11-13 — Audit Payment/Table/Gateway và tích hợp đối soát Bill chỉ đọc

- Audit source Backend main HEAD 6ee0e70 (working tree sạch), Payment Entity/
  DbContext/endpoints, Ordering sessions/close/payment handlers, Table handlers,
  Gateway YARP/Compose và Identity role/JWT. Không sửa file Backend/DB/migration.
- Xác nhận Bills/Cash/QR bill-scoped còn thiếu; Payments hiện gắn OrderId. Tìm
  thấy P0: PaymentSucceeded gọi auto-close chỉ dựa Paid/Refunded; online Create có
  replacement pending khác chưa đủ an toàn cho Bill. GET transaction detail gọi
  expiry có side effects. Các phần phụ thuộc dừng chờ duyệt, không gỡ guard Mobile.
- Runtime READ ONLY: Gateway/Payments health 200; Bills GET không JWT 404, OpenAPI
  không có Bills route; settlement GET không JWT 401. Không login/tạo JWT hay test
  tài chính trên database thật, không khởi động/recreate container.
- Mobile thêm SessionPaymentReview/model, MainSessionPaymentReviewRepository và
  SessionPaymentReviewPanel, nối callback từ MainTableDetailScreen vào Bill.
  Dùng GET settlement có sẵn, tối đa 3 song song; response sai scope/403/404/503
  thành Unknown, 401 đi luồng hết phiên. Không gọi POST query/cancel/simulate.
- Bảo vệ phiên/các Order/amount/cancel state trước và sau đọc; snapshot thay đổi
  bị loại; UI đổi dữ liệu làm kết quả cũ stale. Nút single-flight, không hiện Bill
  PAID hoặc mở khóa thu/in/đóng bàn từ advisory result. Không sum tiền thay Payments.
- Tái sử dụng MainSettlement, parser nhận optional pending/refund flags từ DTO
  hiện có; giữ UI/Theme/Demo và toàn bộ print preview không có dư nợ cho khách.
- Nhóm test liên quan **32 PASS**, full cuối **277 PASS / 0 FAIL** (11 test mới
  đã nằm trong tổng), analyzer **0 issues**, formatter/diff check sạch.
  Các test mới dùng MockClient/
  fake widget data, không phải PostgreSQL/provider E2E; các flow Bill mutation
  còn BLOCKED. Không chạy .NET tests vì không thay source Backend.
- Tài liệu chính: SESSION_BILL_BACKEND_AUDIT.md; đồng bộ Backend API requirements,
  billing implementation và Table Detail. Các thay đổi script/VS Code kết nối từ
  task bị ngắt trước đó được giữ nguyên, chưa gộp hay commit trong task Bill này.
- Không commit/push/deploy hoặc thay đổi dữ liệu thật.


## 2026-11-13 — Chuẩn bị commit/push Bill và khung món theo yêu cầu

- Người dùng yêu cầu push. Phạm vi AICOS-Mobile: màn Bill theo ảnh, preview tạm
  tính, khung món dùng chung Bill/Chi tiết bàn, test và tài liệu. Fetch origin trước
  khi commit: main remote không có commit mới ngoài phần local đã biết.
- Code đã kiểm tra: full 266 PASS, analyzer 0 issues, formatter/diff check sạch.
  Không thêm secrets/artifact, không force push hoặc thay đổi repository Backend.
- Chỉ push commit sau khi kiểm tra staged diff; phần payment/in/close còn BLOCKED
  giữ nguyên, không đổi database hoặc tự deploy feature trên môi trường vận hành.


## 2026-11-13 — Đóng khung từng món, tách cột số lượng và giá

- Theo yêu cầu làm rõ khung Bill và Chi tiết bàn: sửa chung OrderItemTile để mỗi
  dòng món có border/bo góc riêng, số thứ tự, ảnh, tên đầy đủ, tùy chỉnh và ghi chú.
  Phần số liệu dùng Table ba cột Số lượng / Đơn giá / Thành tiền; nhãn và giá trị
  nằm trên hàng riêng để luôn thẳng cột khi tăng chữ. Không thêm nút sửa số lượng
  hoặc thay nghiệp vụ tạo/sửa đơn.
- OrderRoundCard truyền số thứ tự từng món; SessionBillContent bỏ khung ngoài/
  divider trùng, mỗi món cách nhau 10px và giữ mã đơn nguồn. Món cùng tên khác
  đường/đá/topping vẫn là các khung riêng; không đổi giá/quantity hoặc tổng Bill.
- Tên món không bị giới hạn một dòng ở Chi tiết bàn, ghi chú có nền riêng; tiếp
  tục dùng theme/token AICOS, không thay đổi Backend/DB/thanh toán/in.
- Thêm order_item_tile_test.dart ở 360/393/430px/chữ 1.4x, tên/topping/ghi chú dài,
  quantity 12, snapshot 45.000đ và thành tiền 540.000đ; kiểm tra cả nhãn lẫn giá trị
  thẳng hàng và không overflow. Nhóm liên quan 39 PASS; full cuối **266 PASS /
  0 FAIL**, analyzer **0 issues**, formatter và diff check sạch. Các test mới dùng
  dữ liệu widget/MockClient, chưa nghiệm thu trên thiết bị thật trong task này.
- Không deploy, commit/push hoặc thêm dependency; không gọi API ghi dữ liệu thật.


## 2026-11-13 — Khôi phục kết nối USB sau lỗi Backend lặp lại

- Engine 29.7.2 đang chạy, stack aicos-main Up, PostgreSQL/Redis healthy;
  Gateway `/health/live` HTTP 200. Điện thoại 506e58f8 authorized nhưng reverse
  list trống: đường chuyển tiếp localhost từ điện thoại tới máy tính bị mất.
- Chạy run-local.ps1 -DeviceId 506e58f8 -PrepareOnly để xác minh Gateway/Identity,
  khôi phục và kiểm tra reverse 8081. Không restart/recreate Backend, không sửa
  credentials, cấu hình hoặc dữ liệu. Không thay code app nên không chạy lại suite.
- Khi phát triển qua USB, dùng run-local.ps1 thay cho flutter run đơn lẻ để watcher
  trong script tự khôi phục mapping khi thiết bị kết nối lại; vẫn cần Docker chạy.


## 2026-11-13 — Hoàn thiện UI Hóa đơn phiên bàn theo ảnh

- Audit SessionBillDetailScreen, các widget bill/receipt/print, Payments main và
  dependencies. Chưa có Payments Bill/session Cash/QR/print endpoints; không gọi
  đường dẫn giả, không sửa Backend hay thêm printer plugin chưa rõ thiết bị.
- Refactor screen đã có: thông tin phiên với payment badge trung tính, các Order
  dạng hàng mở chi tiết thật, danh sách món riêng, tiền chi tiết, lựa chọn Cash/QR,
  thanh In bill tạm tính/In hóa đơn/Thanh toán cố định, vẫn dùng theme AICOS.
- Tách model SessionBillAmounts/lines + quantity helper, billing content/orders/
  payment-details/action-bar/estimate-preview; tách OrderItemTile từ OrderRoundCard
  để dùng chung. Bỏ MainSessionBillCard cũ trùng chức năng; formatter VND chung vào
  display_formatters. Screen chỉ phối hợp state/refresh/điều hướng/preview.
- MainTableDetailScreen truyền snapshot amount từ API, real orderId, branch/name,
  session guard và refresh khi quay lại. Demo giữ công cụ cũ có nhãn mô phỏng rõ;
  không biến bill theo lượt Demo thành Bill phiên thật.
- Qty tính tổng quantity, không gộp các tùy chỉnh, giá theo Order snapshot; tổng
  chính thức không được cộng lại trên UI, khoản thiếu không gán 0. Payment unknown
  không suy ra từ bàn hoặc số dư; Cash/QR/paid-print/close vẫn chặn và ghi blocker.
- Preview tạm tính đọc lại trước mở, chặn bấm lặp, kiểm tra phiên; snapshot ổn định,
  không có Còn phải thu, mã bill giả, ĐÃ THANH TOÁN hoặc print-success giả. Bản xem
  trước không gửi máy in, có nhãn trạng thái chưa xác minh và nút in thật bị disable.
- 11 test mới trong session_bill_detail_screen_test (fake repository); focused
  trước test thiếu totals **37 PASS**. Kết quả full cuối **263 PASS / 0 FAIL**,
  analyzer **0 issues**, formatter kiểm tra 242 file không còn thay đổi,
  `git diff --check` sạch. 11 test mới đã nằm trong tổng 263, không cộng dồn.
  Lượt full đầu có 2 test Demo dùng finder/cuộn theo bố cục cũ bị fail; đã sửa
  chờ layout và giới hạn finder trong PaymentMethodSheet, chạy riêng 2 PASS rồi
  chạy lại full 263 PASS. Không bỏ test hoặc che lỗi overflow.
  Không gọi API ghi dữ liệu thật; chưa có PostgreSQL/Redis/provider/printer E2E.
- Tài liệu cập nhật: TABLE_DETAIL_IMPLEMENTATION, BACKEND_API_REQUIREMENTS và
  BILLING_PAYMENT_IMPLEMENTATION. Cash/QR/print hardware/close/E2E được phân loại
  BLOCKED hoặc NOT RUN, không lấy widget test làm bằng chứng thanh toán thật.
- Chưa deploy, migration, sửa dữ liệu/database hoặc commit/push trong task này.


## 2026-11-13 — Commit nâng cấp Chi tiết bàn theo yêu cầu

- Người dùng yêu cầu commit. Phạm vi AICOS-Mobile gồm UI theo ảnh, màn hóa đơn
  phiên riêng, guard phiên/serving/thanh toán, tên nhân viên, SignalR refresh,
  test và ba tài liệu liên quan. Commit trên nhánh main hiện tại, chưa push.
- Kết quả đã xác minh trên code trước commit: full Flutter 252 PASS, analyzer
  0 issues, formatter và diff check sạch. Không thêm secrets/APK hoặc artifact
  kiểm thử; không commit repository Backend hoặc thay đổi database.


## 2026-11-13 — Refactor Chi tiết bàn theo ảnh minh họa

- Đọc master prompt mới và source/theme/shared widgets hiện có. Giữ palette/token,
  font, Demo/API, navigation architecture; không viết lại toàn app hoặc sửa Backend.
- Bố cục mới dùng chính TableDetailScreen: thông tin bàn → stepper → ba tab →
  đơn/món đã giao/lịch sử → tổng phiên → thanh thao tác. AppBar API lọc đúng các
  mục được hỗ trợ; không để menu chưa kết nối. Gọi thêm vẫn giữ session và quyền.
- Tách `table_session_progress.dart`, `table_session_tabs.dart`,
  `table_served_items.dart`, `table_session_history.dart`. Thay overview cũ bằng
  stepper, bỏ widget overview không còn tham chiếu. TableInformationCard chuyển
  metadata thành 2×2, giữ sessionId thật và không gán người tạo thành người phụ trách.
- `table_model.dart` thêm timestamp optional và fullyServed có kiểm tra đủ số lượng/
  trạng thái known. `main_table_detail_repository.dart` ánh xạ timestamp thực từ
  DTO, không tạo event. Progress độc lập, Payment cần paymentVerified mặc định OFF,
  đóng phiên trung tính; không suy ra hoàn tất từ aggregate money hoặc thứ tự bước.
- OrderRoundCard giữ item/customization/ảnh/menu/serving callback, header gọn hơn,
  nền theo theme và badge đã phục vụ chỉ khi đủ bằng chứng. TableOrdersSection
  mặc định mở đơn đầu, thu các đơn sau và giữ lựa chọn qua refresh.
- TableTotalCard tái sử dụng thành Tổng phiên: món hoạt động, subtotal/discount
  nếu có, tổng API authoritative; thiếu dữ liệu không gán 0/không tự cộng giá menu.
- Thêm duy nhất `screens/session_bill_detail_screen.dart` cho cả Demo/API, không
  sở hữu/dispose repository của Table Detail. Xem hóa đơn/Thanh toán cùng route,
  refresh mới nhất, bảo vệ session thay đổi, quyền, lỗi và bấm lặp. Công cụ cash/
  QR/in/close chỉ nằm ở Bill route; chưa có API nên chưa phát sinh giao dịch.
  Demo giữ công cụ mô phỏng cũ qua nút có nhãn rõ; không giả bill theo phiên thật.
- `main_table_detail_screen.dart` phối hợp route/stepper/totals, tiếp tục dùng
  SignalR Kitchen + REST fallback đã có. `table_detail_controller.dart` chỉ expose
  repository đọc cho Bill route. MainSessionBillCard thêm tùy chọn hiện controls
  theo quyền; Barista chỉ đọc không thấy cash/QR/in/close.
- `table_detail_action_bar.dart` có ba hành động theo quyền, các nút dùng chiều cao
  tối thiểu và nội dung intrinsic để giãn khi tăng chữ. Sửa overflow thật mà test
  phát hiện ở phiên bản ép 68px; không bỏ test hoặc thu nhỏ cỡ chữ để che lỗi.
- Test mới `table_detail_reference_layout_test.dart`, cập nhật các test sheet/
  session/Demo theo navigation mới; source/mock test giữ nguyên điều kiện chống
  giả trạng thái. Kết quả cuối: **252 tests PASS / 0 FAIL**, analyzer **0 issues**;
  formatter kiểm tra 235 file, **0 thay đổi**, `git diff --check` sạch.
  Có 7 test mới thuộc bố cục/quyền/tiến trình; đã nằm trong 252, không cộng dồn.
  Lượt kiểm tra trung gian phát hiện overflow chiều cao nút và các finder/luồng
  test còn theo sheet cũ; đã sửa bố cục và expectations rồi chạy lại full suite.
  Các test là widget/unit/MockClient/fake channel, chưa phải E2E thiết bị/SignalR/
  PostgreSQL/Redis thật; không gọi API ghi dữ liệu vận hành.
- Tài liệu TABLE_DETAIL_IMPLEMENTATION và BACKEND_API_REQUIREMENTS cập nhật đầy đủ
  phần mới thay mô tả bố cục cũ. Chưa migration, deploy, commit/push hoặc bật feature
  vận hành. Chưa xác nhận ảnh pixel-perfect hoặc thao tác trên điện thoại thật.


## 2026-11-13 — Hiển thị tên nhân viên gọi món thay ID ở Chi tiết bàn

- `main_order_actor_repository.dart` lấy tên người đăng nhập từ Identity khi ID
  người tạo khớp chính xác, không phụ thuộc endpoint tra danh bạ và không gửi GET
  thừa cho chính mình. Nhân viên khác tiếp tục dùng endpoint batch đã có trong
  source; không gán tên tài khoản hiện tại cho order của người khác.
- `main_table_detail_repository.dart` bỏ fallback `Nhân viên (ID): ...`; khi chưa
  tra được tên hiện `Chưa có tên nhân viên`, áp dụng cả card lượt và sheet chi tiết.
- Kiểm tra OpenAPI runtime: Identity đang chạy chưa công bố
  `/api/v1/identity/staff/display-names`, dù source Backend có endpoint này.
  Vì vậy tên nhân viên khác có thể chưa lấy được cho đến khi cập nhật runtime
  Identity theo quy trình riêng. Không dùng management API hoặc truy cập DB để
  vượt quyền; không tự build/recreate/deploy Backend trong thay đổi này.
- Thêm test tên chính mình không gọi API, tên nhân viên khác khi directory 404,
  fallback không lộ ID; cập nhật expectations của session/sync theo tên Identity.
  Kiểm tra: **40 tests liên quan PASS**, analyzer **0 issues**, đã format và
  `git diff --check` sạch. Đây là MockClient/widget tests; không tự login dữ liệu thật.
  Không thay đổi schema/dữ liệu,
  không commit/push; giao diện và luồng phục vụ giữ nguyên.


## 2026-11-13 — Chẩn đoán lỗi kết nối Backend sau khi tiếp tục task

- Docker CLI không kết nối được named pipe `dockerDesktopLinuxEngine` (pipe không
  tồn tại); TCP 127.0.0.1:8081 FAIL, GET `/health/live` không truy cập được. Backend
  chưa sẵn sàng; chưa kết luận về trạng thái từng service khi Engine chưa chạy.
- Điện thoại thật `506e58f8` vẫn authorized nhưng ADB reverse list trống.
  Khôi phục riêng `tcp:8081 → tcp:8081` và xác minh mapping sau lệnh. Đây là lỗi
  kết nối runtime, không sửa UI để che lỗi.
- Đã yêu cầu bật Docker Desktop/Engine trước khi kiểm tra container tiếp.
  Chưa chạy compose up, migration, seed, login hay API ghi dữ liệu; không sửa
  cấu hình/credentials. Không chạy lại Flutter suite vì chưa đổi code ứng dụng.
- Sau khi người dùng bật Docker: Engine 29.7.2; stack `aicos-main` tự khởi động
  container hiện có, PostgreSQL/Redis healthy. Không phải recreate/deploy image.
  Gateway live, Identity/Menu/Table/Ordering/Payment/Kitchen ready và GET chi nhánh
  đăng nhập qua Gateway đều HTTP 200. Sáu service .NET trên vẫn cấu hình
  `Database__MigrateOnStartup=false`; không thực thi migration/seed thủ công.
  ADB reverse 8081 đã có; xác minh thêm bằng run-local.ps1 -PrepareOnly.
  Chưa tự đăng nhập hoặc tạo order trên điện thoại; health/GET PASS không thay
  cho nghiệm thu luồng nghiệp vụ. Có thể mở lại app/thử tải lại hoặc dùng script
  run-local để tự duy trì reverse khi kết nối USB lại.


## 2026-11-13 — Nâng cấp Chi tiết bàn theo phiên, giữ UI AICOS/Demo

- Phạm vi master prompt Table Detail: **PARTIAL**, không coi thiếu API thanh toán
  phiên/đóng phiên là hoàn thành. Không sửa Backend, schema, migration hoặc dữ liệu
  thật; không deploy, commit/push trong task này.
- Tái sử dụng TableDetailScreen, TableInformationCard, TableOrdersSection,
  OrderRoundCard, OrderDetailSheet, TableDetailActionBar và design tokens hiện có.
  Thêm sessionId, tổng quan, thu gọn lượt, nguồn đặt/người gọi, chi tiết tùy chỉnh,
  ảnh optional và đơn giá; sửa Flexible/wrapping ở thời gian và trailing item để
  tránh overflow 360px khi tăng chữ. Giữ các thao tác Demo đã có và khu MV01–MV10.
- Tách widget mới có trách nhiệm riêng:
  `lib/widgets/table_detail/table_session_overview.dart`, `main_session_bill_card.dart`,
  `main_table_serve_button.dart`, `table_realtime_scope.dart`.
- `lib/repositories/main_table_detail_repository.dart`: xác minh aggregate sessionId,
  lưu optional Order metadata, dữ liệu món chưa rõ không báo đã giao, không thay
  số tiền thiếu bằng 0. Serving WholeOrder cần quyền, phiên hiện tại và Order fresh;
  retry đọc trạng thái đã giao, không tự gửi lại sau timeout. CupV1 mở luồng từng ly.
- `lib/screens/main_table_detail_screen.dart`: phối hợp add/serve/bill/refresh;
  giữ expectedSessionId và xác minh phiên trước add. Sheet hóa đơn và trạng thái
  bàn phản ứng theo repository. `table_detail_screen.dart` thêm overview/callbacks,
  kéo tải lại và chặn mở Create Order nhiều lần. Nút close API bị chặn có lý do;
  bỏ endSession API menu vì Backend chưa bảo đảm phục vụ/settlement/race đầy đủ.
- `lib/models/table_model.dart`: metadata nguồn/serving/mode, statusKnown và ảnh
  optional; copyWith giữ dữ liệu. `lib/models/main_identity.dart`: optional roles,
  hợp quyền canonical; controller/screen staff và OperationsRepository dùng cùng
  predicates. Không tự biến SERVER/CASHIER uppercase thành quyền hiện hành.
- `lib/models/main_operations.dart` và `main_cash_payment_repository.dart`:
  chỉ giữ cash theo Order cho Takeaway, chặn DineIn tại prepare lẫn record sau fresh
  GET. Không thanh toán từng order để giả Bill phiên; không xác nhận QR trên client.
- `lib/services/kitchen_refresh_channel.dart`: SignalR Kitchen authenticated
  JoinPosGroup, status/ready hint → REST; rejoin khi reconnect. TableRealtimeScope
  debounce/bảo vệ lifecycle và dispose, thử reconnect đầu vào 30 giây; tái sử dụng
  `operational_refresh_scope.dart` polling 15 giây/route guard/single-flight.
  `main_identity_repository.dart` dùng chung refresh token cho HTTP và transport,
  không lưu/log token. Thêm dependency signalr_netcore 1.4.4 và lockfile.
- `main_session_close_button.dart` thêm blockedReason optional giữ tương thích.
  OrderDetailSheet giữ nhãn aggregate cho API cũ; không giả tiến độ từng món.
- Test mới `main_table_session_upgrade_test.dart` và `table_realtime_scope_test.dart`:
  nhiều lượt/tiền từ server, thiếu totals, mismatch phiên, chưa ready/Cup/quyền,
  Ready chưa trả tiền vẫn serve, idempotent read, lost response, chặn double-confirm,
  roles union, DineIn cash guard, responsive 360/393/430 và chữ 1.4x; SignalR fake
  hints/debounce, single-flight, offline fallback, pause/resume, route ẩn và dispose.
  Sửa fixture/expectations trong main_round_detail_sheet_test,
  main_staff_flow_widget_test và widget_test cho session thật-shaped, bill read-only,
  và scroll tới thao tác sau khi thêm overview.
- Xác minh: focused nâng cấp cuối **28 PASS**; nhóm SignalR/Identity **13 PASS**.
  Full regression cuối sau guard totals **243 PASS / 0 FAIL** (đối chiếu lại log
  `aicos-table-upgrade-final243.log` sau khi tiếp tục phiên). Analyzer **0 issues**;
  formatter kiểm tra 230 file, **0 thay đổi**; `git diff --check` sạch.
  Các test mới là MockClient/widget/fake transport, không phải PostgreSQL/Redis,
  SignalR server thật, provider QR hoặc nghiệm thu trên điện thoại. Không test
  bằng dữ liệu vận hành. Cash/QR theo phiên và đóng phiên nghiệp vụ **BLOCKED**.
- Lần full kiểm tra đầu phát hiện fixture thiếu session và overflow chữ lớn;
  đã sửa fixture và bố cục, không bỏ test. Hai lệnh Flutter ban đầu trong sandbox
  không tạo output đã dừng, chạy lại bằng môi trường có quyền SDK/cache; không
  tính các lượt chưa chạy này là PASS.
- Tài liệu: [TABLE_DETAIL_IMPLEMENTATION.md](TABLE_DETAIL_IMPLEMENTATION.md),
  [BACKEND_API_REQUIREMENTS.md](BACKEND_API_REQUIREMENTS.md) ghi rõ API thực tế,
  các contract mới chỉ là đề xuất cần duyệt và các blocker Identity/Payments/close.


## 2026-11-13 — Chốt 10 ô MV cố định và chuẩn bị commit/push theo yêu cầu

- Người dùng thay lựa chọn mỗi đơn một ô bằng 10 ô cố định MV01–MV10. Tách TakeawaySlots và TakeawayEmptySlot; giữ card/lưới chung. Có đơn mở đúng ID, ô trống tạo đơn, hủy/lỗi không giả occupancy. Callback optional CreateOrderScreen chỉ trả ID sau submit thành công, giữ đúng ô đã chọn khi quay lại.
- Đơn vượt 10 ô vẫn nằm trong mục Đơn mang về khác; không mất nút/chức năng xem. Vị trí là state giao diện, chưa đồng bộ giữa thiết bị hoặc lưu database, không phải 10 bàn Dine-in. Không tự release Kitchen Claim/custody.
- Nhóm liên quan **44 PASS**, full regression **220 PASS / 0 FAIL**, analyzer **0 issues**, formatter/diff check sạch. 6 test slot mới đã nằm trong tổng 220. Chi tiết file/phạm vi: [TAKEAWAY_FIXED_SLOTS.md](TAKEAWAY_FIXED_SLOTS.md).
- Người dùng yêu cầu commit/push cả phần đã hoàn tất. Phạm vi Mobile gồm các thay đổi khu Mang về, điều hướng bàn trống, Chi tiết bàn số khách/tên người gọi và tài liệu/test đang chờ; BE chỉ script thêm bàn và báo cáo readback thực tế. Không stage secrets/APK/evidence tạm, không deploy/migration hoặc force push.

## 2026-11-13 — Bỏ Mang về khỏi Tất cả, bổ sung metadata Chi tiết bàn và thêm bàn thật

- Theo yêu cầu tiếp theo: chỉ hiển thị ô MV khi chọn khu Mang về; bỏ block trùng khỏi Tất cả ở Demo/API, rút tiêu đề còn MANG VỀ. Dọn wrapper/helper không còn dùng.
- Giữ TableDetailScreen và các card/sheet Demo chung. MainTableDetailRepository đọc optional Order.Note qua GET (batch tối đa 5 đồng thời) vì session-bill DTO runtime thiếu ghi chú. Parse chính xác Số khách thông báo: N của lượt hợp lệ mới nhất; không cộng qua các lượt, không thay bằng capacity. Hiển thị người gọi từ cashierId/Identity ngay trên card lượt, không giả người gọi là người được phân công phục vụ.
- Backend không đổi API/schema. Theo xác nhận của người dùng “Mỗi chi nhánh thêm 10 bàn”, script mới AICOS-BE/scripts/Expand-LocalFloorPlan.ps1 đã preflight/apply/readback thật: 3 chi nhánh đều 30 → 40, tổng 120. Giữ IDs/QR/status/khu của bàn cũ; chạy lại preview missing=0. Chỉ tạo 30 bàn mới qua API và login/logout phiên quản trị, không sửa order/payment hoặc migration.
- 5 test guest metadata mới; full Flutter **214 PASS / 0 FAIL**, analyzer **0 issues**. Đã formatter/diff check; test responsive Demo được mount mới mỗi width để không nhầm state chọn khu được giữ với lỗi sản phẩm. Không dùng test mock làm bằng chứng DB: kết quả 120 bàn là API readback riêng.
- Tài liệu: [TABLE_DETAIL_GUEST_AND_TAKEAWAY_FOLLOWUP.md](TABLE_DETAIL_GUEST_AND_TAKEAWAY_FOLLOWUP.md); Backend docs/LOCAL_FLOOR_PLAN_40_TABLES.md. Đơn cũ chưa lưu note vẫn ghi chưa có dữ liệu. Chưa tự commit/push/deploy.
- Cập nhật điện thoại: phiên attach cũ mất kết nối; thiết bị vẫn authorized và reverse 8081 giữ nguyên. Chạy lại run-local.ps1, assembleDebug PASS 33.5 giây, cài APK 12.1 giây, app mới khởi động trên CPH2333. Chưa tự đăng nhập/tạo đơn để nghiệm thu E2E; không coi startup debug là xác nhận đầy đủ UI sau đăng nhập.

## 2026-11-13 — Chạy bản Sơ đồ bàn mới trên điện thoại thật

- Theo yêu cầu chạy thử: phát hiện CPH2333 (506e58f8), Android 13; Gateway `/health/live` HTTP 200. Script `run-local.ps1` xác minh Gateway/Identity và ADB reverse 8081, chạy API Mode vào Backend hiện có.
- Gradle assembleDebug PASS (68.3 giây), cài APK PASS, Flutter khởi động và kết nối VM Service. Log startup chưa thấy exception layout/crash; có skipped-frame warning lúc debug startup, chưa đánh giá hiệu năng release.
- Giữ Flutter run để theo dõi, chưa tự đăng nhập hoặc tạo đơn/dữ liệu kiểm thử trên database đang dùng. Chưa xác nhận thủ công màn Bàn sau đăng nhập; không coi startup PASS là E2E luồng tạo đơn/Mang về PASS. Không restart Backend, migration, sửa Gradle, commit hoặc push.

## 2026-11-13 — Mỗi đơn Mang về một ô, bàn trống mở tạo đơn

- Theo lựa chọn người dùng: khu Mang về có các ô MV01/MV02…, mỗi ô đại diện một đơn thật đang xử lý. Bấm ô mở đúng đơn, nút cộng tạo đơn mới; có chip chọn khu và tìm nhãn MV/mã đơn. Demo/API dùng chung grid/card, giữ màu/font và khung bàn nhỏ. Mã MV là nhãn hiển thị, không tạo bàn hoặc mã nhận giả trong DB.
- API map tải GET orders type=Takeaway phân trang 30 bản ghi, giữ state riêng với tab Đơn hàng. Có retry/load more, dedup/update ID, offset theo raw page, chặn phản hồi cũ sau logout/đổi branch. Không suy diễn readiness Cup từ Order.Status; trạng thái thiếu hiển thị đúng giới hạn.
- Bàn Available chưa có session mở thẳng CreateOrderScreen.main, nút “+ Tạo đơn”; bàn có khách/session vẫn Chi tiết. Giữ RBAC, session/idempotency guard lúc gửi đơn. Mở màn hình không POST hoặc tạo session tự động.
- File chính: `takeaway_map_entry.dart`, `takeaway_map_section.dart`, `takeaway_map_tile.dart`; controller MainStaff, router, map/filter, Demo TableScreen/takeaway_sections; xóa card tổng hợp `takeaway_area_card.dart` không còn dùng. Chi tiết: [TAKEAWAY_ORDER_GRID.md](TAKEAWAY_ORDER_GRID.md).
- Regression toàn bộ Flutter **209 PASS / 0 FAIL**, 7 test mới đã nằm trong tổng 209; chạy riêng 7 PASS. Nhóm liên quan 51 PASS trước khi thêm guard async cuối. Kiểm tra 360/393/430px và text scale 1.4. Formatter/diff check sạch; sửa một lint braces trong test sau full run, analyzer cuối **0 issues**.
- Lỗi trong quá trình: fixture bàn cũ cần đổi thành Occupied để tiếp tục kiểm tra Chi tiết; test bàn trống đặt đúng viewport điện thoại để tránh bấm dưới navigation; vị trí import mới được sửa trước khi full suite load test đó. Các assertion nghiệp vụ được giữ và chạy lại, không bỏ qua lỗi layout.
- Test là widget/HTTP mock; chưa kiểm tra device/PostgreSQL E2E. Dùng API có sẵn, không sửa Backend/database/migration/Payment, không deploy hoặc commit/push.

## 2026-11-13 — Sơ đồ bàn API dùng UI Demo

- Dùng chung header, filter controls, summary, khu vực/card bàn, Mang về và empty state; giữ Demo Mode. Khu vực lấy ID/tên thực từ API; đổi chi nhánh reset filter. Giữ các callback mở bàn/tạo đơn hiện có.
- Tách `main_table_filters.dart`, `table_filter_controls.dart`, `main_takeaway_summary.dart`; cập nhật map, shared section/summary/takeaway, repository/controller và staff screen. Xem [TABLE_MAP_UI_PARITY.md](TABLE_MAP_UI_PARITY.md).
- Backend Ordering bổ sung GET `orders/staff/takeaway-summary`: tenant/branch-scoped, đếm toàn chi nhánh, không lấy từ trang đầu. Chưa deploy; runtime cũ 404 hiển thị chưa có số liệu. Bộ lọc vận hành chưa có dữ liệu theo bàn được khóa, không suy diễn Payment/Serving.
- Đã sửa lỗi nested horizontal row gây constraints không hữu hạn và summary/card Mang về tràn khi tăng chữ. Kiểm tra 360/393/430px, chữ 1.4x, filter/search/reset chi nhánh, response sai chi nhánh và fallback 404.
- Formatter đã chạy; Flutter **202 PASS / 0 FAIL**, analyzer **0 issues**. Backend safe regression **488 PASS**, gồm 4 test summary TestServer/InMemory; không tính các lớp opt-in PostgreSQL/Redis bị loại khỏi lượt chạy là PASS. Chưa device/runtime E2E.
- Không chạy migration, thay đổi database, deploy hoặc sửa nghiệp vụ Payment/Bill. Source runtime đầy đủ còn phụ thuộc schema Cup chưa rollout; không thay image hotfix hiện tại trong task này. Sau khi hoàn tất, người dùng yêu cầu commit/push cả Mobile và Backend; Mobile giữ nhánh main, Backend giữ nhánh be/mobile-staff-operations-20261112. Kết quả remote được xác minh và báo riêng sau push.

## 2026-11-12 — UI parity Chi tiết bàn và chuẩn bị commit/push theo yêu cầu

- Dùng tiếp TableDetailScreen/widget Demo chung; sửa branch label đúng tên thực, không dùng khu vực thay chi nhánh. Hiển thị trạng thái Ngừng phục vụ đúng nguồn, dữ liệu nhân viên thiếu ghi Chưa có dữ liệu.
- TableTotalCard giữ nhãn Tổng tiền; thanh dưới giữ vị trí bill/gọi thêm như Demo, bill disabled khi API chưa hỗ trợ; không bật mutation giả. Home bỏ nhãn tên service khỏi subtitle, không thêm số liệu mẫu.
- Đối chiếu các trang khác và ghi rõ những phần còn PARTIAL: [MOBILE_DEMO_UI_PARITY.md](MOBILE_DEMO_UI_PARITY.md). Chưa tuyên bố toàn bộ Mobile đạt parity; không sửa Backend/schema/Payment business logic.
- Nhóm test liên quan 15 PASS; full/analyzer ghi sau khi hoàn thành. Formatter đã chạy. Người dùng yêu cầu commit/push Mobile; rà soát phạm vi gồm các thay đổi đang chờ từ các lượt trước, bỏ ảnh screenshot đen không hợp lệ, không đẩy APK/.env/fixture entry tạm.
- Xác minh cuối: toàn bộ Flutter **195 PASS**, analyzer **0 issues**, git diff --check sạch. 15 test liên quan đã nằm trong tổng 195. Không chạy mutation test lên Backend thật. Commit/push chỉ sau khi rà staged files, theo yêu cầu trực tiếp của người dùng; kết quả remote báo ở phản hồi cuối.

## 2026-11-12 — Giữ UI Demo cho Chi tiết lượt gọi món tại bàn

- Theo lựa chọn người dùng: MainTableDetailScreen không đẩy thẳng screen xử lý riêng nữa; mở chính OrderDetailSheet đang dùng ở Demo với cùng background/radius/padding/badges/metadata/item/history. Không copy thêm màn hoặc dùng data Demo cho API.
- Thêm optional backendReadOnly và nút Mở xử lý đơn hàng: thiếu giờ gửi/hoàn tất Bar, lịch sử thì ghi chưa có dữ liệu; status item tổng hợp ghi Theo trạng thái đơn để không giả Serving từng món. Demo mặc định giữ labels cũ. Giữ lối vào screen xử lý/Cup/Cash hiện có khi người dùng chủ động bấm.
- File: `lib/screens/main_table_detail_screen.dart`, `lib/widgets/table_detail/order_detail_sheet.dart`, `test/main_round_detail_sheet_test.dart`. Flexible bảo vệ metadata/status dài, không đổi thiết kế gốc.
- Parity/navigation **5 PASS** (360/393/430px, unknown fields, Demo defaults, API Table → sheet đúng → xử lý khi bấm). Regression Demo/bàn/sheet **37 PASS**, đã bao gồm 5 test parity; nhóm liên quan trước đó 11 PASS, không cộng dồn vì overlap. Mock/widget, chưa phải live Backend/device E2E.
- Formatter đã chạy; ba lint chỉ trong test mới đã sửa; analyzer cuối **0 issues**. Chi tiết: [ORDER_ROUND_UI_PARITY.md](ORDER_ROUND_UI_PARITY.md). Không Backend/schema/data/migration, máy ảo, deploy, commit/push.

## 2026-11-12 — Nối lại API sau khi chuyển từ máy ảo về điện thoại

- Điện thoại 506e58f8 authorized nhưng reverse trống; Gateway và Identity branches HTTP 200. Chạy PrepareOnly phục hồi reverse 8081, không restart Backend/điện thoại hoặc sửa dữ liệu.
- Bản preview chỉ build cho máy ảo qua target tạm; khi chạy trên điện thoại cần target lib/main.dart và API Mode thật. Không lấy screenshot đen từ AVD lỗi làm ảnh nghiệm thu. Lượt máy ảo đã dừng theo yêu cầu người dùng.

## 2026-11-12 — Hoàn thiện UI Chi tiết đơn hàng theo theme Mobile

- Giữ screen/API/Theme hiện tại; mã đơn nổi bật, badges Order/Payment độc lập, thông tin người gọi/thời gian/ghi chú. Tách widget `main_order_item_card.dart` cho từng dòng món, chip tùy chỉnh Wrap, đơn giá/thành tiền và ghi chú.
- View phân section danh sách món/tổng tiền/thanh toán, tổng tiền lấy finalAmount thật, không suy từ tổng dòng. Giữ callback/guard giao món, Cash/QR/Cup; không bổ sung thao tác nghiệp vụ BLOCKED. Thêm kéo để refresh, tooltip cập nhật, loading/empty/error/retry rõ ràng.
- File: `main_order_detail_view.dart`, `main_order_information_card.dart`, widget món mới, `main_order_detail_screen.dart`, test responsive mới và ba test resilience/cash/sync-contract chỉnh thao tác cuộn cho layout dài hơn.
- Nhóm layout/read/cash cuối: **17 PASS**, 360/393/430px + text scale 1.3, nội dung dài, callback và lỗi/retry. Test widget/HTTP mock, chưa phải E2E hoặc visual review trên điện thoại thật.
- Regression cuối toàn bộ Flutter: **190 PASS / 0 FAIL**, exit 0; analyzer **0 issues**, formatter sạch. Lượt full đầu 189 PASS/1 FAIL do test đối soát chưa cuộn tới card mới; đã giữ nguyên assertion, bổ sung scroll và chạy lại full PASS. Nhóm 17 đã nằm trong tổng 190, không cộng dồn.
- Chi tiết: [ORDER_DETAIL_UI_COMPLETION.md](ORDER_DETAIL_UI_COMPLETION.md). Không đổi Backend/database, migration, deploy hoặc commit/push.

## 2026-11-12 — Giữ ADB reverse trong phiên chạy local

- Lỗi lặp lại: thiết bị authorized nhưng reverse trống; Gateway/Identity HTTP 200, các service Up. Đã chạy PrepareOnly phục hồi mapping 8081 thành công.
- `scripts/run-local.ps1` bổ sung job kiểm tra 5 giây/lần trong nhánh launch Flutter: chỉ nối lại đúng cổng/thiết bị khi thiếu; dọn job khi Flutter thoát. PrepareOnly/F5 preLaunchTask vẫn chỉ nối một lần. Không restart ADB/Backend, không thay URL/Gradle/Dart/database.
- Parser PASS, PrepareOnly/mapping PASS; watcher smoke giữ job Running với mapping hiện có rồi dọn. Không cố tình xóa mapping khi app đang dùng, chưa chạy thêm phiên Flutter hay xác minh submit thật. Chi tiết: [LOCAL_BACKEND_CONNECTIVITY.md](LOCAL_BACKEND_CONNECTIVITY.md).
- Chỉ sửa runner và tài liệu; không commit/push.
- Flutter analyze cuối lượt: **0 issues**; git diff --check PASS. Không chạy lại widget suite vì không sửa Dart/UI.

## 2026-11-12 — Ordering local hotfix bảo vệ phiên, không migration

- Theo phê duyệt hướng tương thích schema: export baseline Backend ff3a474 trong TEMP, backport guard expectedSessionId thực tế từ 5636b52 cùng optional DTO/capability; giữ source CupV1 đang làm nguyên vẹn. Không thêm bảng/cột hoặc bỏ guard Mobile.
- Backend thêm script chuẩn bị và overlay image riêng; chỉ thay Ordering. 94 HTTP regression PASS (gồm 8 guard/MobileCounter), Docker build PASS; live/ready 200, Gateway protected capabilities không JWT 401. Test dùng InMemory/TestServer, không coi là Mobile/PG E2E.
- Fingerprint 7 bảng Ordering, gồm lịch sử 8 migration, giữ nguyên; các container khác giữ ID/image/start time. MigrateOnStartup=false, Recovery/Cup OFF, không đổi credentials, tạo đơn thử, login hoặc SQL mutation.
- Cuối lượt điện thoại không còn trong ADB; cần kết nối lại và dùng runner Mobile trước khi thử gửi đơn thật. Không tuyên bố UI submission PASS.
- Kết quả/command/image/rollback: `AICOS-BE/docs/ORDERING_SESSION_HOTFIX_LOCAL_RESULT.md`. Chỉ sửa Markdown phía Mobile; không thay Dart nên không chạy lại Flutter suite. Không commit/push.

## 2026-11-12 — Ordering update dừng ở preflight schema

- Người dùng duyệt cập nhật riêng Ordering local, không migration. Catalog/history READ ONLY xác nhận database `aicos_ordering.ordering` mới có 8 migration cũ; thiếu fulfillment_mode và 4 bảng admission/fulfillment mà source hiện tại map.
- Không build/deploy bản full không tương thích; giữ nguyên container/image/start time và MigrateOnStartup=false. Không DDL/DML, tạo đơn hoặc sửa credentials. Tắt feature flag không loại mapped column khỏi SELECT.
- Báo cáo và hai hướng tiếp tục: [ORDERING_LOCAL_UPDATE_PREFLIGHT.md](ORDERING_LOCAL_UPDATE_PREFLIGHT.md). Cần backport tương thích schema được kiểm thử hoặc duyệt rollout schema riêng; không bỏ guard Mobile để vượt lỗi. Chỉ sửa Markdown, không chạy lại Flutter test/analyzer.

## 2026-11-12 — Chẩn đoán lỗi gửi thêm món: Ordering runtime cũ

- Người dùng báo thông báo yêu cầu cập nhật bảo vệ phiên trước khi gọi thêm. Log Gateway có GET capabilities 200 lặp, không có POST tạo Order tương ứng; reverse 8081 đang tồn tại. Đây là guard trước submit, không phải thất bại sau khi lưu Order.
- Image Ordering đang chạy được build `2026-11-04T13:58:47Z`; kiểm tra bản sao assembly chỉ đọc từ container: có CounterIdempotency/CounterTableSessions/TableOrderFilter nhưng không có ExpectedTableSession. Source hiện tại đã có `ExpectedTableSession=true`; Mobile từ chối khi expectedSessionId có giá trị mà capability chưa đúng.
- Không bỏ expectedSessionId hoặc nới guard để gửi vào phiên khác. Chỉ restart image cũ không bổ sung capability; cần build source phù hợp, kiểm tra schema/flags/startup migration và phê duyệt cập nhật runtime trước khi thay container. Chưa deploy/recreate, tạo đơn thử, chạy migration hoặc sửa dữ liệu.
- Chỉ cập nhật tài liệu; không sửa code nên không chạy lại Flutter test/analyzer. Chưa tuyên bố gửi đơn thành công.

## 2026-11-12 — Khôi phục kết nối điện thoại với Backend local

- Kiểm tra lại sau khi người dùng chạy lại: mapping reverse lại rỗng, nhưng Gateway/Identity vẫn HTTP 200. Người dùng xác nhận gõ `flutter run` trực tiếp. Lệnh này bỏ qua bước chuẩn bị kết nối của runner; chưa có bằng chứng chính `flutter run` xóa mapping. Đã phục hồi reverse, hướng dẫn dùng runner thay cho launch trực tiếp hoặc PrepareOnly khi app đang chạy. Không khởi động lại Backend.

- Docker Engine 29.7.2 hoạt động; Gateway/main services đang Up, PostgreSQL và Redis healthy. GET trên máy tính tới `127.0.0.1:8081/health/live` và Identity branches active của tenant local đều HTTP 200.
- Điện thoại `506e58f8` authorized, nhưng danh sách ADB reverse rỗng. Mobile mặc định `127.0.0.1:8081`, Gateway chỉ publish loopback nên thiếu mapping ngăn app tiếp cận Gateway theo cấu hình hiện tại.
- Chạy `scripts/run-local.ps1 -DeviceId 506e58f8 -PrepareOnly`: PASS; kiểm tra mapping `UsbFfs tcp:8081 tcp:8081` đã tồn tại. Không tự khởi động lại app/container hoặc đổi URL/Firewall/database.
- Probe HTTP bằng shell Android không có output, chưa được coi là bằng chứng HTTP 200 từ thiết bị hoặc đăng nhập thành công. Người dùng thử lại thao tác trong app sau khi mapping phục hồi; nếu app được build URL override khác phải xác minh riêng.
- Chỉ cập nhật tài liệu; không sửa Dart/Gradle/Backend, không migration, commit/push. Không chạy lại analyzer/tests vì không thay code.

## 2026-11-11 — Chốt phần Menu, giỏ hàng và theo dõi Order đang dở

- Xác minh log regression của lượt triển khai trước kết thúc **186 tests PASS** (`All tests passed!`), không dùng con số 174 cũ cho phần mới. Có 12 test mới cho cart limits, đọc chi tiết và feed vận hành; nhóm liên quan 32 PASS đã nằm trong tổng regression, không cộng dồn.
- API Mode chặn vượt 50 dòng/99 món mỗi dòng trước khi gửi. Sửa/gộp giỏ validate trên bản dự kiến rồi mới lưu, lỗi giữ nguyên dòng cũ; nháp sai vẫn xem/sửa/xóa được nhưng không submit. Demo giữ quy tắc cũ.
- Menu không tải trùng khi đang refresh; danh mục đã bị bỏ được reset về Tất cả. Adapter kiểm tra Order ID, screen kiểm tra branch trước khi hiển thị.
- Chi tiết món được hiển thị dù API lịch sử thanh toán lỗi; phần lịch sử báo chưa tải được thay vì kết luận không có giao dịch. Không thay đổi nghiệp vụ thanh toán hoặc tự mở nút thu tiền.
- Orders và Kitchen tải độc lập: một feed lỗi không làm mất kết quả thành công của feed kia. Có retry riêng; phiếu Bar cũ bị khóa thao tác khi tải lỗi/busy. SessionExpired vẫn xóa cả hai feed và trở về luồng đăng nhập.
- Code liên quan: `create_order_controller.dart`, `main_staff_controller.dart`, `main_operations_repository.dart`, hai screen Create/Order Detail, `main_staff_screen.dart`, các widget Cart/Orders/Order Detail. Chi tiết và danh sách đầy đủ: [MOBILE_ORDER_FLOW_COMPLETION.md](MOBILE_ORDER_FLOW_COMPLETION.md).
- Chỉ model/controller/widget/HTTP mock và repository double; chưa chạy Mobile–Backend/device E2E. Không đổi Backend, schema/dữ liệu thật, credentials, feature flags hoặc Payment/Bill business logic; không deploy/commit/push. Các blocker policy/schema vẫn giữ nguyên.

## 2026-11-07 — Ưu tiên hoàn thiện chức năng Mobile phục vụ từng ly

- Chỉ sửa Mobile; giữ API/Theme/Demo/WholeOrder và các guard CupV1 hiện có. Thêm hướng dẫn trên card Order CupV1; bộ lọc Tất cả/Sẵn sàng/Ly của tôi/Đang chờ-pha/Đã giao và tổng tiến độ toàn Order.
- Panel tách lỗi thao tác với lỗi tải, giữ thông báo 409 sau refresh; dữ liệu cũ khi mất mạng chỉ được xem, khóa mutation đến khi tải lại thành công. Resume ứng dụng tự đọc lại, không tự retry POST. Ly Served không bị báo quá hạn bởi claim lịch sử. Không auto-release hoặc thêm Manager override/chuyển bàn giả.
- File: `lib/models/main_cup_serving.dart`, `lib/widgets/serving/main_cup_filters.dart`, `main_cup_serving_panel.dart`, `main_order_card.dart`; test mới `test/main_cup_serving_flow_test.dart`.
- Formatter 5 file đã chạy; `flutter analyze`: **0 issues**. Test Cup **15 PASS** (8 mới); regression toàn bộ `flutter test --no-pub --dart-define=AICOS_MAIN_API=false`: **174 PASS**, exit 0. Responsive 360/393/430px; Claim→Pickup→Serve/confirmation/version-fence, 409/reload chủ khác, offline khóa snapshot cũ và resume chỉ GET. Lỗi ban đầu trong mã mô phỏng lifecycle đã sửa và chạy lại; không tính lượt lỗi là PASS.
- Đây là model/widget/MockClient, chưa phải Backend/device E2E. Pending request vẫn trong State, chưa bền vững qua đóng màn hình/app kill. Public Cup mode selection, transfer, TTL/Manager và Dine-in close còn cần duyệt; flags vận hành không đổi.
- Chi tiết: [MOBILE_CUP_SERVING_USABILITY.md](MOBILE_CUP_SERVING_USABILITY.md). Không sửa Backend/Payment/Bill/database, không migration/deploy/commit/push.

## 2026-11-07 — Rà soát blocker CupV1 và kiểm thử quyền SQL tối thiểu

- Giữ nguyên Dart/UI và phần Backend CupV1 đã DONE. Backend bổ sung `CupServingAclFixture.cs`/`CupServingAclInfrastructureTests.cs`, mode runner `-CupAcl`, SQL prerequisites proposal và hardening preflight quyền. Chỉ role mới non-owner/credentials test riêng trên PostgreSQL tmpfs có guard; không đổi credentials/schema/data vận hành.
- Fresh Backend regression **484 PASS**, ACL **1 composite PASS**, Cup concurrency/crash/Redis/recovery **1 composite PASS**, đều 0 FAIL/0 SKIP. Role test chạy SQL bằng `kitchen_svc`/`ordering_svc`, chứng minh pipeline 2 Staff/2 ly + replay, 10 operations/inbox, ledger UPDATE/DELETE denied, cross-database CONNECT denied; Manager không bypass claim owner; transfer legacy 409 giữ nguyên bàn/claim.
- Formatter Cup: 5 files/0 changed; Flutter analyze **0 issues**; `main_cup_serving_test.dart` **7 PASS** (mock/widget). Không gọi đây là Mobile E2E; full 166-test suite là kết quả lượt trước, không chạy lại không cần thiết.
- Thiết kế TTL/Manager, transfer location version + durable workflow và Dine-in close ở `AICOS-BE/docs/CUP_SERVING_BLOCKER_RESOLUTION_REVIEW.md`; chưa triển khai policy/schema mới. Legacy customer cancel/no-show/unfulfillable/exception là FAIL readiness audit cần duyệt vì liên quan refund/close; Payment/Bill giữ nguyên.
- User xác nhận chưa clone Web FE: client runtime NOT RUN. Public Order vẫn WholeOrder nên Mobile Create Order→Cup E2E BLOCKED/NOT RUN, không ép mode fixture rồi báo PASS. Chờ duyệt source mode selection và các policy liên quan trước khi mở luồng.
- Không deploy/commit/push, không bật production flags; container cũ giữ nguyên, chỉ cleanup tài nguyên test mới.

## 2026-11-07 — CupV1 Admission V2, HTTP serving và đồng bộ phi thanh toán

- Backend tiếp tục core 4+2 bảng, không viết lại hoặc thêm EF migration: Admission V2 tạo identity ly/order-item/sticker + receipt cùng transaction; legacy Redis có mode marker và bỏ qua CupV1. Capture/dispatch/checkpoint V2 tách consumer/flag.
- Backend thêm GET cups và POST start/ready/claim/renew/release/pickup/serve, giữ owner/version/fence/idempotency/audit; Claim/Renew đòi cấu hình policy được duyệt, không có TTL mặc định hoặc auto-release. Snapshot transport dùng machine key riêng, lease/fencing/ACK validation, inbox/projection và replay định kỳ bằng durable due time.
- Mobile thêm `main_cup_serving.dart`, `main_cup_serving_repository.dart`, `main_cup_card.dart`, `main_cup_serving_panel.dart`; tích hợp có điều kiện CupV1 vào Order Detail hiện tại. Có trạng thái từng ly/người nhận/hold/quá hạn, physical confirmation, refresh 15 giây foreground, loading/error và retry cùng key/payload. Pending intent gắn actor để không retry dưới tài khoản khác. Không đổi Demo hoặc luồng Payment/Bill.
- `test/main_cup_serving_test.dart`: 7 tests model/actor binding/retry/tên người nhận/widget 360/393/430; toàn bộ Flutter **166 PASS**, analyzer **0 issues**, formatter đã chạy. Tên chủ claim tái sử dụng API staff display-names có scope, fallback ID nếu chưa lấy được tên. Đây là mock HTTP/widget, chưa là Mobile-to-Backend/device E2E.
- Backend regression **484 PASS / 0 FAIL / 0 SKIP**, recovery PostgreSQL/Redis **18 PASS / 0 FAIL / 0 SKIP** và CupV1 **1 composite PASS / 0 FAIL / 0 SKIP** (nhiều assertion, không đếm thành nhiều test E2E). Hai EF model không pending changes, 7 checksum/2 migration giữ nguyên. Cuối lượt preflight/SQL test pass, container cũ giữ nguyên, chỉ cleanup tài nguyên tạm.
- Backend migration test đã thực thi trên cluster tmpfs có guard/preflight/checksum, không DB vận hành. Kết quả cuối/backend files/API/SQL audit và blocker xem `AICOS-BE/docs/CUP_SERVING_V2_IMPLEMENTATION.md` và generated `CUP_SERVING_INFRASTRUCTURE_RUN.md`; giữ kết quả thực tế tách với tests NOT RUN.
- Production creation/mode selection chưa mở, TTL/Manager và Dine-in close/transfer vẫn cần duyệt. Không deploy/commit/push, không bật flags trên môi trường vận hành.

## 2026-11-07 — Tái hiện và sửa race Kitchen admission/payment

- Sau khi người dùng bật Docker, tạo PostgreSQL 16/Redis 7 test tmpfs qua runner có guard, network/credentials/port riêng. Không chạm DB vận hành, không migration, không restart stack cũ.
- Tái hiện lỗi: admission đã INSERT ticket nhưng chưa commit, Kitchen payment handler đọc không thấy rồi bỏ qua; sau commit ticket vẫn unpaid và bị ẩn. Test trước sửa **10 PASS / 1 FAIL**, lỗi đúng assertion IsPaid.
- Sửa riêng Kitchen payment mirror handler dùng cùng khóa transaction tenant/Order với admission, xác minh branch, cập nhật rồi thông báo sau commit. Không đổi API/DTO, không sửa Payments/Bill hay UI.
- Kết quả cuối: **11 PostgreSQL/Redis tests PASS / 0 FAIL / 0 SKIP**, gồm real Redis normal flow, controlled overlap và concurrent duplicate không trùng ticket/stickers; **483 Backend regression PASS / 0 FAIL / 0 SKIP**. Controlled overlap gọi handler thật trực tiếp với PostgreSQL thật; không phải full Gateway/cash API E2E. Formatter/diff check PASS.
- Snapshot ID/image/start/status/restarts của container cũ giữ nguyên, chỉ cleanup tài nguyên test mới. Tài liệu `AICOS-BE/docs/CI_KITCHEN_QUEUE_DIAGNOSIS.md` và generated infrastructure run cập nhật bằng chứng.
- Chưa chạy lại GitHub Actions/full Compose smoke. Không kết luận sửa mọi trường hợp mất Redis event: payment đến trước admission bắt đầu vẫn cần durable recovery riêng. Không deploy/commit/push; Flutter không chạy lại vì không đổi Dart.

## 2026-11-07 — Chẩn đoán CI Kitchen queue sau thanh toán

- Đối chiếu logs mới: Order/cash thành công, Kitchen đã subscribe trước đó, GET queue trả 200 nhưng không tìm thấy Order. Chưa đủ bằng chứng xác định trạng thái ticket; race thanh toán đến trước admission commit là rủi ro xác minh từ source, chưa kết luận nguyên nhân run CI.
- Backend thêm diagnostic logs sau admission commit và tại các nhánh payment missing/already-paid/saved. Không ghi credentials/token/nội dung món; không thay đổi nghiệp vụ, Payment/Bill, schema hoặc UI.
- Tài liệu: `AICOS-BE/docs/CI_KITCHEN_QUEUE_DIAGNOSIS.md`. Kitchen regression: **27 PASS / 0 FAIL / 0 SKIP**, HTTP/InMemory và metadata, không phải PostgreSQL/Redis E2E.
- Docker Engine hiện không chạy nên tái hiện hạ tầng **BLOCKED / NOT RUN**. Chưa tuyên bố sửa xong lỗi CI. Không migration, deploy, commit/push. Flutter analyze/test không chạy lại vì không đổi Dart/UI.

## 2026-11-07 — Sửa CI Compose smoke Backend (không sửa Mobile)

- Đối chiếu log 99 FAIL: lỗi đầu POST Orders 500, ID rỗng gây cascade/grep usage. Source workflow tạo DB mới nhưng Order/Kitchen migration=false, chưa có bootstrap bảng; exception SQL cụ thể của run chưa được cung cấp.
- Backend thêm `docker-compose.ci.yml` opt-in bắt buộc; workflow job CI dùng merged config và project theo run ID, path filters bao gồm scripts/override, validate config và chạy hermetic script tests trước startup. Không đổi Compose gốc/appsettings hoặc cấu hình vận hành.
- Sửa smoke script fail-fast, required Order GUID, safe grep/status multiline, login retry stderr và helper subshell truyền lỗi; tránh in raw login body/token/password. Thêm 8 mock HTTP regression scenarios, không gọi API thật hoặc Docker stack.
- Kiểm tra: Bash syntax PASS; 8 scenarios PASS; Compose config với env giả PASS (base Order/Kitchen false, CI true); thiếu CI opt-in bị reject đúng exit 1; diff whitespace PASS. Full GitHub Actions/Compose E2E NOT RUN, chưa kết luận CI đã xanh. Không chạy lại Flutter/.NET suites vì không sửa app code.
- Báo cáo Backend `docs/CI_COMPOSE_SMOKE_FIX.md`. Không sửa UI/Dart, database, migrations, credentials; không start/restart/deploy container, xóa volume, commit/push. CI migration trên DB tạm chỉ xảy ra khi người dùng chạy workflow mới sau push.

## 2026-11-07 — Cup Serving conditional approval: foundation và legacy guards

- Rà soát schema/source: gộp audit/idempotency vào cup_operations append-only, giảm proposal từ 5 Kitchen + 2 Ordering xuống 4+2; reuse ticket/item/sticker/admission receipts và local OrderItem/outbox proof, không truy cập DB service khác. Backend review mới: `docs/CUP_SERVING_CONDITIONAL_APPROVAL_REVIEW.md`, kèm migration/test plan/gates.
- Backend repo riêng: contracts stable CupId UUIDv5/golden vector/snapshot/hash/ACK; domain prep/claim/pickup/serve/release/renew/overdue giữ custody; transaction unit of work với version/cycle/fence/role/scope/key locks + audit/outbox; Ordering inbox/projection core không sửa financial/session state. Các core chưa DI register/map HTTP hoặc worker; source v2 proof phải có, không tự convert legacy.
- Chuẩn bị EF migrations `20261106183333_KitchenCupServingFoundation`, `20261106183340_OrderingCupFulfillmentFoundation`, model snapshots và SQL bundle `docs/migrations/cup-serving/` trong Backend; không apply SQL/migration lên DB nào. MigrateOnStartup vẫn false; new binary cần expand schema, không deploy hoặc restart runtime.
- Mobile chỉ thêm `MainOrder.fulfillmentMode` default WholeOrder và canDeliver guard, test `main_fulfillment_mode_test.dart`: CupV1/unknown không dùng nút giao toàn Order. Giữ UI/style/Demo/Payment; không dựng Serving API/UI giả. Kitchen public capability Cup/Claim vẫn version 0; Order DTO detail/list additive mode.
- Legacy backend guards chặn CupV1 deliver/cancel unpaid/switch/transfer/ticket status/remake/sticker và giữ hold khi legacy event có thể reset cup. Paid exception/refund/session close/expiry và các đường tài chính chưa sửa, ghi blocker trước enable. Transfer/sticker v2/dual admission/reconciliation chưa hoàn chỉnh.
- Kết quả cuối: Backend **482 PASS/0 FAIL/0 SKIP** (21 tests mới domain/InMemory/TestServer/offline EF metadata; exclude PostgreSQL-only classes), BuildingBlocks **15 PASS**, Flutter targeted **15 PASS** có overlap, full **159 PASS**, analyzer **0 issues**. Test đầu có lỗi assertion FK rỗng và fixture thiếu Include Items; đã sửa tests, không sửa financial logic. PostgreSQL/Redis Serving, migration apply, hardware/Web/full E2E **NOT RUN**.
- Formatter cuối **199 files, 0 changed**; Git diff whitespace, static Up SQL scope/destructive scan và 7 SQL/EF SHA256 checksums PASS. Đây là kiểm tra file, không phải migration/preflight PostgreSQL đã chạy.
- Chỉ chuẩn bị test plan cô lập; không dùng lịch sử 9/18 PG tests để chứng nhận schema/flow mới. TTL/Manager evidence/system worker và Dine-in auto-close còn cần duyệt; không tự chốt chính sách, không sửa Payment/Bill, không chạm DB chính hoặc Windows test DB, không bật feature/deploy/commit/push. Ghi rõ trạng thái PARTIAL/production BLOCKED trong report.

## 2026-11-07 — Thiết kế Serving từng ly và Multi-Staff Claim (chưa code)

- Đọc lại OrderItem/DTO/events/admission hash/outbox, Kitchen ticket/sticker/transition/delivery handlers, role policies, auto-close session, Mobile whole-order delivery và Demo claim; đối chiếu GAP/progress/recovery implementation. Giữ toàn bộ thay đổi source của lượt trước.
- Thêm Backend `docs/ITEM_LEVEL_SERVING_AND_MULTI_STAFF_DESIGN.md`, Mobile `docs/ITEM_LEVEL_SERVING_AND_MULTI_STAFF_PROPOSAL.md`; cập nhật link README/GAP/design hiện có. Đề xuất CupV1 riêng từng quantity, identity ổn định, Kitchen authoritative prep/claim/serve, Ordering summary projection; đây là đổi phạm vi/ownership so với PerLineV1 cũ cần duyệt.
- Thiết kế Reserved vs Carrying, timeout Overdue/review không tự release, Manager physical evidence + fencing, version/idempotency/audit, schema 5 Kitchen + 2 Ordering tables với additive columns/migrations dự kiến, admission v2 giữ v1 hash, durable projection, API/DTO/RBAC, UI API mode và test matrix/rollback.
- Ghi rõ Web legacy bypass guards, combo component chưa có, session auto-close theo payment/location transfer vẫn là blocker rollout DineIn; không sửa Payment/Bill để vượt phạm vi. Feature vẫn BLOCKED, test mới NOT RUN.
- Chỉ cập nhật Markdown; không sửa source/config, tạo EF migration, kết nối/chỉnh DB, chạy SQL/seed, tạo account/JWT, khởi động/restart service, deploy hoặc commit/push. Kiểm tra links/schema-table count/Markdown/diff; không chạy lại business test suites cho tài liệu hoặc coi test lịch sử là nghiệm thu thiết kế mới.

## 2026-11-07 — Remaining Staff Operations: xem tem ly và sửa concurrency Kitchen

- Audit phần còn lại, giữ các luồng DONE; thêm `docs/STAFF_ORDER_REMAINING_OPERATIONS_AUDIT.md`, cập nhật progress và design để phân biệt admission recovery đã test với recovery chung chưa có. Không mở Serving line/Claim/sửa-hủy/merge vì cần schema/policy riêng.
- Mobile: thêm `lib/models/main_kitchen_stickers.dart`, `lib/widgets/serving/main_kitchen_sticker_preview.dart`, adapter `MainOperationsRepository.stickerPreview`; nối từ `MainKitchenTicketCard`, `MainOrdersView`, `MainStaffScreen`. Chỉ Barista/Manager có nút xem; GET mới chỉ đọc, không fallback GET legacy hoặc Demo. Có loading/error/retry, 404/409, kiểm tra ID/sequence/duplicate; hiển thị mã Order/bàn/mang về/từng ly/options/note. Giữ style Theme, Demo và các thao tác tài chính cũ.
- Backend trong repo riêng: `KitchenStickerEndpoints` thêm GET `/api/v1/kitchen/tickets/{id}/sticker-preview`, guard hold/RBAC/tenant/branch; `KitchenEndpoints` khóa generation legacy; `KitchenAdmissionService` không phát `CupStickersPrinted` cho durable admission; `KitchenTableTransferHandler` dùng shared order lock. Không sửa Payment/Bill hoặc schema. PrintedAtUtc legacy là generation, preview không tuyên bố hardware đã in.
- Test thêm `test/main_kitchen_stickers_test.dart`: loading/offline/retry, malformed/duplicate, role/ticket mismatch/409/404 và responsive 360/393/430px. Full Flutter 155 PASS trước 2 case cuối; sticker suite cuối 7 PASS; analyzer cuối 0 issues; formatter 198 files sạch. Không cộng chồng test thành số E2E.
- Backend: Kitchen HTTP/InMemory 20 PASS; operations PostgreSQL/Redis 9 PASS; recovery PostgreSQL/Redis 18 PASS; BuildingBlocks 15 PASS. Broad regression đầu có 460 PASS/1 FAIL/11 SKIP; PaymentConfig fail chạy riêng PASS và full rerun 461 PASS/0 FAIL/0 SKIP (exclude CashPostgres cần runner riêng). Nguyên nhân fail đầu chưa rõ, không sửa Payment.
- Test hạ tầng dùng container tmpfs mới/credentials riêng có preflight guard; ID/image/start/status/restart container cũ không đổi, cleanup duy nhất tài nguyên tạm, không xóa volume. Hardware/Web/thiết bị UI E2E/production rollout NOT RUN. Không deploy, bật recovery vận hành, migration DB thật, commit/push. File/API/tests/rollback/approvals tại Backend `docs/STAFF_ORDER_REMAINING_OPERATIONS_RESULT.md`.

## 2026-11-05 — Tiếp tục Staff Order phi thanh toán theo Phase A–F

- Phạm vi mới: tạm dừng Payment/Cash/QR payment/Refund/Bill Settlement; không
  thực thi T1 Payment của kế hoạch P0 cũ. Báo cáo đầy đủ file/API/BLOCKED:
  [STAFF_ORDER_OPERATIONS_PROGRESS.md](STAFF_ORDER_OPERATIONS_PROGRESS.md).
- BE Ordering: tách OrderDeliveryEndpoints, idempotent whole-order delivery,
  phát OrderDelivered riêng; Kitchen consumer hoàn tất phiếu dù Unpaid/Ready
  event trễ. Giữ legacy Completed, auth/route/body; repeat deliver 409 → 200.
- BE/Mobile: optional expectedSessionId + capability guard khi gọi thêm; không
  âm thầm mở phiên mới từ intent phiên đóng. POS transaction không phụ thuộc có
  key; scope draft tách theo session. Close/create race còn BLOCKED vì scope tài chính.
- Mobile: polling GET 15s riêng foreground/current route, ngừng khi nền/bị che,
  không overlap hoặc mutation retry. Kiểm thử actor batch, transfer contract,
  menu disabled, options/creator UI 360/393/430px; sửa 5 lint braces đang dở.
- Mới: operational_refresh_scope.dart, main_operational_completion_test.dart,
  operational_refresh_scope_test.dart. Sửa main_operations_repository.dart,
  main_order_actor_repository.dart, create_order_screen.dart,
  main_table_detail_screen.dart, main_staff_screen.dart, main_backend_client.dart,
  main_table_action_handler.dart. Giữ source/UI thay đổi có sẵn từ lượt trước.
- Format PASS; flutter analyze 0 issues; full Flutter 146 PASS; API=true login/
  branch 5 PASS. Backend vận hành 214 PASS/0 SKIP; staff display 1 PASS/0 SKIP.
  Tests HTTP/InMemory/mock/test tokens, không nhận là PG/Redis/Web UI E2E.
- Serving theo món/claim/quantity/version, duyệt sửa-hủy/audit, merge và durable
  recovery ghi BLOCKED hoặc MISSING với phương án, không tạo state giả/SQL.
- Kiểm tra diff không có thay đổi Payment service, QR bill/close endpoints hoặc
  Payment handlers trong lượt này; không DB/runtime/credentials/Gradle/deploy,
  migration, seed, commit/push. Mọi phiên/đơn vận hành được giữ nguyên.

## 2026-11-05 — Thiết kế consistency P0, chưa triển khai nghiệp vụ

- Đối chiếu source Backend main; đề xuất state machine riêng cho session,
  fulfillment/order/item, Kitchen, Serving, Bill balance/lifecycle/print, Payment.
- Quy tắc đề xuất: trả trước giữ phiên Open; thêm round cùng bill; close chủ động
  sau fulfillment và settlement; giữ legacy Completed/Web và Counter roles.
- Tách session transaction/lock không schema khỏi durable checkout/fence/allocation,
  audit/outbox/inbox cần duyệt storage/migration. Không coi snapshot GET là lock.
- Bổ sung phân tích payment expiry tự void DineIn, refund/cancel race, service-type,
  remake/deliver và QR cart commit/restore. Mỗi P0 có source/method/API/Web/test.
- File: STAFF_ORDER_P0_STATE_MACHINES.md, STAFF_ORDER_P0_IMPLEMENTATION_PLAN.md;
  cập nhật liên kết trong báo cáo GAP và README.
- Chỉ sửa Markdown. Không code nghiệp vụ, SQL, runtime, database, credentials,
  fixture, commit/push. Không chạy lại test/formatter/analyzer cho thay đổi tài liệu;
  không nhận kết quả kiểm thử cũ là kết quả lượt này. Kiểm tra diff tài liệu trước kết thúc.
- Dừng chờ duyệt policy/T1–T3; T4/T5 storage và mọi triển khai DB cần approval riêng.

## 2026-11-05 — Kiểm tra tiến độ luồng Staff Order và lập kế hoạch GAP

- Chỉ audit source Mobile/Backend main và kế thừa mapping Phase 1, không thực
  hiện lại Phase 1 hoặc tiếp tục code tính năng. Giữ nguyên working tree có sẵn.
- Báo cáo: [STAFF_ORDER_FLOW_GAP_AND_COMPLETION_PLAN.md](STAFF_ORDER_FLOW_GAP_AND_COMPLETION_PLAN.md).
  Có bảng Phase/chức năng/trạng thái/GAP/owner/ưu tiên, nguồn chứng minh,
  API giữ/mở rộng/đề xuất, kế hoạch và các quyết định cần duyệt.
- Phân biệt Cash v1/Bar smoke đã có với chuyển bàn/tên người tạo/UI đang dở;
  bill tổng hợp phiên chưa phải settlement/payment toàn phiên. Ghi nhận P0 về
  đóng phiên khi trả trước, race close/create, delivery Unpaid chưa kết thúc
  Kitchen ticket, Redis không retry và QR/refund chưa sẵn sàng tiền thật.
- Chạy mới: flutter analyze --no-pub exit 1, 5 info lint braces trong hai file
  đang dở; không sửa trong lượt audit. Flutter full unit/widget/HTTP MockClient:
  139 PASS/0 FAIL, API mode=false; không phải E2E hoặc PostgreSQL tests mới.
- Không chạy Backend tests/deploy/API vận hành/database/migration/seed trong
  lượt này. Kết quả BE/PG trước đây được ghi là bằng chứng lịch sử, không test mới.
- Chỉ sửa ba file Markdown: báo cáo mới, README và log này; không sửa code,
  Gradle, dữ liệu, commit/push. Dừng chờ duyệt kế hoạch trước triển khai.

## 2026-11-04 — Hoàn thiện xác nhận tiền mặt Cash v1

- Báo cáo: [CASH_PAYMENT_MAIN_INTEGRATION.md](CASH_PAYMENT_MAIN_INTEGRATION.md).
- BE: khóa chung theo đơn/request, idempotent cash, retry đúng transaction, chặn
  online pending/known receipt; expiry/failure/cancel không ghi đè success. Giữ
  metadata tendered/change trong Description, optional fields trên response/history.
- Mobile: model/repository/dialog/receipt card riêng; cash trong chi tiết đơn,
  preflight mới nhất, nhập tiền, tính tiền thừa và xác nhận thực nhận. Không tự
  retry; lỗi chưa rõ giữ key/body, không thu thêm hoặc tự gán Paid/Closed.
- Trở về Chi tiết bàn sẽ refresh; giữ UI/theme/Demo, QR vẫn khóa. MainOrder thêm
  branchId optional và điều kiện cash; MainBackendClient dịch lỗi nghiệp vụ.
- Files: main_cash_payment.dart, main_cash_payment_repository.dart,
  main_cash_payment_dialog.dart, main_cash_receipt_card.dart, main_payment_history.dart,
  main_order_detail_view.dart, main_order_detail_screen.dart, main_table_detail_screen.dart,
  main_operations.dart, main_backend_client.dart và main_cash_payment_test.dart.
- Formatter/analyze PASS (0 issues); full Flutter 139 PASS. Full BE 448 PASS/11 SKIP,
  sau đó chạy riêng cả 11 PG tests thật: 11 PASS/0 SKIP. DB thật, service/event/JWT
  doubles được phân biệt rõ. Chưa test E2E đa service hay trên thiết bị.
- Build và cập nhật riêng Payment, không đổi credentials/JWT, migration/simulation=false;
  health/Gateway contract GET PASS. Main Payment DB 0 rows/92 cột trước-sau;
  không tạo payment thật. PostgreSQL scratch test mới đã dọn, không dùng DB cũ.
- Không migration/schema/ACL vận hành, Gradle, commit/push. Outbox/QR thật và
  cross-service atomicity chưa được tuyên bố hoàn thành.

## 2026-11-04 — Mở rộng topping thật, giữ UI và nối kết thúc phiên

- Báo cáo: [MENU_TOPPINGS_AND_SESSION_CLOSE.md](MENU_TOPPINGS_AND_SESSION_CLOSE.md).
- Sửa dữ liệu BE local: topping trà 8/cà phê 5/trái cây 3, bỏ cap 2 loại;
  thêm đường/đá còn thiếu, giữ giá/ID cũ. 28 món, 69 nhóm, 290 options;
  3 branch đọc đúng. Preview chạy lại 0 thay đổi. Không migration/schema mới.
- FE giữ UI accordion/thẻ size/topping list và Demo. Badge/mô tả theo dữ liệu BE;
  chặn ID/dependency/max sai ở controller, giữ single bắt buộc. Mỗi loại vẫn 1 phần.
- Nối kết thúc phiên từ Chi tiết bàn khi due=0: xác nhận, quyền Counter, fresh
  session/bill, POST close và xử lý lỗi; không giả lập thu tiền/dọn bàn.
- Files: main_option_selection.dart, main_option_group_section.dart,
  main_operations_repository.dart, main_table_detail_repository.dart,
  main_table_detail_screen.dart, main_session_close_button.dart và tests/docs.
- Formatter/analyze PASS (0 issues); full Flutter 129 PASS. Backend Menu 42 PASS,
  0 skipped (InMemory); API PostgreSQL thật nhận 4 topping, tính đúng 67.000đ,
  đã hủy đơn test, không payment. Chưa cài lên thiết bị (adb devices rỗng).
- Cash/QR mutations chưa bật: Backend cần chống thu trùng xuyên các luồng và test
  PostgreSQL concurrency cô lập; QR cần xác nhận nhận tiền thật.
- Không đổi schema/ACL/Gradle, commit/push. Các thay đổi có sẵn được giữ nguyên.

## 2026-11-04 — Barista local và kiểm tra Cashier → Bar bằng API thật

- Báo cáo: [BARISTA_LIVE_FLOW.md](BARISTA_LIVE_FLOW.md).
- Tạo 3 Barista bằng Identity API, mỗi chi nhánh một tài khoản; xác minh tên,
  role, branch, đăng nhập và đọc queue. Mật khẩu không ghi vào docs/Git.
- Phát hiện/sửa lỗi Npgsql retry + transaction gây POST orders 500 trong BE;
  không đổi schema/endpoint; build và triển khai lại riêng Ordering.
- API thật: tạo đơn tại S10 → pha chế → sẵn sàng → giao món; kiểm tra giá/options,
  gửi lại request không trùng, Cashier không pha, Barista khác branch bị chặn.
- Hủy duy nhất đơn test và đóng phiên bằng API sau khi due=0; giữ lịch sử,
  không ghi thanh toán. 104 test HTTP Backend liên quan PASS, 0 skipped
  (EF InMemory/fake clients); phân biệt với kiểm tra PostgreSQL/Redis thật.
- Mobile chỉ thêm báo cáo/log/index, không sửa UI hoặc code ứng dụng, không
  chạy lại Flutter/analyzer. Chưa kiểm thử UI trên thiết bị hoặc Payment.
- Không migration, SQL deletion, thay quyền, commit/push.

## 2026-11-04 — Khôi phục UI tùy chỉnh món API về thiết kế Mobile ban đầu

- Báo cáo: [MAIN_PRODUCT_UI_PARITY.md](MAIN_PRODUCT_UI_PARITY.md).
- Nguyên nhân: nhánh backendOptions dùng sheet FilterChip chung; adapter chưa
  ánh xạ kind nên không giữ cách trình bày Size/Đường/Đá/Topping như Demo.
- Giữ metadata kind, thêm size kind; tách MainOptionGroupSection và dùng lại thẻ
  Size/accordion/selection row/topping selector/header/footer cũ; ghi chú theo UI cũ.
- Giữ đúng ID/giá/maxSelect/dependency từ BE, khóa option không hợp lệ; giá size
  tính một lần, sửa giỏ giữ nguyên options. Món không có option thì không tạo giả.
- Files: models/order_creation_models.dart; repositories/main_product_catalog_repository.dart;
  widgets/create_order/main_product_options_sheet.dart, main_option_group_section.dart,
  customization_options.dart, topping_selector.dart; test/main_product_options_ui_test.dart,
  main_staff_flow_widget_test.dart và docs.
- Formatter/analyzer PASS (0 issues), full suite Demo Mode 122 PASS; 7 test UI API
  mặc định PASS. Responsive 360/393/430px, dependency/giá/sửa món và food/combo.
  Tests dùng HTTP mock; chưa chạy bản UI mới trên thiết bị trong lượt này.
- Không sửa BE/DB, migration, tạo dữ liệu nghiệp vụ, restart Backend, commit/push.

## 2026-11-04 — Menu 28 món thật và nhập số khách vượt sức chứa gợi ý

- Chi tiết: [MENU_AND_GUEST_COUNT.md](MENU_AND_GUEST_COUNT.md).
- DB thật qua API: 6 danh mục, 28 món (16 đồ uống/8 đồ ăn bánh/4 combo), publish
  3 chi nhánh. SQL READ ONLY: 28 products, 84 branch-products, 58 groups/156 options.
  Cashier cả 3 nơi đọc đủ menu; chạy lại provisioning changed=0, không tạo trùng.
- Combo là product bán theo bộ giá riêng; chưa có cấu trúc tách/trừ nguyên liệu
  product con. Không migration/schema mới, không giả lập nghiệp vụ chưa có.
- GuestCountSelector tách riêng, bấm số để nhập, kiểm tra số nguyên dương; +/-
  vượt seatCount. Ghế chỉ tham khảo; Mock repository bỏ cap theo ghế, API repository
  kiểm tra số dương và giữ gửi số khách qua order note, chưa có field session riêng.
- Adapter catalog lấy icon food/combo từ tags; giữ danh mục/giá/options từ Backend.
- Files: guest_count_selector.dart, create_order_header.dart,
  mock_order_repository.dart, main_operations_repository.dart,
  main_product_catalog_repository.dart; guest_count_input_test.dart,
  menu_food_combo_test.dart, widget_test.dart. Backend thêm fixture/script/docs riêng.
- Formatter/analyzer PASS (0 issues), full suite Demo Mode 118 PASS, 0 FAIL.
  Test widget/API dùng mock; test đọc menu qua Gateway/SQL là thật và đã logout.
  Chưa chạy UI mới trên thiết bị hoặc tạo order/payment thật trong lượt này.
- Không nới quyền, sửa Gradle, migration, xóa dữ liệu, commit/push.

## 2026-11-04 — Thêm Cashier email và hiển thị họ tên thu ngân

- Báo cáo: [CASHIER_TEST_ACCOUNTS.md](CASHIER_TEST_ACCOUNTS.md).
- Tạo 3 Cashier thật bằng API Identity: Nguyễn Thùy Linh (Hồ Con Rùa),
  Trần Minh Anh (Nguyễn Huệ), Lê Hoàng Nam (Phan Xích Long). Người dùng đã chọn
  mật khẩu test đáp ứng policy hiện có; không ghi mật khẩu vào source/docs.
- Đã kiểm tra email login + GET me và 30 bàn/người qua Gateway, đúng tên/role/
  tenant/branch; đổi mật khẩu tạm qua API có sẵn, MustChangePassword=false,
  logout session kiểm tra. Giữ nguyên tài khoản Cashier cũ.
- HomeHeader thêm staffName tùy chọn; MainStaffScreen truyền fullName từ người
  dùng Backend, hiển thị lời chào/tên dài có ellipsis và tooltip; Cá nhân vẫn hiện
  tên/email thật. Không hardcode tên, không bổ sung đăng nhập bằng SĐT trong bước này.
- Files: widgets/home/home_header.dart, screens/main_staff_screen.dart,
  test/main_staff_flow_widget_test.dart và Markdown liên quan.
- Formatter/analyzer PASS (0 issues); full suite với Demo Mode: 113 PASS, 0 FAIL.
  Widget test xác minh tên từ GET me trên Home/Cá nhân ở 360/393/430px bằng mock HTTP;
  kết quả này tách biệt với kiểm tra đăng nhập/floor-plan API thật của 3 tài khoản.
- Không sửa Backend code/schema/ACL, nới policy mật khẩu, tạo order/payment,
  commit/push. Chưa chạy UI mới trên thiết bị trong lượt này.

## 2026-11-04 — Mỗi khu 10 bàn, khu vực riêng theo chi nhánh, card bàn gọn

- Chi tiết: [COMPACT_TABLES_AND_AREA_DATA.md](COMPACT_TABLES_AND_AREA_DATA.md).
- Dữ liệu thật: thêm 54 bàn thành 90 bàn, 10 bàn/khu; giữ ID/QR bàn cũ.
  Nguyễn Huệ đổi Ngoài sân → Ban công; Phan Xích Long đổi Lầu 1 → Phòng máy lạnh,
  Ngoài sân → Sân vườn. Khu vực khác nhau lấy từ DB/API, không hardcode ở Mobile.
- UI tách CompactTableCard/Grid; API card 128px (trước 180px), 3 cột ở 360–430px,
  font lớn tự giảm cột/tăng chiều cao; giữ nút 44px, trạng thái và phân quyền thao tác.
  Áp dụng chung grid gọn cho Demo; giữ tìm kiếm/lọc/chi tiết/Mang về.
- Files: widgets/tables/compact_table_card.dart, compact_table_grid.dart,
  table_card.dart, main_table_map_view.dart, table_area_section.dart;
  test/compact_table_grid_test.dart và tài liệu liên quan.
- Formatter/analyzer PASS (0 issues); full suite Demo Mode 112 PASS, 0 FAIL.
  Test responsive gồm 320/360/393/430px, text scale 1/1.6/2, badge, disabled action,
  width=0 và tìm/mở bàn thứ 10. Test đầu có finder trùng với nội dung ô search;
  đã giới hạn finder trong card và chạy lại thành công.
- API thật đọc lại đủ 90 bàn; SQL READ ONLY sau restart xác minh 9 khu, 90 bàn,
  0 khu sai số lượng, 0 orphan. Chưa chạy UI mới trên thiết bị trong lượt này.
- Không migration, sửa schema/ACL, xóa dữ liệu, tạo order/payment, commit/push.

## 2026-11-04 — Nối lại USB sau khi mất port reverse

- Sau bước menu: thiết bị kết nối lại thành transport 5, reverse list rỗng.
  Gateway/Identity trên Windows vẫn 200; điện thoại connection refused.
  Đã nối lại USB reverse 8081 và xác minh health/API chi nhánh từ điện thoại 200.
  Không restart Backend hoặc thay DB/code trong lần xử lý này.
- Lần tái diễn sau tạo Cashier: thiết bị đổi sang transport 3, reverse list rỗng;
  từ điện thoại connection refused trong khi các GET từ Windows vẫn 200.
  Đã nối lại reverse; health và API chi nhánh từ điện thoại đều 200. Không restart
  Backend, thay tài khoản/DB hoặc sửa code để xử lý sự cố kết nối này.
- Toàn bộ container main đang chạy; health Gateway/Identity và API branch từ
  Windows đều 200. Thiết bị CPH2333 kết nối lại (transport mới), reverse list rỗng;
  curl từ thiết bị tới `127.0.0.1:8081` trả connection refused.
- Đã nối lại `adb -s 506e58f8 reverse tcp:8081 tcp:8081`; GET từ chính điện thoại
  tới Gateway health và danh sách 3 chi nhánh đều HTTP 200.
- Người dùng cần bấm tải lại chi nhánh/đăng nhập; không cần restart Backend.
  Không sửa code/DB/credentials; không chạy lại test vì chỉ khôi phục cổng USB.

## 2026-11-04 — Chi nhánh đăng nhập và dữ liệu khu vực/bàn thật

- Báo cáo: [MAIN_BRANCH_AND_FLOOR_PLAN.md](MAIN_BRANCH_AND_FLOOR_PLAN.md).
- Dropdown lấy branch thật từ API; DTO/repository riêng, loading/rỗng/lỗi/tải lại,
  bắt buộc chọn và kiểm tra quyền/branch active sau login. Revoke session nếu sai.
- Cấu hình tenantCode override được; BrandAdmin mở đúng branch đã chọn khi login.
  Cashier giữ quyền chi nhánh được phân công; không chỉnh JWT/schema/ACL.
- Đã nạp vào PostgreSQL qua API hiện có: 3 chi nhánh, 9 khu vực, 36 bàn.
  Giữ ID chi nhánh Cashier, đổi tên thành Hồ Con Rùa; thêm Nguyễn Huệ và
  Phan Xích Long. Không dùng danh sách bàn/chi nhánh hardcode trong API Mode.
- Files: config/main_backend_config.dart; models/main_branch.dart;
  repositories/main_identity_repository.dart; controllers/main_staff_controller.dart;
  screens/login_screen.dart; widgets/login/login_form_card.dart,
  login_branch_selector.dart; test/main_branch_login_test.dart,
  main_identity_widget_test.dart, main_login_branch_widget_test.dart; docs và README.
- Formatter/analyzer PASS (0 issues); full suite Demo Mode 108 PASS; login widget
  API mặc định 5 PASS. Flutter tests dùng mock HTTP. SQL read-only xác minh
  3 branch/9 area/36 table, 0 orphan; Cashier GET thật đúng branch trả 12 bàn,
  cross-branch trả 403, đã logout. Chưa chạy app mới trên thiết bị trong lượt này.
- Kiểm tra cuối: bổ sung giữ lựa chọn BrandAdmin khi refresh sau đổi branch;
  analyzer 0 issues, 18 test repository/controller/staff flow PASS sau chỉnh này.
- Không migration, xóa dữ liệu, sửa credentials, commit hoặc push.

## 2026-11-04 — Khôi phục kết nối điện thoại tới Gateway

- Gateway `/health/live` và Identity `/health/ready` từ Windows trả 200.
- Điện thoại CPH2333 (`506e58f8`) kết nối USB nhưng `adb reverse --list` rỗng;
  cấu hình app dùng `127.0.0.1:8081` nên chưa có đường tới Gateway máy tính.
- Thiết lập `adb -s 506e58f8 reverse tcp:8081 tcp:8081` bằng adb trong Android SDK
  (adb chưa có trong PATH của phiên PowerShell).
- Xác minh từ chính điện thoại bằng GET `http://127.0.0.1:8081/health/live`:
  HTTP 200, `Healthy`. Chưa thao tác đăng nhập thay người dùng trong lượt này.
- Không sửa code, schema, credentials hoặc restart Backend. Không chạy lại unit
  test/analyzer vì chỉ cấu hình USB port reverse và ghi nhận tài liệu.
- Reverse cần thiết lập lại nếu mất sau khi rút cáp hoặc khởi động lại thiết bị.

## 2026-11-04 — Bật Backend main mặc định

- `lib/config/main_backend_config.dart`: `AICOS_MAIN_API` mặc định `true`;
  Gateway mặc định `http://127.0.0.1:8081`. Vẫn cho override URL bằng
  `AICOS_MAIN_BASE_URL` và bật Demo Mode bằng `AICOS_MAIN_API=false`.
- `lib/services/app_dependencies.dart`: cập nhật mô tả cho chế độ API mặc định.
- Cập nhật README và hướng dẫn chạy trong `MAIN_BACKEND_INTEGRATION.md`,
  `MAIN_BACKEND_SYNC_STATUS.md`: dùng `adb reverse tcp:8081 tcp:8081` rồi
  `flutter run`; tài khoản demo chỉ dùng khi tắt API main.
- Không thay UI, Gradle, Backend hoặc database trong thay đổi này.
- Kiểm tra: formatter PASS; `flutter analyze --no-pub` PASS (0 issues).
  Full suite với `--dart-define=AICOS_MAIN_API=false`: 95 PASS, 0 FAIL.
  `test/main_identity_widget_test.dart` với API main mặc định: 1 PASS, 0 FAIL;
  dùng HTTP MockClient, không phải E2E Backend/device. `git diff --check` PASS.
  Analyzer trong sandbox bị treo; đã dừng và chạy lại ngoài sandbox thành công.

## 2026-11-03 — Rà soát API theo chức năng và sửa sai lệch main

- Báo cáo đầy đủ: [MAIN_API_FUNCTION_REVIEW.md](MAIN_API_FUNCTION_REVIEW.md).
  Đối chiếu catalog/source DTO/handler/role với Mobile theo Tables → Menu → Orders
  → Barista/Serving → Cashier/Payment; phân biệt API giữ nguyên, mở rộng và đề xuất mới.
- Tables: tái sử dụng GET dining-tables/{id}, kiểm tra id/branch và trạng thái mới nhất
  khi refresh Chi tiết bàn/trước gọi thêm món; khóa action khi lỗi, loading hoặc ngừng phục vụ.
- Orders: Backend OrderSummary thêm DeliveredAtUtc; QrBillOrder thêm optional
  CashierId/CustomerId/ReadyAtUtc/DeliveredAtUtc. Mobile không coi Ready đã giao là
  chưa phục vụ; món NoShow/Unfulfillable hiển thị hủy; số tiền còn nợ vẫn từ server.
- Menu: giữ API hiện có vì branch price, category và option/dependency đã đủ.
- Bar: tách MainKitchenTicketCard khỏi MainOrdersView; hiển thị note chứa options
  do Ordering/Kitchen đã cung cấp và thời điểm nhận phiếu; giữ nguyên quyền Barista/Cashier.
- Payment: sửa OrderChecks của BE để cash/online không nhận đơn NoShow/Unfulfillable.
  PaymentResponse thêm optional CreatedByUserId/CashierUserId từ cột sẵn có; Mobile
  hiện thời gian, ID thu ngân, hoàn tiền và nhận muộn. Cash/QR mutation vẫn chưa mở.
- Bổ sung GET /api/v1/payments/orders/{orderId}/settlement (Staff): snapshot chỉ đọc
  đối chiếu Payments với Ordering HTTP contract, phân biệt chờ tiền/chờ đồng bộ/
  pending/cần đối soát/khớp số liệu. AdvisoryOnly=true, không phải permit đóng bàn.
  Mobile nối API, fallback khi Backend cũ 404; lỗi đối soát không làm mất chi tiết
  đơn và không hủy phiên khi gặp 403. Không expire payment hoặc gọi provider trên GET.
- Files Mobile: models/main_operations.dart; repositories/main_operations_repository.dart,
  main_table_detail_repository.dart; screens/main_table_detail_screen.dart,
  table_detail_screen.dart; widgets/serving/main_orders_view.dart,
  main_kitchen_ticket_card.dart; widgets/billing/main_payment_history.dart;
  models/main_settlement.dart; screens/main_order_detail_screen.dart;
  widgets/serving/main_order_detail_view.dart;
  test/main_sync_contract_test.dart, main_staff_flow_widget_test.dart và docs liên quan.
- Files Backend (repository AICOS-BE): OrderContracts.cs, QrOrderEndpoints.cs,
  PaymentSupport.cs, Infrastructure/OrderDirectory.cs; MobileCounterTests.cs,
  PaymentOrderTests.cs, PaymentSettlementTests.cs; Features/Payments/OrderSettlementEndpoints.cs,
  Payments/Program.cs; docs/API_MOBILE_FUNCTION_REVIEW.md, STAFF_MOBILE_SYNC.md
  và BACKEND_API_CATALOG.md. Không có code server trong Mobile.
- Kiểm tra Mobile cuối: formatter PASS; full Flutter suite sau khi bổ sung settlement
  và Kitchen card: 95 PASS, 0 FAIL, 0 SKIP. Các lần trước trong lượt này có full 92 PASS
  và 7 test tập trung PASS. Đã sửa các lint curly_braces phát hiện sau phần settlement;
  analyzer cuối PASS, 0 issues.
- Backend: 17 test tập trung PASS; full 438 PASS trước endpoint mới; 4 settlement
  test ban đầu PASS. Kết quả cuối sau bổ sung refund/voided cases: toàn bộ
  AICOS.Services.IntegrationTests 446 PASS, 0 FAIL, 0 SKIP (gồm 8 settlement cases).
  Build trong dotnet test thành công; 2 warning cũ
  CS0628 WorkforceReviewTests và CS8620 OrderTests vẫn còn.
- Tests dùng HTTP MockClient/widget (Mobile), WebApplicationFactory + EF InMemory,
  fake services/event bus và JWT tự ký test (Backend). Chưa chạy PostgreSQL/Redis
  E2E, race/advisory-lock/provider thật; không lấy mock làm kết quả database thật.
- Không gọi API ghi dữ liệu thật, tạo account/JWT thật, đổi schema/migration/ACL,
  restart container, sửa Gradle, commit hoặc push. Các field mới cần deploy BE
  theo quy trình riêng; chưa thay runtime trong lượt này.

## 2026-11-03 — Mở Mobile chế độ main API trên điện thoại thật

- Theo yêu cầu bật để thử, kiểm tra Docker Engine 29.7.2: stack aicos-main đã
  chạy sẵn; giữ nguyên container, không build/restart/recreate Backend.
- Gateway `/health/live` và `/api/v1/identity/_info` trả 200 khi kiểm tra trực tiếp
  không qua proxy. Identity/Menu/Table/Ordering/Payment/Kitchen readiness đều 200.
  Swagger Ordering đã có `/api/v1/orders/staff/capabilities` trong runtime.
  PowerShell Invoke-WebRequest tới Gateway ban đầu không kết nối, kiểm tra curl
  `--noproxy '*'` thành công; không sửa proxy/firewall/Docker config.
- Điện thoại CPH2333, Android 13, ID 506e58f8 được Flutter phát hiện. adb không
  ở PATH nên dùng Android SDK platform-tools/adb.exe hiện có.
- Bật adb reverse tcp:8081 → tcp:8081; chạy `flutter run -d 506e58f8`
  với `AICOS_MAIN_API=true`, `AICOS_MAIN_BASE_URL=http://127.0.0.1:8081`.
  Build debug APK, cài đặt và khởi chạy thành công. Không sửa Gradle/cấu hình SDK.
- Kiểm tra ảnh màn hình thực tế: đang ở login API, account trống, không có dòng
  credentials demo hoặc branch demo, không có màn hình đỏ/layout assertion.
  Ảnh kiểm tra chỉ ở thư mục temp, không đưa vào repository.
- Truy vấn Identity PostgreSQL bằng transaction READ ONLY: `identity.users` có
  **0 bản ghi**. Chưa có tài khoản main để đăng nhập; không tự tạo account,
  tenant/branch, seed, JWT hoặc dữ liệu nghiệp vụ. NV1024 là tài khoản demo, không
  được coi là tài khoản main. Chưa kiểm thử đăng nhập/E2E trên thiết bị.
- Detach Flutter runner để giữ app trên điện thoại. Không đổi schema/data,
  credentials/ACL, migration hoặc commit/push. Chỉ cập nhật Markdown của Mobile;
  không thay đổi source trong lượt bật app này.

## 2026-11-03 — Đồng bộ main: bàn, menu, order, Kitchen và tách code

- Audit các màn hình/actions Mobile với API/DTO/role và handler main; ghi bảng
  đã/chưa đồng bộ trong `docs/MAIN_BACKEND_SYNC_STATUS.md`. Không khôi phục BE cũ.
- Giữ theme/font/màu/card/bottom navigation; dùng lại `TableDetailScreen`,
  `TableInformationCard`, `TableOrdersSection`, `TableTotalCard`, `CreateOrderScreen`,
  catalog/customization/cart/confirmation/submission widgets. Giữ Demo Mode mặc định.
- Tách DTO main trong `lib/models/main_operations.dart`, controller state
  `main_staff_controller.dart`, option rules `main_option_selection.dart`, request
  identity `order_request_identity.dart`; HTTP body/path/permissions trong các
  `main_*_repository.dart`. Server code chỉ sửa tại repository AICOS-BE.
- Sơ đồ bàn dùng khu vực ID/name động và trạng thái thật; không coi OutOfService
  là Chờ dọn. Session mở phản ánh Có khách cả khi Table projection chưa cập nhật.
  Card Mang về tiếp tục hiện như khu vực trong sơ đồ bàn.
- Menu staff dùng giá theo branch, món tạm hết, categories động và option groups
  Single/Multiple/required/default/max/dependency. Không thêm đường/đá/topping giả.
  Giá/options hiển thị đúng trong giỏ và xác nhận, Backend quyết định giá khi lưu.
- Order adapter: tạo DineIn/Takeaway, list/detail với paging, table/type filters,
  ID người tạo và thời gian; POS + QR cùng session sau khi Table được BE xác minh.
  Dialog chỉ xác nhận Backend đã lưu đơn, không giả định Kitchen đã nhận event.
- Request key ổn định theo payload, giữ cùng nháp RAM theo user/branch/table;
  không đổi key vì đóng/mở dialog/form với payload không đổi. App restart vẫn cần
  kiểm tra order trước khi tạo lại vì chưa có secure persistence.
- Bar: xem queue; Barista/Manager update Brewing/ReadyForPickup sau xác nhận;
  Cashier không được thao tác pha chế. Serving xác nhận giao cả order qua Backend.
- Payment chỉ GET transaction list. Cash/QR/in bill/đóng phiên chưa bật trên Mobile;
  không gọi GET receipt/stickers/payment detail làm smoke vì có side effects.
- Tách thêm UI vào `widgets/serving/main_order_detail_view.dart`,
  `main_order_information_card.dart`, `widgets/billing/main_payment_history.dart`,
  `widgets/notifications/main_notifications_view.dart`; notification dùng lại
  StaffNotificationCard. MainOrderDetailScreen còn 115 dòng điều phối/state.
- Cập nhật `order_draft.dart`/`order_draft_repository.dart` giữ request metadata và
  tên nhận hàng trong RAM. Controller catalog không notify sau dispose khi HTTP về muộn.
- Backend Ordering có helper request replay, advisory transaction/table lock,
  Table HTTP validation, summary fields/filter và GET staff/capabilities. Manual
  close/idle worker chặn unpaid round; close chỉ Counter roles. Không sửa schema/migration.
- Tests mới/liên quan: `main_operations_repository_test.dart`,
  `main_staff_flow_widget_test.dart`, `order_request_identity_test.dart`, Identity tests;
  giữ toàn bộ regression Demo. Backend thêm MobileCounterTests và sửa QrOrderTests.
- Kiểm tra cuối: formatter PASS, **flutter analyze --no-pub: 0 issues**,
  **flutter test --no-pub: 88/88 PASS**, không skip. Responsive 360/393/430px PASS.
  Backend build Ordering PASS (0 errors/0 warnings); nhóm HTTP tests liên quan
  **170 PASS / 0 FAIL / 0 SKIP**, có 2 warning test project từ trước.
- Phân loại: Mobile dùng HTTP MockClient; BE WebApplicationFactory dùng EF InMemory,
  fake clients/Redis và JWT test tự ký. **Chưa PostgreSQL/Redis integration hoặc E2E thiết bị thật.**
- Runtime read-only: Gateway 8081 UNREACHABLE; Docker Linux Engine thiếu named pipe,
  xác minh ngoài sandbox cũng thất bại. Không tự khởi động/recreate container, tạo
  account/JWT/fixtures, chạy migration/seed, ghi PostgreSQL, đổi credentials/ACL,
  sửa Gradle, commit hoặc push. Chưa triển khai source BE mới vào runtime.
- Tài liệu: `MAIN_BACKEND_SYNC_STATUS.md`, README/index/log Mobile;
  `AICOS-BE/docs/STAFF_MOBILE_SYNC.md` và mapping Backend có link tiến độ mới.
  Các blocker: runtime, tài khoản/fixture test được duyệt, real PostgreSQL race,
  event recovery, QR evidence/provider thật, settlement concurrency và các contract
  chuyển/ghép/tách/điều chỉnh/claim theo món còn thiếu.

## 2026-11-03 — Đối chiếu UI và bắt đầu tích hợp Backend main: Identity

- Đã đọc source Identity/Table của AICOS-BE main và các báo cáo kiến trúc,
  catalog API, mapping Mobile. Lập bảng UI/API và thứ tự nối từng module trong
  `docs/MAIN_BACKEND_INTEGRATION.md`; không khôi phục các adapter Backend cũ.
- Thêm config `lib/config/main_backend_config.dart`, DTO `lib/models/main_identity.dart`,
  HTTP client `lib/services/main_backend_client.dart`, repository
  `lib/repositories/main_identity_repository.dart`. Nối login/me/refresh/logout
  đúng contract main, role và tenant/branch thật; token chỉ giữ trong RAM.
- Cập nhật `lib/services/app_dependencies.dart`, `lib/navigation/app_router.dart`,
  `lib/screens/login_screen.dart`, `lib/widgets/login/login_form_card.dart`,
  `lib/widgets/login/login_error_alert.dart`. Mặc định vẫn demo; bật main bằng
  `AICOS_MAIN_API` + `AICOS_MAIN_BASE_URL`, không dùng cờ API cũ.
- Thêm `lib/screens/main_backend_account_screen.dart`: xác minh GET me và logout
  sau login thật; bảo vệ các route chưa tích hợp khỏi dữ liệu/demo mutations.
  Không gán ca hiện tại, tên chi nhánh hoặc quyền StaffSession demo vào tài khoản thật.
- Thêm dependency http, cập nhật `pubspec.yaml`/`pubspec.lock`, README và docs/README.
- Tests mới: `test/main_identity_repository_test.dart`,
  `test/main_identity_widget_test.dart`; HTTP MockClient, không phải PostgreSQL/E2E.
  Bao phủ contract, lỗi/401, refresh đồng thời, refresh bị thu hồi, refresh muộn
  sau logout, role không phù hợp và responsive 360/393/430px.
- Kiểm tra: pub get offline và formatter thành công; analyze không có lỗi.
  Full suite 75/75 PASS trước bổ sung ca refresh bị thu hồi; sau thay đổi cuối,
  chạy lại analyze PASS và toàn bộ Identity unit/widget tests 10/10 PASS.
  Không test bị skip. `git diff --check` PASS.
- Không gọi login thật hoặc tạo tài khoản/JWT/fixture; không sửa BE/database,
  Gradle, Docker, credentials hoặc commit/push. Chưa xác nhận E2E trên stack thật.
  Cần tài khoản main hợp lệ; bước tiếp theo là sơ đồ bàn đọc rồi danh mục món.

## 2026-11-02 — Kiểm tra trước khi dừng container Backend cũ

- Chủ dự án cho tiếp tục bước dừng container BE cũ để nhường chỗ main; chỉ
  stop, giữ container/volume/database làm dự phòng.
- `docker version --format '{{.Server.Version}}'` thất bại: không tìm thấy
  named pipe `dockerDesktopLinuxEngine`. Chưa kết nối được Docker Engine,
  nên chưa liệt kê, xác minh hoặc dừng container nào.
- Dừng tại kiểm tra Engine; cần chủ dự án bật Docker Desktop/Linux Engine rồi
  kiểm tra lại danh sách container. Không suy diễn container/volume đã bị xóa.
- Không chạy `down`, `down -v`, prune, restart hoặc migration; không thay đổi
  database Windows, cấu hình, credentials, code hoặc commit/push.

## 2026-11-02 — Chốt dùng mô hình database của Backend main mới

- Chủ dự án chọn dùng database theo Backend main, không tiếp tục lấy
  `aicos_db.public` cũ làm hợp đồng database cho Backend mới.
- Kiểm tra lại commit `d7ab6b7`: khác báo cáo trên commit main cũ, Compose/init
  hiện dùng database-per-service trong một PostgreSQL Docker pgvector/pg16:
  `aicos_identity`, `aicos_menu`, `aicos_table_reservation`, `aicos_ordering`,
  `aicos_payment`, `aicos_kitchen`, `aicos_workforce`, `aicos_reporting`,
  `aicos_customer`, `aicos_ai` (prefix mặc định POSTGRES_DB=aicos). Mỗi database
  giữ schema riêng của service. Database bootstrap `aicos` là phần hạ tầng,
  không thay thế các database service trong connection string.
- Không diễn giải cấu hình này là một database `aicos` chứa mọi schema. Không
  chuyển connection string về `aicos_db.public` hoặc áp nguyên SQL dump cũ.
- Chưa tạo/chạy database mới, chưa migration hoặc seed. Base Compose có tên
  container/port trùng stack cũ (`aicos-*`, 5432/6379/8080); cần kiểm tra và cô lập
  deployment mới trước khi chạy. Init SQL chạy lần đầu trên volume rỗng; không
  dùng lại/reset volume cũ để chuyển kiến trúc.
- Không sửa code hoặc cấu hình BE trong lượt xác nhận này; giữ nguyên PostgreSQL
  Windows, stack cũ và Mobile demo. Kết nối Mobile main vẫn chưa được triển khai.

## 2026-11-02 — Chọn Backend main mới làm nguồn tích hợp

- Theo repository chủ dự án chỉ định, clone nhánh `main` từ
  `https://github.com/KushinoAkira/AICOS-BE.git` vào
  `D:\ki9\sep490\Sep490\AICOS-BE` mới. Commit kiểm tra sau clone:
  `d7ab6b7cb25634a2fb4635c10ebeb9232db27534`.
- Giữ nguyên `AICOS-BE-backup`, hai stash và các branch dự phòng. Sau khi chủ
  dự án đổi tên thư mục cũ, đã sửa liên kết Git worktree merge thử trỏ tên cũ;
  worktree đó vẫn là bản thử có xung đột, không dùng làm Backend mới.
- Xác minh clone đúng remote/nhánh main và working tree mới sạch. Không mang
  `.env`, credentials, schema hoặc code chưa commit của BE cũ sang bản clone.
- Chưa chạy Backend, Docker, migration/seed hoặc thay đổi database. Chưa audit
  lại schema ở commit main mới này; báo cáo so sánh trước đó dùng commit khác.
- Mobile tiếp tục chạy demo độc lập, chưa kết nối Backend main. Không thay đổi
  code Mobile trong bước clone; không chạy lại Flutter test vì chỉ ghi tài liệu.
  Không commit/push.

## 2026-11-02 — Gỡ kết nối Backend cũ, giữ UI chạy độc lập

- Theo xác nhận của chủ dự án: chỉ gỡ kết nối BE cũ trong Mobile; không dọn
  container/database hoặc sửa repo Backend.
- `lib/services/app_dependencies.dart` dùng các repository demo/mock qua
  interface hiện có; `lib/main.dart` bỏ khôi phục phiên API, vẫn bắt đầu ở login
  và giữ route guard của ứng dụng.
- Xóa config Base URL/cờ API cũ, sáu repository `api_*`, HTTP client,
  token store và widget bootstrap API. Bỏ dependency `http`/
  `flutter_secure_storage`, cập nhật lockfile và plugin registrant tự sinh.
- Điều chỉnh Login, Home, Bàn, Chi tiết bàn, Tạo đơn và controller menu để không
  import transport cũ; giữ `SessionExpiredException` trong model xác thực chung.
  Bộ sinh request ID độc lập tiếp tục dùng cho đơn demo để tránh trùng ID khi
  mở lại màn tạo đơn với repository dùng chung.
- Giữ nguyên các màn hình, thiết kế và luồng demo tại bàn/mang về, order,
  bill/thanh toán, thông báo và profile. Giữ bản sửa login chiều cao không âm
  cùng test responsive có từ trước task.
- Loại bỏ bảy file test HTTP adapter và một test bootstrap theo contract cũ;
  không tính chúng là PASS hoặc SKIP. Thêm `test/offline_repositories_test.dart`
  chặn tạo HTTP client và kiểm tra repository đăng nhập đúng/sai, catalog, bàn
  và staff operations hoạt động không cần Backend.
- Tài liệu: `docs/BACKEND_DETACHMENT.md`, mục lục `docs/README.md` và README gốc.
  Tài liệu API cũ được giữ làm lịch sử. App chưa kết nối BE main và không
  đọc/xóa/refresh token cũ còn lưu trên thiết bị.
- Kiểm tra cuối: formatter 11 file PASS; `flutter pub get --offline` PASS;
  `flutter analyze --no-pub` không có issue; toàn bộ **66/66 test PASS** với
  `flutter test --no-pub --dart-define=AICOS_API_MODE=true
  --dart-define=AICOS_API_BASE_URL=http://127.0.0.1:1 --reporter compact`.
  Cờ API cũ không kích hoạt kết nối; test responsive bao phủ 0/30px chiều cao
  và màn hình 360/393/430px. Kiểm tra tham chiếu transport cũ và Git whitespace PASS.
- Không chạy app trên thiết bị/máy ảo trong task này. Không thay đổi Gradle,
  PostgreSQL, Docker, secrets hoặc Backend; không commit/push.

## 2026-10-28 — Chạy demo trên máy ảo không cần Backend

- Mở Pixel 4a và chạy `flutter run -d emulator-5554 --dart-define=AICOS_API_MODE=false`.
- Demo dùng tài khoản thu ngân `NV1024 / 123456`, các repository demo có sẵn.
- Phát hiện màn đăng nhập tạo `minHeight = -40` khi viewport khởi tạo bằng 0.
  Sửa `lib/screens/login_screen.dart`: chiều cao tối thiểu sau khi trừ padding
  không nhỏ hơn 0; viewport không bị chặn chiều cao dùng minHeight 0.
- Thêm `test/login_layout_test.dart` kiểm tra viewport cao 0/30px, phục hồi
  về màn hình 360/393/430px mà không phát sinh exception.
- Kiểm tra: formatter PASS; `flutter analyze --no-pub` không có issue;
  `flutter test --no-pub test/login_layout_test.dart test/widget_test.dart`
  PASS 32/32. Không thay đổi Backend, database hoặc cấu hình Gradle.
- Bản sửa build/cài thành công trên Pixel 4a; xác minh activity AICOS ở
  foreground và ảnh chụp màn đăng nhập demo hiển thị bình thường, không có
  exception BoxConstraints trong lần chạy lại.

File này ghi lại các thay đổi đã thực hiện trong project. Khi có thay đổi mới,
hãy thêm một mục mới theo ngày và không xóa lịch sử cũ.

## 2026-10-24 — Home đọc hàng đợi Bar từ Kitchen API

- Thêm `ApiStaffOperationsRepository` và nối qua `AppDependencies` để Home API
  Mode đọc `GET /api/v1/kitchen/queue` cùng Table Map thật.
- Ánh xạ mã order, loại phục vụ, món, size, số lượng, trạng thái và thời gian;
  trạng thái `PREPARING` được phân biệt với `PENDING`.
- Thêm loading, lỗi/thử lại và xử lý phiên hết hạn trên Home.
- API Mode ẩn QR, hỗ trợ, payment queue, ready queue và thao tác bàn chưa có
  contract Backend; không hiển thị dữ liệu demo dưới dạng dữ liệu thật.
- Kitchen chưa trả bàn/session nên UI ghi `Phục vụ tại bàn` thay vì tự đoán mã
  bàn; order `TAKEAWAY` ghi `Mang về · Nhận tại quầy`.
- Xác minh Billing hiện chưa đủ để bật an toàn: thiếu query theo session/order,
  in bill, thanh toán và đóng bill. Xác minh Takeaway còn thiếu tên khách, mã
  nhận món và API danh sách.
- Thêm tài liệu `docs/KITCHEN_QUEUE_API_INTEGRATION.md`, cập nhật API gap và
  thêm unit test mapping Kitchen Queue.
- Không thay đổi schema, migration hoặc dữ liệu PostgreSQL.
- `flutter analyze --no-pub`: không có issue; toàn bộ 86/86 Flutter test pass.

## 2026-10-23 — Chi tiết bàn đọc dữ liệu Ordering thật

- Tách `TableDetailRepository` với implementation Demo/API để tái sử dụng đúng
  màn Chi tiết bàn hiện có, không tạo screen trùng.
- API Mode đọc order theo session từ `GET /api/v1/orders/?sessionId=...` và ánh
  xạ món, variant, option, giá, ghi chú cùng trạng thái pha chế.
- Tự refresh chi tiết sau khi quay lại từ Gọi thêm món.
- Thêm loading, lỗi/thử lại và xử lý session hết hạn.
- Ẩn toàn bộ mutation, bill và thanh toán mock trong API Mode; chỉ giữ xem chi
  tiết và Gọi thêm món bằng API thật.
- Không gắn nhãn chưa thanh toán khi chưa đọc Billing API; dùng `Tổng Ordering`
  và thông báo trạng thái Billing đang chờ tích hợp.
- Thêm test mapping session orders sang Table Detail read-only.
- Không thay đổi schema hoặc dữ liệu PostgreSQL.
- `flutter analyze --no-pub`: không có issue; toàn bộ 85/85 Flutter test pass.

## 2026-10-23 — Tạo order tại bàn bằng API thật

- Thêm `ApiOrderRepository`; API Mode mở Table Session rồi tạo order `DINE_IN`
  bằng các endpoint Table và Ordering thật.
- Thêm UUID v4 request ID để giữ idempotency khi người dùng retry cùng request.
- Gửi đúng `variantId` và `optionIds` từ Catalog, kiểm tra `minSelect/maxSelect`
  trước khi gửi.
- Giữ option ID cho Đường/Đá và giới hạn topping API về một lựa chọn đúng với
  contract tập `optionIds` của Backend.
- Xử lý conflict mở phiên bằng refresh và tái sử dụng session đang mở; response
  session được dùng ngay cả khi refresh map tạm lỗi.
- Bật Tạo đơn thật từ bàn Trống trong API Mode; chưa mở Chi tiết order hoặc đơn
  mang về API để tránh trộn dữ liệu mock.
- Ghi rõ số khách hiện chỉ là state UI vì Backend chưa có trường lưu tương ứng.
- Thêm test UUID và integration repository mở phiên → refresh map → tạo order.
- Không thay đổi schema hoặc dữ liệu PostgreSQL.
- `flutter analyze --no-pub`: không có issue; toàn bộ 84/84 Flutter test pass.

## 2026-10-23 — Kết nối Mobile với Catalog API

- Thêm `ProductCatalogRepository` và `ApiProductCatalogRepository` để API Mode
  đọc menu thật từ `GET /api/v1/menu/catalog`.
- Giữ `MockProductRepository` cho Demo Mode qua cùng một abstraction.
- Ánh xạ category, sản phẩm, variant ID, giá, option group và option; quy đổi
  variant rẻ nhất thành giá cơ sở và các size còn lại thành phần chênh lệch.
- Không trộn nhóm Đường/Đá vào topping; giữ metadata option group cho bước nối
  payload Ordering tiếp theo.
- Thêm loading, lỗi, thử lại và xử lý session hết hạn trên màn Tạo đơn.
- Thêm 2 test contract cho mapping Catalog và lỗi API có nội dung từ Backend.
- Không thay đổi schema hoặc dữ liệu PostgreSQL.
- `flutter analyze --no-pub`: không có issue; toàn bộ 82/82 Flutter test pass.

## 2026-10-23 — Kết nối Mobile với Table API

- Tách `TableMapRepository` khỏi các mutation order demo để API Mode không dùng
  nhầm dữ liệu giả cho workflow chưa tích hợp.
- Thêm `ApiTableRepository` đọc `GET /api/v1/tables/map`, ánh xạ ID bàn, ID phiên,
  khu vực, sức chứa và ba trạng thái bàn từ Backend.
- Nối thao tác `Dọn xong` với `POST /api/v1/tables/{tableId}/cleaned` và refresh
  map sau khi Backend xác nhận.
- Thêm loading, lỗi tải, thử lại và xử lý session hết hạn tập trung về Login.
- API Mode ẩn đơn mang về mock và không mở Tạo đơn/Chi tiết order mock; Demo Mode
  giữ nguyên toàn bộ luồng UI hiện tại.
- Không giả số khách khi Backend chưa trả trường này; UI dùng nhãn `Đang phục vụ`.
- Thêm 3 test cho mapping map thật, dọn bàn + refresh và giữ dữ liệu cũ khi API lỗi.
- Không thay đổi schema hoặc dữ liệu PostgreSQL.
- `flutter analyze --no-pub`: không có issue; toàn bộ 80/80 Flutter test pass.

## 2026-10-23 — HTTP client xác thực dùng chung

- Thêm `AuthenticatedApiClient` làm hạ tầng chung cho các repository API tiếp theo.
- Tự gắn Bearer token, refresh trước hạn 30 giây và retry đúng một lần sau `401`.
- Gom request refresh đang chạy để tránh nhiều API đồng thời rotate token lặp.
- Phiên hết hạn/bị từ chối sẽ xóa secure token và trả lỗi session rõ ràng.
- `AppDependencies` dùng chung một `TokenStore` cho Identity và API client, tránh
  mỗi repository giữ một nguồn token khác nhau.
- Thêm tài liệu riêng và 4 test cho Bearer, proactive refresh, retry 401 và token
  hết hạn. Không thay đổi UI hoặc schema database.
- `flutter analyze`: không có issue; toàn bộ 77/77 Flutter test pass.

## 2026-10-23 — Sửa crash khi khởi động API Mode trên máy thật

- Sửa lỗi `Null check operator used on a null value` tại `MaterialApp` khi app
  chuyển từ trạng thái khôi phục session sang router đăng nhập.
- Nguyên nhân là hai `MaterialApp` có cấu hình navigation khác nhau bị Flutter
  tái sử dụng cùng element/state; gán key riêng để vòng đời navigation tách biệt.
- Cho phép inject chế độ API và `AuthenticationRepository` vào `AicosApp` phục
  vụ test, không thay đổi cấu hình production.
- Thêm widget test tái hiện startup API không có session và xác nhận chuyển tới
  Login mà không phát sinh exception.
- Xác nhận trực tiếp trên điện thoại Android thật: màn Login hiển thị bình thường,
  không còn màn lỗi đỏ sau hot restart.
- Build/chạy lại với `AICOS_API_MODE=true` và Backend URL mạng LAN trên thiết bị
  CPH2333 thành công; Login hiển thị chế độ tự chọn chi nhánh, không lộ tài khoản demo.
- `flutter analyze`: không có issue; toàn bộ 73/73 Flutter test pass.

## 2026-10-23 — Tạo tài khoản development cho Identity Backend

- Seed idempotent trực tiếp vào `aicos_db` một tenant `AICOS-DEV`, chi nhánh
  `HCR`, role `MANAGER`/`CASHIER` và hai tài khoản development tương ứng.
- Dữ liệu được ghi trong transaction, tái sử dụng cấu trúc `public` hiện có;
  không tạo migration, không đổi schema và không xóa dữ liệu nghiệp vụ.
- Password được hash theo định dạng ASP.NET Core Identity V3; không lưu mật khẩu
  plaintext trong source code hoặc tài liệu repository.
- Kiểm thử bằng Identity service thật: Cashier/Manager login `200`, `/auth/me`
  trả đúng Cashier tại HCR và logout revoke refresh session trả `204`.
- Không thêm mã Backend hoặc công cụ C# vào repository Flutter Mobile.

## 2026-10-23 — Hoàn thiện vòng đời phiên Identity trên Flutter

- API Mode khôi phục phiên lúc mở app bằng token trong secure storage và
  `GET /api/v1/identity/auth/me`; có màn hình chờ, lỗi kết nối và nút thử lại.
- Tự gọi `POST /api/v1/identity/auth/refresh` khi access token sắp hết hạn hoặc
  `/auth/me` trả 401; refresh token mới được thay thế an toàn trong secure storage.
- Refresh token hết hạn, bị từ chối hoặc tài khoản mất quyền sẽ xóa session cục
  bộ và đưa người dùng về Login, không cho đi thẳng vào màn hình protected.
- Đăng xuất/đổi tài khoản gọi `POST /api/v1/identity/auth/logout` để Backend thu
  hồi refresh token. Nếu mất mạng, ứng dụng vẫn xóa token cục bộ và thông báo rõ.
- Khóa các nút đổi tài khoản/đăng xuất trong lúc xử lý để tránh gửi yêu cầu lặp.
- Bổ sung 5 test repository cho `/auth/me`, refresh chủ động, refresh sau 401,
  token hết hạn và logout revoke token.
- `flutter analyze`: không có issue; toàn bộ 72/72 Flutter test pass.

## 2026-10-23 — Flutter Identity API Mode

- Giữ nguyên Login UI và Demo Mode mặc định; thêm API Mode qua `--dart-define`.
- Tách `AuthenticationRepository` thành implementation demo/API, không để screen
  xử lý HTTP hoặc parse JSON.
- Nối `POST /api/v1/identity/auth/login`, gồm luồng tài khoản thuộc nhiều chi nhánh.
- Lưu access/refresh token và hạn dùng bằng `flutter_secure_storage`; không hiển
  thị tài khoản demo khi chạy API Mode.
- Thêm Internet permission production và chỉ cho HTTP nội bộ ở Android debug;
  không thay đổi Gradle.
- Thêm 3 test cho mapping Cashier, chọn branch và lỗi 401.
- `flutter analyze`: không có issue; toàn bộ 67/67 Flutter test pass.

## 2026-10-23 — Bắt đầu Backend Billing

- Ánh xạ `bills`, `bill_items`, `payments`, `refunds` có sẵn trong `aicos_db.public`;
  không tạo migration hay sửa Flutter UI.
- Thêm Ordering REST contract liệt kê order theo session và API tạo/đọc bill cho
  tại bàn hoặc mang về; tổng tiền luôn lấy từ Backend.
- Dùng `requestId` chống bill trùng và transaction `SERIALIZABLE` cho thao tác ghi.
- 4 test foundation và PostgreSQL HTTP create → retry → read đạt; dữ liệu bill/order
  thử nghiệm được cleanup. Chưa giả lập thanh toán/in thành công vì schema thiếu
  actor audit và trạng thái in độc lập; thay đổi DB phải trình SQL trước.
- Đã tạo bản xem trước `AICOS-BE/docs/PENDING_PAYMENT_AUDIT_MIGRATION.sql`; chưa
  chạy SQL, chưa apply migration và chưa thay đổi dữ liệu thật.
- Toàn Backend hiện đạt 59/59 test: 6 BuildingBlocks và 53 smoke/integration.

## 2026-10-23 — Hoàn thành Backend Preparation

- Thêm hàng đợi pha chế theo branch và state machine `PENDING → PREPARING → READY`.
- Cashier/Waiter chỉ xem; Manager/SystemAdmin mới được đổi trạng thái do database
  và role hiện chưa có Barista. Backend không giả lập Bar đã duyệt.
- Tái sử dụng `orders`, `order_items`, `order_item_events`; không tạo migration.
- Thêm transaction `SERIALIZABLE` chống hai thiết bị cập nhật cùng item; conflict
  không làm mất event hoặc ghi sai trạng thái.
- Thêm 4 unit/HTTP test và 1 PostgreSQL integration test cho queue, branch scope,
  state machine, actor event và cleanup dữ liệu.
- PostgreSQL thật đạt queue → `PREPARING` → `READY`; không còn dữ liệu test sau chạy.
- Toàn Backend đạt 54/54 test: 6 BuildingBlocks và 48 smoke/integration.

## 2026-10-23 — Bắt đầu Backend Ordering

- Audit `orders`, `order_items`, `order_item_options`, `order_item_events` trong
  `aicos_db.public`; cả bốn bảng hiện có 0 row.
- Xác nhận Staff Mobile chỉ dùng `DINE_IN` và `TAKEAWAY`, không triển khai giao hàng.
- Bổ sung Table session read contract để Ordering kiểm tra phiên qua REST thay vì
  đọc chéo bảng của Table service.
- Test contract Table liên quan đạt 5/5; không tạo migration và không sửa UI Mobile.
- Đã ánh xạ bước đầu bốn entity Ordering và quan hệ `NO ACTION` trong Backend;
  build toàn solution 16 project đạt 0 warning/error.
- Đã thêm API Create/Add Order và GET Tracking; chỉ hỗ trợ tại bàn/mang về, tính
  giá phía Backend, chống request trùng và lưu người gọi món qua item event.
- Ordering HTTP PostgreSQL integration đạt create → retry idempotent → tracking;
  actor và tổng tiền đúng, dữ liệu test cleanup về 0.
- Toàn Backend đạt 49/49 test; cross-service E2E được dành cho Phase 6.

## 2026-10-23 — Backend Catalog read API

### Đã thực hiện

- Tiếp tục Phase 3 master plan tại `AICOS-BE`; không tạo UI Mobile mới.
- Ánh xạ sáu bảng Catalog trong `aicos_db.public`, không tạo migration.
- Thêm API menu theo branch JWT, category và tìm kiếm; response gồm products,
  variants, option groups và options đang active/available.
- Tách Domain, Persistence, Contracts, Query Service và Endpoints theo service boundary.

### Kiểm tra

- Build Backend: 16 project, 0 warning/error.
- PostgreSQL HTTP integration với branch/category/search thành công.
- Sau cleanup, sáu bảng Catalog cùng tenant/branch test đều có 0 row.
- Không thay đổi source Flutter ngoài nhật ký này.

## 2026-10-23 — Backend Table map và session lifecycle

### Đã thực hiện

- Tiếp tục Phase 3 master plan trong repository `AICOS-BE`; không tạo UI Mobile mới.
- Ánh xạ `table_areas`, `cafe_tables`, `table_sessions`, `table_session_tables`
  hiện có trong `aicos_db.public`; không tạo migration.
- Thêm API lấy sơ đồ theo branch JWT, mở phiên bàn, đóng phiên và xác nhận dọn xong.
- Áp dụng state machine `AVAILABLE → OCCUPIED → CLEANING → AVAILABLE` và transaction
  `SERIALIZABLE` cho thao tác thay đổi trạng thái.
- Không giả lập số khách/người mở phiên vì schema hiện chưa có hai trường này.

### File Backend liên quan

- `src/Services/TableReservation/AICOS.TableReservation.Api/Domain/TableModels.cs`
- `src/Services/TableReservation/AICOS.TableReservation.Api/Features/TableOperations/`
- `src/Services/TableReservation/AICOS.TableReservation.Api/Persistence/`
- `src/Services/TableReservation/AICOS.TableReservation.Api/Program.cs`
- `tests/AICOS.Services.SmokeTests/TableOperationsServiceTests.cs`
- `tests/AICOS.Services.SmokeTests/PostgresTableOperationsIntegrationTests.cs`
- Các tài liệu Markdown Backend liên quan.

### Kiểm tra

- Build Backend: 16 project, 0 warning/error.
- Smoke tests tại thời điểm triển khai: 37/37 pass.
- PostgreSQL HTTP integration: map (`200`) → mở phiên (`201`) → đóng phiên (`200`)
  → dọn xong (`200`).
- Sau cleanup, `tenants`, `branches`, `table_areas`, `cafe_tables`,
  `table_sessions`, `table_session_tables` đều có 0 row như trước test.
- Không thay đổi source Flutter ngoài nhật ký này.

## 2026-10-23 — Backend Identity staff provisioning

### Đã thực hiện

- Tiếp tục Phase 3 của master plan tại repository `AICOS-BE`; không tạo UI Mobile mới.
- Thêm API Management để tạo tài khoản nhân viên, membership và assignment thật
  trong `aicos_db.public`.
- Giới hạn Manager theo branch, chỉ SystemAdmin được tạo Manager; không mở đăng
  ký công khai và không hardcode credential.
- Không tạo migration vì sáu bảng Identity cần dùng đã tồn tại.

### File Backend liên quan

- `Features/StaffProvisioning/StaffProvisioningContracts.cs`
- `Features/StaffProvisioning/StaffProvisioningService.cs`
- `Features/StaffProvisioning/StaffProvisioningEndpoints.cs`
- `Program.cs`
- `tests/AICOS.Services.SmokeTests/AuthenticationServiceTests.cs`
- `tests/AICOS.Services.SmokeTests/PostgresStaffProvisioningIntegrationTests.cs`
- Các tài liệu Markdown API/workflow/status/changelog/TODO.

### Kiểm tra

- Build Backend: 16 project, 0 warning/error.
- Smoke tests: 31/31 pass.
- PostgreSQL HTTP integration: Manager login → tạo Cashier (`201`) → email trùng
  (`409`) → Cashier login thành công.
- Sau cleanup, `tenants`, `branches`, `users`, `roles`, `tenant_users`,
  `staff_assignments`, `refresh_sessions` đều có 0 row như trước test.
- Không thay đổi source Flutter ngoài nhật ký này.

## 2026-10-23 — Apply Identity migration vào `aicos_db`

### Đã thực hiện

- Sau khi người dùng duyệt SQL, apply baseline public và refresh session vào
  database chính thức.
- Giữ nguyên 35 bảng gốc; thêm EF history và `refresh_sessions`.
- Xác minh hai migration đã applied, không còn pending.

### Kiểm tra

- `aicos_db`: 37 bảng, trong đó 35 bảng gốc.
- EF history: 2 migration.
- `refresh_sessions`: 3/3 FK `NO ACTION`, 5 index, 0 bản ghi ban đầu.
- Sáu bảng Identity gốc vẫn có 0 bản ghi như trước migration.
- HTTP integration trên `aicos_db`: login 200, me 200, refresh 200, logout 204.
- Dữ liệu test dùng ID ngẫu nhiên đã cleanup; 7 bảng Identity/refresh
  trở về 0 bản ghi.

## 2026-10-23 — Map Backend trực tiếp vào `aicos_db.public`

### Đã thực hiện

- Xác nhận `aicos_db` là database chính thức, có 35 bảng trong `public`.
- Chuyển Identity DbContext sang dùng trực tiếp sáu bảng có sẵn; không
  tạo bảng trùng trong schema `identity`.
- Hai migration cũ chưa apply đã được thay bằng baseline không DDL và
  migration chỉ thêm `public.refresh_sessions`.
- Sinh SQL chờ duyệt; chưa apply vào database chính thức.

### File liên quan

- Backend `IdentityOrganizationService.cs`
- Backend `Domain/IdentityModels.cs`
- Backend `Persistence/IdentityOrganizationDbContext.cs`
- Backend `Persistence/IdentityModelConfiguration.cs`
- Backend `Persistence/Migrations/20261023040204_BaselineExistingIdentityTables.cs`
- Backend `Persistence/Migrations/20261023040310_AddRefreshSessions.cs`
- Backend `docs/PENDING_IDENTITY_PUBLIC_MIGRATION.sql`
- Backend `docs/DATABASE_ANALYSIS.md`, `MICROSERVICES_ARCHITECTURE.md`,
  `API_INTEGRATION.md`, `FEATURES_STATUS.md`, `CHANGELOG.md`, `TODO.md`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- Connection read-only: `aicos_db@localhost:5432`, 35 bảng `public`.
- SQL review: không create/alter/drop sáu bảng gốc; không delete/truncate.
- Migration test trên bản sao schema-only: đạt; database tạm đã xóa.
- Backend build: 16 project, 0 warning, 0 error.
- Backend tests: 32/32 đạt.
- `aicos_db` chính thức chưa bị thay đổi.

## 2026-10-23 — Refresh session Identity Backend

### Đã thực hiện

- Bổ sung refresh-token rotation, revoke/logout idempotent và `/auth/me`.
- Raw refresh token không lưu database; chỉ lưu SHA-256 hash.
- Bổ sung concurrency token và migration `AddRefreshSessions` có 3 FK
  `NO ACTION`.
- Review SQL và apply thử hai migration trên PostgreSQL tạm; không apply
  vào `aicos_db`.

### File liên quan

- Backend `Domain/IdentityModels.cs`
- Backend `Features/Authentication/AuthenticationService.cs`
- Backend `Features/Authentication/SessionService.cs`
- Backend `Features/Authentication/RefreshTokenFactory.cs`
- Backend `Features/Authentication/AuthenticationEndpoints.cs`
- Backend `Persistence/IdentityModelConfiguration.cs`
- Backend `Persistence/Migrations/20261023034706_AddRefreshSessions.cs`
- Backend `tests/AICOS.Services.SmokeTests/AuthenticationServiceTests.cs`
- Backend `docs/API_DOCUMENTATION.md`, `BUSINESS_WORKFLOWS.md`,
  `DATABASE_ANALYSIS.md`, `FEATURES_STATUS.md`, `CHANGELOG.md`, `TODO.md`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- Backend build: 16 project, 0 warning, 0 error.
- Backend tests: 32/32 đạt.
- Migration test DB: 8 table trong schema `identity` gồm history, 2 migration
  recorded, 3/3 FK của refresh session là `NO ACTION`.
- `aicos_db` thật không thay đổi.

## 2026-10-23 — Harden migration Identity Backend

### Đã thực hiện

- Backup `aicos_db` bằng custom-format và schema-only trước thay đổi.
- Regenerate migration Identity pending sau khi sửa FK `NO ACTION`, branch mặc
  định `INACTIVE` và quy tắc chuẩn hóa email.
- Review SQL idempotent và test migration trên database PostgreSQL tạm.
- Không apply migration vào `aicos_db`; database thật không thay đổi.

### File liên quan

- Backend `Domain/IdentityModels.cs`
- Backend `Persistence/IdentityModelConfiguration.cs`
- Backend `Persistence/Migrations/20261023032947_InitialIdentitySchema.cs`
- Backend `tests/AICOS.Services.SmokeTests/AuthenticationServiceTests.cs`
- Backend `docs/DATABASE_ANALYSIS.md`, `CHANGELOG.md`, `FEATURES_STATUS.md`, `TODO.md`
- `docs/BACKEND_MIGRATION_AUDIT.md`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- Backend build: 16 project, 0 warning, 0 error.
- Backend tests: 27/27 đạt.
- Migration test DB: 6/6 FK `NO ACTION`, check/default/history đầy đủ.
- `aicos_db`: 35 bảng, chỉ schema `public`, 0 bảng lịch sử EF.

## 2026-10-23 — Đối chiếu lịch sử migration Backend

### Đã thực hiện

- Kiểm tra mọi schema và xác nhận `aicos_db` không có bảng
  `__EFMigrationsHistory`.
- Chạy `dotnet ef migrations list` với database thực tế; migration duy nhất
  `20261022161359_InitialIdentitySchema` đang `Pending`.
- Đối chiếu 33 cột, PK, FK, unique và index của sáu bảng Identity giữa
  schema `public` và migration `identity`.
- Xác định migration trùng chức năng nhưng không tương đương cấu trúc;
  vì vậy không xóa, không sửa và không apply trong lần audit này.
- Lập danh sách migration cần giữ, migration có thể regenerate và các
  điều kiện backup/review bắt buộc trước thay đổi.

### File liên quan

- `docs/BACKEND_MIGRATION_AUDIT.md`
- `docs/README.md`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- `dotnet ef migrations list`: 1 migration pending, 0 migration applied.
- PostgreSQL metadata: 35 bảng, 208 cột; không có lịch sử EF.
- Database và migration Backend không bị thay đổi.
- `flutter analyze`: không có lỗi.
- Toàn bộ test suite: 64/64 đạt.

## 2026-10-23 — Audit toàn bộ PostgreSQL và migration

### Đã thực hiện

- Audit read-only toàn bộ 35 bảng/208 cột trong `aicos_db`.
- Kiểm tra 35 PK, 50 FK, 16 unique constraint/index và trạng thái validation.
- Xác nhận tất cả bảng đều rỗng nên chưa có duplicate, orphan hoặc quan hệ cần
  remap ID.
- Xác nhận runtime khớp `Database.sql` và chưa có bảng/cột ngoài thiết kế.
- Phát hiện 41 FK chưa có index hỗ trợ và toàn database chưa có check constraint.
- Đối chiếu migration Identity, phát hiện trùng chức năng với bảng `public` và
  khác biệt về timezone, nullability, default branch, email uniqueness, cascade.
- Lập phương án backup, service-owned migration và cutover an toàn.
- Không tạo/apply migration, không xóa/gộp bảng và không thay đổi dữ liệu.

### File liên quan

- `docs/DATABASE_ANALYSIS.md`
- `docs/SYSTEM_AUDIT.md`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- Mọi truy vấn audit chạy read-only; 35/35 bảng có PK, 50/50 FK validated.
- `git diff --check`: đạt.

## 2026-10-23 — Xác minh PostgreSQL cho Backend

### Đã thực hiện

- Kết nối read-only thành công tới PostgreSQL 18.4, database `aicos_db`.
- Xác nhận database có 35 bảng trong schema `public`, chưa có schema `identity`.
- Xác nhận sáu bảng Identity đang trống; chưa chạy migration hay sửa dữ liệu.
- Không lưu password Database vào source Mobile hoặc Backend.
- Sửa tài liệu audit từ số đếm 31 chưa chính xác thành 35 bảng thực tế.

### File liên quan

- `docs/DATABASE_ANALYSIS.md`
- `docs/SYSTEM_AUDIT.md`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- `SELECT current_database(), current_user, version()`: kết nối đạt.
- Truy vấn metadata và row count: đạt, chỉ đọc.

## 2026-10-22 — Repository boundary cho Bàn và Dashboard

### Đã thực hiện

- Thêm contract `TableRepository` cho dữ liệu và mutation phiên bàn.
- Thêm contract `StaffOperationsRepository` cho dữ liệu vận hành Home/Sơ đồ bàn.
- Cho phép inject repository vào `HomeScreen`, `TableScreen` và
  `TableDetailController`; mặc định vẫn dùng demo singleton.
- Loại truy cập trực tiếp `DemoTableRepository` khỏi Home và chuyển lookup bàn
  qua facade vận hành.
- Chuyển `TableSummary` sang phụ thuộc abstraction, giữ nguyên UI/mock state.
- Chưa gọi API và không giả lập Backend, Bar hoặc thanh toán thành công.

### File liên quan

- `lib/repositories/table_repository.dart`
- `lib/repositories/staff_operations_repository.dart`
- `lib/repositories/demo_staff_operations_repository.dart`
- `lib/models/demo_table_repository.dart`
- `lib/screens/home_screen.dart`
- `lib/screens/table_screen.dart`
- `lib/controllers/table_detail_controller.dart`
- `lib/widgets/tables/table_summary.dart`
- `test/staff_operations_repository_test.dart`
- `test/table_detail_controller_test.dart`
- `docs/SHARED_OPERATIONS_DATA_IMPLEMENTATION.md`
- `docs/SOURCE_AUDIT_AND_ROADMAP.md`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- `dart format lib test`: đạt.
- `flutter analyze`: không có lỗi.
- Toàn bộ test suite: 64/64 đạt.

## 2026-10-22 — Router và auth guard tập trung

### Đã thực hiện

- Gom route chính và tên route vào `AppRouter`/`AppRoutes`.
- Chặn năm màn Staff khi chưa có mock session và chuyển về Login.
- Thêm fallback an toàn cho route không tồn tại.
- Bổ sung `hasActiveSession` trong session repository.
- Chỉnh test để mọi màn protected phải khởi tạo WAITER/CASHIER session rõ ràng.
- Không giả lập token storage, refresh token hoặc token expiration khi Backend
  Identity chưa có API.

### File liên quan

- `lib/navigation/app_router.dart`
- `lib/repositories/demo_session_repository.dart`
- `lib/main.dart`
- `test/widget_test.dart`
- `docs/LOGIN_IMPLEMENTATION.md`
- `docs/SOURCE_AUDIT_AND_ROADMAP.md`
- `docs/SYSTEM_AUDIT.md`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- `dart format lib test`: đạt.
- `flutter analyze`: không có lỗi.
- Widget test: 31/31 đạt.
- Toàn bộ test suite: 63/63 đạt.

## 2026-10-22 — Refactor clean code màn Chi tiết bàn

### Đã thực hiện

- Thêm `TableDetailController` để tập trung permission và mutation mock của bàn,
  order-change, bill/payment.
- Screen không còn gọi trực tiếp nhiều singleton repository cho từng thao tác.
- Tách AppBar/menu bàn và danh sách lượt gọi món thành widget riêng.
- Controller lắng nghe dữ liệu bàn/yêu cầu sửa-hủy và tự cập nhật screen.
- Giảm `table_detail_screen.dart` từ 740 xuống 556 dòng, giữ nguyên UI và rule.

### File liên quan

- `lib/controllers/table_detail_controller.dart`
- `lib/screens/table_detail_screen.dart`
- `lib/widgets/table_detail/table_detail_app_bar.dart`
- `lib/widgets/table_detail/table_orders_section.dart`
- `test/table_detail_controller_test.dart`
- `docs/TABLE_DETAIL_IMPLEMENTATION.md`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- `dart format lib test`: đạt.
- `flutter analyze`: không có lỗi.
- Test controller/UI liên quan: 32/32 đạt.
- Toàn bộ test suite: 63/63 đạt.

## 2026-10-22 — Refactor clean code màn Sơ đồ bàn

### Đã thực hiện

- Giữ `TableScreen` làm coordinator cho state, lọc dữ liệu và điều hướng.
- Tách header, summary, grid khu vực, khu vực mang về và empty state thành widget
  riêng trong `lib/widgets/tables/`.
- Giảm `table_screen.dart` từ 694 xuống 327 dòng.
- Không thay đổi UI, mock state, nghiệp vụ hoặc navigation hiện có.

### File liên quan

- `lib/screens/table_screen.dart`
- `lib/widgets/tables/table_screen_header.dart`
- `lib/widgets/tables/table_summary.dart`
- `lib/widgets/tables/table_area_section.dart`
- `lib/widgets/tables/table_empty_state.dart`
- `lib/widgets/tables/takeaway_sections.dart`
- `docs/TABLE_MANAGEMENT_IMPLEMENTATION.md`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- `dart format lib test`: đạt.
- `flutter analyze`: không có lỗi.
- `flutter test --no-pub`: 59/59 đạt.

## 2026-10-22 — Audit hệ thống và trạng thái vận hành bàn

### Đã thực hiện

- Audit Flutter Mobile, Backend microservices skeleton và `Database.sql` thực tế.
- Xác nhận Mobile Mock Only và Backend chưa có endpoint nghiệp vụ ngoài `_info`.
- Phân tích API gap, service ownership và độ phù hợp của schema SQL.
- Tách trạng thái vật lý của bàn khỏi trạng thái vận hành dẫn xuất.
- Thêm badge/filter Chờ Bar, Đang pha, Chờ phục vụ, Chờ thanh toán, Đã thanh toán và Có yêu cầu sửa/hủy.
- Giữ nguyên luồng bàn, order, bill và mang về; không sửa Backend/Database/Gradle.

### File liên quan

- `lib/models/table_model.dart`
- `lib/repositories/demo_staff_operations_repository.dart`
- `lib/screens/table_screen.dart`
- `lib/widgets/tables/table_card.dart`
- `lib/widgets/tables/table_filters.dart`
- `test/staff_operations_repository_test.dart`
- `test/widget_test.dart`
- `docs/SYSTEM_AUDIT.md`
- `docs/DATABASE_ANALYSIS.md`
- `docs/BACKEND_API_GAP.md`
- `docs/TABLE_OPERATIONAL_STATUS_IMPLEMENTATION.md`
- `docs/README.md`

### Kiểm tra

- `dart format lib test`: đạt.
- `flutter analyze`: không có lỗi.
- Test liên quan: 33/33 đạt.
- Toàn bộ test suite: 59/59 đạt.

## 2026-10-22 — Đồng bộ dữ liệu Home – Bàn – Đơn hàng

### Đã thực hiện

- Thêm facade repository cho dữ liệu vận hành Dashboard.
- Chuyển QR order và yêu cầu hỗ trợ khỏi state cục bộ của Home; giữ trạng thái
  tiếp nhận khi đổi màn hình.
- Tính metric Home, order Bar, món sẵn sàng, bill chờ và badge thông báo từ các
  repository dùng chung.
- Loại dữ liệu Bar hardcode theo vài bàn; danh sách được suy ra từ order thật.
- Giới hạn preview Bar còn 2 card và thêm danh sách `Xem tất cả` cuộn độc lập.
- Bổ sung `Chờ Bar`, `Đang pha chế` vào màn Đơn hàng để order mới tạo xuất hiện.
- Nối quick action tới bàn Trống, bàn Có khách, món Sẵn sàng và bill chờ thanh toán.
- Thêm test repository và widget test đồng bộ chéo màn hình.

### File liên quan

- `lib/models/home_dashboard_data.dart`
- `lib/repositories/demo_staff_operations_repository.dart`
- `lib/repositories/demo_serving_repository.dart`
- `lib/screens/home_screen.dart`
- `lib/screens/table_screen.dart`
- `lib/screens/orders_screen.dart`
- `lib/widgets/home/`
- `lib/widgets/serving/`
- `test/staff_operations_repository_test.dart`
- `test/widget_test.dart`
- `docs/SHARED_OPERATIONS_DATA_IMPLEMENTATION.md`
- `docs/HOME_DASHBOARD_IMPLEMENTATION.md`
- `docs/ORDER_TRACKING_SERVING_IMPLEMENTATION.md`
- `docs/SOURCE_AUDIT_AND_ROADMAP.md`
- `docs/README.md`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- Formatter: thành công.
- `flutter analyze`: không có lỗi.
- Unit test facade repository: 2/2 pass.
- Widget test: 28/28 pass.
- Toàn bộ test project: 56/56 pass.
- Không chạy máy ảo theo yêu cầu; người dùng kiểm tra ứng dụng trên máy thật.

## 2026-10-22 — Cá nhân và Ca làm việc

### Đã thực hiện

- Thêm route và màn Cá nhân, hoàn thiện destination cuối của Bottom Navigation.
- Hiển thị danh tính nhân viên, vai trò, chi nhánh và quyền từ session hiện tại.
- Mô hình hóa ca Sáng/Chiều/Tối; tính thời gian đã làm, còn lại và tiến độ theo
  thời gian thực thay vì hardcode số giờ.
- Thêm xác nhận đổi tài khoản/đăng xuất, xóa session local và quay về Đăng nhập.
- Nối icon Cá nhân và Thông báo trên Home tới màn hình thật.
- Sửa responsive màn Đăng nhập 360px được phát hiện từ luồng đăng xuất: tiêu đề,
  tùy chọn, nội dung nút và footer không còn overflow ngang.

### File liên quan

- `lib/main.dart`
- `lib/models/staff_session.dart`
- `lib/models/demo_credentials.dart`
- `lib/screens/login_screen.dart`
- `lib/screens/profile_screen.dart`
- `lib/screens/home_screen.dart`
- `lib/screens/table_screen.dart`
- `lib/screens/orders_screen.dart`
- `lib/screens/notifications_screen.dart`
- `lib/widgets/app_bottom_navigation.dart`
- `lib/widgets/home/home_header.dart`
- `lib/widgets/login/`
- `lib/widgets/profile/`
- `test/widget_test.dart`
- `docs/PROFILE_SHIFT_IMPLEMENTATION.md`
- `docs/README.md`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- Formatter: thành công.
- `flutter analyze`: không có lỗi.
- Widget test: 25/25 pass, gồm responsive Cá nhân và luồng đăng xuất.
- Toàn bộ test project: 51/51 pass, gồm unit test ca qua mốc ngày mới.
- Không chạy máy ảo theo yêu cầu; người dùng kiểm tra ứng dụng trên máy thật.

## 2026-10-22 — Khu vực Mang về trên Sơ đồ bàn

### Đã thực hiện

- Hiển thị `Mang về (nhận tại quầy)` ngay đầu Sơ đồ bàn như một khu vực riêng,
  không còn phụ thuộc vào việc cuộn tới chip lọc mới tìm thấy.
- Bổ sung hai card cùng lưới, kích thước và phong cách với card bàn: một card
  theo dõi danh sách/mã nhận món và một card tạo đơn mới.
- Card danh sách hiển thị số đơn đang hoạt động và số đơn Bar đã hoàn thành.
- Giữ nguyên chip lọc Mang về, danh sách chi tiết và toàn bộ luồng tạo đơn cũ.
- Dùng vùng nội dung co giãn để card không overflow khi font hiển thị thay đổi.

### File liên quan

- `lib/screens/table_screen.dart`
- `lib/widgets/tables/takeaway_area_card.dart`
- `test/widget_test.dart`
- `docs/TAKEAWAY_ORDER_IMPLEMENTATION.md`
- `docs/TABLE_MANAGEMENT_IMPLEMENTATION.md`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- `dart format lib test`: thành công.
- `flutter analyze`: không có lỗi.
- Widget test màn hình Sơ đồ bàn: 23/23 pass.
- Toàn bộ test project: 47/47 pass.
- Responsive card Mang về: pass tại 360px, 393px và 430px; không có overflow.
- Không chạy máy ảo theo yêu cầu; người dùng kiểm tra ứng dụng trên máy thật.

## 2026-10-22 — Tạo đơn mang về nhận tại quầy

### Đã thực hiện

- Bổ sung nút tạo đơn và FAB trong tab Mang về của Sơ đồ bàn.
- Dùng lại menu, tùy chỉnh món, giỏ hàng và xác nhận gửi Bar hiện có.
- Thêm chế độ Create Order không phụ thuộc bàn, số khách hoặc phiên bàn.
- Thu thập tên khách tùy chọn; không thu thập địa chỉ hay thông tin giao hàng.
- Sinh mock mã order `MV-*`, mã nhận `A*` và thêm đơn mới ngay vào danh sách.
- Lưu draft mang về riêng, không trộn draft của các bàn.
- Cập nhật yêu cầu API POST takeaway với `TAKEAWAY_COUNTER_PICKUP`.

### File liên quan

- `lib/models/takeaway_order.dart`
- `lib/repositories/demo_takeaway_order_repository.dart`
- `lib/screens/table_screen.dart`
- `lib/screens/create_order_screen.dart`
- `lib/widgets/create_order/`
- `test/takeaway_order_repository_test.dart`
- `test/widget_test.dart`
- `docs/TAKEAWAY_ORDER_IMPLEMENTATION.md`
- `docs/TABLE_MANAGEMENT_IMPLEMENTATION.md`
- `docs/BACKEND_API_REQUIREMENTS.md`
- `docs/SOURCE_AUDIT_AND_ROADMAP.md`
- `docs/README.md`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- Formatter: thành công.
- `flutter analyze`: không có lỗi.
- Toàn bộ test project: 44/44 pass, gồm unit test repository và widget test trọn
  luồng tạo đơn mang về nhận tại quầy.
- Không chạy máy ảo theo yêu cầu; người dùng kiểm tra ứng dụng trên máy thật.

## 2026-10-22 — Sửa và hủy order theo trạng thái Bar

### Đã thực hiện

- Thay thao tác pending dạng chuỗi bằng repository và model request có cấu trúc.
- Sửa số lượng/ghi chú, hủy món và hủy toàn order trực tiếp khi chưa gửi Bar.
- Tính lại số món, tổng order và tổng bàn sau direct mutation; giữ order hủy để audit.
- Sau khi gửi Bar chỉ tạo yêu cầu chờ Bar hoặc Bar/Quản lý duyệt, không tự thay đổi
  order hay bill.
- Khóa order đã thanh toán/đóng bill/đã hủy và chống gửi request trùng.
- Bổ sung bottom sheet chi tiết order cùng lịch sử người thao tác, thời gian và lý do.
- Sửa dropdown chọn món để không overflow ở màn hình Android nhỏ.

### File liên quan

- `lib/models/order_change_request.dart`
- `lib/models/table_model.dart`
- `lib/models/demo_table_repository.dart`
- `lib/repositories/demo_order_change_repository.dart`
- `lib/screens/table_detail_screen.dart`
- `lib/widgets/table_detail/order_*.dart`
- `test/order_change_repository_test.dart`
- `test/order_change_widget_test.dart`
- `test/widget_test.dart`
- `docs/ORDER_CHANGE_IMPLEMENTATION.md`
- `docs/SOURCE_AUDIT_AND_ROADMAP.md`
- `docs/README.md`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- Formatter: thành công.
- `flutter analyze`: không có lỗi.
- Toàn bộ test project: 42/42 pass, gồm responsive 360/393/430px cho chi tiết
  order và luồng request sửa món trên Chi tiết bàn.
- Không chạy máy ảo theo yêu cầu; người dùng kiểm tra ứng dụng trên máy thật.

## 2026-10-22 — Chuyển/Ghép bàn, Tách/Điều chỉnh bill

### Đã thực hiện

- Thay bốn menu placeholder ở Chi tiết bàn bằng UI và mock state có kiểm tra.
- Chuyển phiên khách sang bàn trống đủ chỗ, giữ order/bill và đưa bàn nguồn sang
  `Chờ dọn`.
- Ghép hai phiên bàn khi bàn đích đủ ghế, cộng khách và gộp danh sách order.
- Tách bill theo món/số lượng thành bản nháp, không tự thay đổi bill hiện tại.
- Gửi yêu cầu tăng/giảm tiền bill với lý do; giữ trạng thái chờ quản lý duyệt.
- Thêm lịch sử người thao tác, mã nhân viên, thời gian, nội dung và trạng thái.
- Bổ sung permission thao tác bàn cho role Thu ngân và unit test repository.
- Ghi rõ contract API Backend cho move/merge/split/adjust/audit history.
- Sửa danh sách notification demo thành mutable để `markRead/resetDemoData` không
  còn ném `Unsupported operation`; chuẩn hóa reset mock state giữa widget tests.

### File liên quan

- `lib/models/table_operation.dart`
- `lib/models/demo_table_repository.dart`
- `lib/models/staff_session.dart`
- `lib/repositories/demo_table_operations_repository.dart`
- `lib/repositories/demo_notification_repository.dart`
- `lib/screens/table_detail_screen.dart`
- `lib/widgets/table_detail/`
- `test/table_operations_repository_test.dart`
- `test/table_operations_widget_test.dart`
- `docs/TABLE_OPERATIONS_IMPLEMENTATION.md`
- `docs/BACKEND_API_REQUIREMENTS.md`
- `docs/SOURCE_AUDIT_AND_ROADMAP.md`
- `docs/README.md`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- `dart format`: thành công.
- `flutter analyze`: không có lỗi.
- 6/6 unit/widget test riêng của module pass: chuyển bàn, thiếu chỗ, ghép bàn, tách
  bill, điều chỉnh bill và responsive màn Chi tiết bàn ở 360/393/430px.
- Toàn bộ test project: 35/35 pass.
- Không chạy máy ảo theo yêu cầu; người dùng kiểm tra ứng dụng trên máy thật.

## 2026-10-22 — Lưu và khôi phục đơn nháp theo bàn

### Đã thực hiện

- Thêm `OrderDraftRepository` lưu giỏ và số khách riêng theo mã bàn.
- Tự động lưu draft khi thêm/sửa/xóa món, đổi số lượng hoặc số khách.
- Khôi phục draft khi mở lại màn Tạo đơn/Gọi thêm món và thông báo số món đã khôi phục.
- Cảnh báo khi rời màn với ba lựa chọn: ở lại, xóa nháp, lưu nháp và thoát.
- Xóa draft sau khi gửi order thành công; giữ draft khi submit thất bại.
- Khôi phục sequence ID cart để món mới không trùng ID với món trong draft.
- Thêm unit test kiểm tra draft tách biệt theo bàn và xóa khi giỏ rỗng.

### File liên quan

- `lib/models/order_draft.dart`
- `lib/repositories/order_draft_repository.dart`
- `lib/controllers/create_order_controller.dart`
- `lib/screens/create_order_screen.dart`
- `test/order_draft_repository_test.dart`
- `docs/ORDER_DRAFT_IMPLEMENTATION.md`
- `docs/SOURCE_AUDIT_AND_ROADMAP.md`
- `docs/README.md`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- `dart format`: thành công.
- `flutter analyze`: không có lỗi.
- Unit test draft đã được viết. Flutter test runner bị kẹt ở bước khởi tạo và chưa
  xuất test case/assertion nên tiến trình đã được dừng; không ghi nhận sai là test
  pass.

## 2026-10-22 — Trung tâm Thông báo

### Đã thực hiện

- Thay tab Thông báo placeholder bằng màn hình danh sách thật dùng mock state.
- Thêm badge chưa đọc trên Bottom Navigation và bộ lọc Tất cả/Chưa đọc/Ưu tiên.
- Cho phép đánh dấu từng thông báo hoặc toàn bộ là đã đọc.
- Phân loại yêu cầu thanh toán, món sẵn sàng, order QR và yêu cầu phục vụ bằng icon,
  màu ưu tiên và nội dung riêng.
- Deep-link thông báo đến Chi tiết bàn, màn Đơn hàng hoặc Home theo loại target.
- Thêm repository có reset demo, unit test read state và widget test mở màn/đọc tất cả.
- Bổ sung yêu cầu API phân trang, read state và target ID cho Backend.

### File liên quan

- `lib/models/staff_notification.dart`
- `lib/repositories/demo_notification_repository.dart`
- `lib/screens/notifications_screen.dart`
- `lib/widgets/notifications/`
- `lib/widgets/app_bottom_navigation.dart`
- `lib/screens/home_screen.dart`
- `lib/screens/table_screen.dart`
- `lib/screens/orders_screen.dart`
- `lib/main.dart`
- `test/notification_repository_test.dart`
- `test/widget_test.dart`
- `docs/NOTIFICATIONS_IMPLEMENTATION.md`
- `docs/BACKEND_API_REQUIREMENTS.md`
- `docs/SOURCE_AUDIT_AND_ROADMAP.md`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- `dart format`: thành công.
- `flutter analyze`: không có lỗi.
- Unit/widget test đã được bổ sung. Test đích bị kẹt ở bước khởi tạo Flutter test
  runner, chưa xuất test case/assertion nên tiến trình đã được dừng; không ghi nhận
  sai là test pass.

## 2026-10-21 — Hoàn thiện Bill và Thanh toán mock

### Đã thực hiện

- Thêm `DemoBillingRepository` kiểm soát transition in bill, yêu cầu thanh toán,
  xác nhận thanh toán, đóng bill và chống thao tác sai/trùng trạng thái.
- Phát hành/in bill cập nhật mock từ `Đang in` sang `In thành công`.
- Thêm sheet chọn Tiền mặt/QR: tiền mặt kiểm tra tiền khách đưa và tính tiền thừa;
  QR chỉ chuyển sang `Chờ xác nhận`, không tự coi giao dịch thành công.
- Thu ngân phải bấm `Xác nhận tiền đã vào` cho QR trước khi bill chuyển sang đã thanh
  toán; nhân viên phục vụ vẫn chỉ có quyền gửi yêu cầu.
- Bill đã thanh toán có thể đóng; khi toàn bộ order không còn dư nợ, kết thúc phiên
  chuyển bàn từ `Có khách` sang `Chờ dọn`.
- Thêm unit test cho QR pending, xác nhận trùng, in/đóng bill và điều kiện kết thúc
  phiên; cập nhật widget test thanh toán theo UI mới.

### File liên quan

- `lib/models/table_model.dart`
- `lib/models/demo_table_repository.dart`
- `lib/repositories/demo_billing_repository.dart`
- `lib/screens/table_detail_screen.dart`
- `lib/widgets/billing/payment_method_sheet.dart`
- `lib/widgets/table_detail/bill_payment_sheet.dart`
- `test/billing_repository_test.dart`
- `test/widget_test.dart`
- `docs/BILLING_PAYMENT_IMPLEMENTATION.md`
- `docs/README.md`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- `dart format`: thành công.
- `flutter analyze`: không có lỗi.
- Unit test Billing đã được viết nhưng Flutter test runner tiếp tục kẹt ở bước khởi
  tạo, chưa xuất test case/assertion; đã dừng tiến trình treo và không ghi nhận sai
  là test pass.

## 2026-10-21 — Giới hạn danh sách đông khách trên Home

### Đã thực hiện

- Giới hạn khối `Đơn QR mới` và `Cần xử lý ngay` còn tối đa 2 card xem trước.
- Khi tổng số lớn hơn 2, hiển thị `Xem tất cả (n)` và mở bottom sheet cao 82% màn
  hình với danh sách cuộn riêng.
- Giữ đầy đủ thao tác xem/tiếp nhận order QR và xử lý yêu cầu ngay trong danh sách
  đầy đủ; bottom sheet tự đóng trước khi chuyển luồng.
- Bổ sung dữ liệu mock 3 order QR và 3 yêu cầu hỗ trợ để kiểm tra trạng thái đông.

### File liên quan

- `lib/models/qr_order_request.dart`
- `lib/models/home_dashboard_data.dart`
- `lib/screens/home_screen.dart`
- `lib/widgets/home/dashboard_queue_sheet.dart`
- `lib/widgets/home/qr_orders_section.dart`
- `lib/widgets/home/support_requests_section.dart`
- `test/widget_test.dart`
- `docs/HOME_DASHBOARD_IMPLEMENTATION.md`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- `dart format`: thành công.
- `flutter analyze`: không có lỗi.
- Widget test Home đã được cập nhật để kiểm tra giới hạn 2 card và mở đủ 3 order
  QR. Test runner tiếp tục kẹt ở bước khởi tạo, chưa xuất test case/assertion nên
  tiến trình đã được dừng và không ghi nhận sai là test pass.

## 2026-10-21 — Sửa tràn pixel trên card Đơn QR

### Đã thực hiện

- Xác định hàng tổng tiền, `Xem đơn` và `Tiếp nhận` có nguy cơ tràn ngang trên máy
  360px hoặc khi người dùng tăng cỡ chữ hệ thống.
- Dùng `LayoutBuilder` với breakpoint theo chiều rộng thực tế của card: màn hẹp xếp
  tổng tiền phía trên và hai nút co giãn đều phía dưới; màn rộng giữ bố cục ngang.
- Dùng `FittedBox` cho nhãn trạng thái dài `Đã tiếp nhận` và cho giá trị timeline
  được co/wrap trong không gian còn lại.

### File liên quan

- `lib/widgets/home/qr_orders_section.dart`
- `lib/widgets/serving/serving_task_detail_sheet.dart`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- `dart format`: thành công.
- `flutter analyze`: không có lỗi.
- Bố cục dùng trực tiếp `constraints.maxWidth`, không tạo width âm hoặc truyền
  infinity cho các nút.

## 2026-10-21 — Hiển thị order do khách tạo qua QR trên Home

### Đã thực hiện

- Thêm khối `Đơn QR mới` nổi bật trên Home và nhãn nguồn `Khách order qua QR`.
- Card hiển thị bàn, mã order, thời gian gửi, số món, tóm tắt món và tổng tiền.
- Thêm bottom sheet xem đầy đủ món, tùy chọn và ghi chú của khách.
- Cho phép nhân viên tiếp nhận order bằng mock state; thao tác này không giả lập Bar
  đã duyệt, không phát hành bill và không xác nhận thanh toán.
- UI dùng `Wrap`, `Expanded` và nội dung cuộn để thích ứng màn hình Android nhỏ.

### File liên quan

- `lib/models/qr_order_request.dart`
- `lib/screens/home_screen.dart`
- `lib/widgets/home/qr_orders_section.dart`
- `lib/widgets/home/qr_order_detail_sheet.dart`
- `docs/HOME_DASHBOARD_IMPLEMENTATION.md`
- `docs/BACKEND_API_REQUIREMENTS.md`
- `test/widget_test.dart`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- Bổ sung widget test kiểm tra khối QR và mở bottom sheet chi tiết.
- `dart format`: thành công.
- `flutter analyze`: không có lỗi.
- Test đích bị kẹt khi khởi tạo Flutter test runner và chưa xuất test case hoặc
  assertion; đã dừng tiến trình treo và không ghi nhận sai là test đã pass.

## 2026-10-21 — Mở chi tiết đơn hàng ở chế độ theo dõi

### Đã thực hiện

- Sửa biểu tượng mắt/chế độ theo dõi vốn chỉ là nhãn tĩnh thành thao tác có thể bấm.
- Thêm nút `Xem chi tiết` cho Thu ngân và nút mắt trên mọi card phục vụ món.
- Thêm bottom sheet chỉ đọc hiển thị bàn, mã order, trạng thái, món, số lượng,
  tùy chọn, ghi chú và nhân viên nhận món.
- Bổ sung người tạo order, giờ gọi món/gửi Bar/Bar hoàn tất, giờ nhận/hoàn tất phục
  vụ cùng thông tin mã bill, trạng thái in và thanh toán.
- Mock repository lưu mốc nhận và hoàn tất phục vụ; order mới lấy người tạo từ
  phiên nhân viên đang đăng nhập.
- Giữ nguyên phân quyền: Thu ngân được xem nhưng không thể nhận món, trả nhiệm vụ
  hoặc xác nhận đã phục vụ.
- Cập nhật widget test theo thuật ngữ `phục vụ món` và bổ sung test mở chi tiết ở
  chế độ Thu ngân.

### File liên quan

- `lib/screens/orders_screen.dart`
- `lib/models/table_model.dart`
- `lib/models/serving_task.dart`
- `lib/models/demo_table_repository.dart`
- `lib/repositories/demo_serving_repository.dart`
- `lib/repositories/mock_order_repository.dart`
- `lib/widgets/serving/serving_task_card.dart`
- `lib/widgets/serving/serving_task_detail_sheet.dart`
- `test/widget_test.dart`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- `dart format`: thành công.
- `flutter analyze`: không có lỗi.
- Widget test mới đã được khai báo cho luồng Thu ngân mở chi tiết. Test runner bị
  kẹt ở bước khởi tạo và không xuất test case/assertion nên tiến trình đã được dừng;
  không ghi nhận sai là test đã pass.

## 2026-10-21 — Order Tracking và Phục vụ món tại bàn

### Đã thực hiện

- Thay trạng thái món dạng chuỗi bằng `OrderItemStatus` có state rõ ràng.
- Thêm `DemoServingRepository` dùng chung dữ liệu với bàn/order, kiểm tra
  `expectedStatus` và assignee trước khi mutation.
- Nối tab Đơn hàng đến màn Theo dõi & phục vụ món với filter Sẵn sàng phục vụ/Đang
  phục vụ/Đã phục vụ, empty state và UI responsive.
- Cho Waiter nhận nhiệm vụ, trả nhiệm vụ và xác nhận đã phục vụ; Cashier chỉ theo
  dõi theo permission.
- Đồng bộ card món sẵn sàng và metric Home từ repository; loại dữ liệu tĩnh bàn
  `N04` không tồn tại.
- Thêm reset demo data để test/workflow không phụ thuộc trạng thái phiên trước.
- Chuẩn hóa toàn bộ tên code và API từ `delivery` sang `serving`, tránh hiểu nhầm
  thành tính năng giao hàng.
- Xác định đơn mang về là khách nhận tại quầy; không triển khai địa chỉ giao hàng,
  phí giao hàng, tài xế hoặc trạng thái vận chuyển.

### File liên quan

- `lib/models/table_model.dart`
- `lib/models/serving_task.dart`
- `lib/models/demo_table_repository.dart`
- `lib/models/home_dashboard_data.dart`
- `lib/repositories/demo_serving_repository.dart`
- `lib/repositories/mock_order_repository.dart`
- `lib/screens/orders_screen.dart`
- `lib/screens/home_screen.dart`
- `lib/screens/table_screen.dart`
- `lib/widgets/serving/`
- `lib/widgets/home/operations_section.dart`
- `lib/widgets/table_detail/order_round_card.dart`
- `test/widget_test.dart`
- `test/serving_repository_test.dart`
- `docs/ORDER_TRACKING_SERVING_IMPLEMENTATION.md`
- `docs/SOURCE_AUDIT_AND_ROADMAP.md`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- `dart format`: thành công.
- `flutter analyze`: không có lỗi.
- Widget test nhận và phục vụ món: pass.
- `flutter test --no-pub`: 21/21 test pass, gồm kiểm tra chống hai nhân viên nhận
  cùng một serving task.
- Sau bước chuẩn hóa thuật ngữ, `flutter analyze` tiếp tục sạch. Lệnh test toàn bộ
  và test riêng `serving_repository_test.dart` bị kẹt ở lúc khởi tạo Dart test
  runner, không xuất test case hoặc assertion; đã dừng tiến trình treo và không ghi
  nhận sai là một lần test pass mới.

## 2026-10-21 — Nền tảng phân quyền Staff / Thu ngân

### Đã thực hiện

- Chuyển nhận diện hiện hành sang `AICOS Staff` dùng chung cho hai role `WAITER`
  và `CASHIER`.
- Thêm model session/permission và repository lưu phiên đăng nhập mock, không gắn
  kiểm tra quyền trực tiếp vào widget.
- Bổ sung tài khoản demo `NV2048 / 123456` cho Nhân viên phục vụ; giữ
  `NV1024 / 123456` cho Thu ngân.
- Cá nhân hóa tiêu đề, quick action và lưu ý ca trên Home theo role.
- Dùng chung sheet bill/thanh toán: Waiter chỉ gửi yêu cầu thanh toán; Cashier mới
  thấy phát hành/in bill, xác nhận thanh toán và đóng bill.
- Giữ nguyên nguyên tắc mock pending, không tự giả lập thanh toán hoặc in bill
  thành công khi chưa có Backend.

### File liên quan

- `lib/main.dart`
- `lib/models/demo_credentials.dart`
- `lib/models/staff_session.dart`
- `lib/repositories/demo_session_repository.dart`
- `lib/screens/login_screen.dart`
- `lib/screens/home_screen.dart`
- `lib/screens/table_detail_screen.dart`
- `lib/widgets/home/home_header.dart`
- `lib/widgets/home/quick_actions_section.dart`
- `lib/widgets/login/login_brand_header.dart`
- `lib/widgets/login/login_form_card.dart`
- `lib/widgets/table_detail/bill_payment_sheet.dart`
- `lib/widgets/table_detail/table_detail_action_bar.dart`
- `lib/widgets/table_detail/table_total_card.dart`
- `test/widget_test.dart`
- `docs/ROLE_PERMISSION_IMPLEMENTATION.md`
- `docs/SOURCE_AUDIT_AND_ROADMAP.md`
- `docs/BACKEND_API_REQUIREMENTS.md`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- `dart format`: thành công.
- `flutter analyze`: không có lỗi.
- `flutter test --no-pub`: 19/19 test pass, gồm regression xác nhận Waiter không
  nhìn thấy thao tác tài chính của Cashier.

## 2026-10-21 — Audit source và lập lộ trình Staff Mobile

### Đã thực hiện

- Đọc cấu trúc Flutter hiện tại, các screen, model, controller, repository, widget,
  navigation, mock state và test.
- Đối chiếu 9 module trong yêu cầu mới; lập bảng phần đã có, còn thiếu, vấn đề
  UI/UX/nghiệp vụ và hướng xử lý.
- Phân loại roadmap P0/P1/P2, đề xuất file cần sửa/tạo nhưng chưa thay đổi code
  nghiệp vụ theo yêu cầu phải chờ xác nhận.
- Ghi nhận xung đột phạm vi cần chốt: prompt mô tả `AICOS Staff` cho Waiter và hỗ
  trợ Thu ngân, trong khi source hiện nhận diện toàn app là `AICOS Cashier`.

### File liên quan

- `docs/SOURCE_AUDIT_AND_ROADMAP.md`
- `docs/README.md`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- `flutter analyze`: không có lỗi.
- `flutter test --no-pub`: 18/18 test pass.
- Không thay đổi source Flutter, Gradle, commit hoặc push.

## 2026-10-15 — Chuyển toàn bộ ứng dụng sang vai trò Thu ngân

### Đã thực hiện

- Đổi nhận diện runtime và các màn Đăng nhập/Home từ `AICOS Staff` sang
  `AICOS Cashier`; cập nhật nội dung ca làm việc và nhóm chức năng đúng vai trò
  Thu ngân.
- Đổi Quick Action theo dõi món đã xong thành `Bill chờ thanh toán` và giữ các
  thao tác bàn/tạo đơn hiện có.
- Thêm bottom sheet `Bill & thanh toán` tại Chi tiết bàn, phân tách từng lượt
  order/bill và hiển thị thao tác phát hành/in bill, in lại, xác nhận thanh toán
  theo phương thức, đóng bill theo trạng thái.
- Mọi thao tác tài chính hiện chỉ tạo mock pending; không tự đổi trạng thái máy
  in, thanh toán hoặc đóng bill khi chưa có phản hồi Backend.
- Không cho kết thúc phiên bàn khi còn bill chưa thanh toán; vẫn giữ quy tắc Bar
  và luồng xin duyệt sửa/hủy món độc lập với quyền Thu ngân.
- Cập nhật dữ liệu demo S02 với bill nháp `#BL-885` chưa phát hành và cập nhật
  contract BE sang role `CASHIER`, quyền bill/payment, idempotency, response mẫu,
  lỗi nghiệp vụ và thứ tự API có thể triển khai.

### File liên quan

- `lib/main.dart`
- `lib/models/demo_table_repository.dart`
- `lib/screens/home_screen.dart`
- `lib/screens/table_detail_screen.dart`
- `lib/widgets/home/`
- `lib/widgets/login/`
- `lib/widgets/table_detail/cashier_bill_sheet.dart`
- `lib/widgets/table_detail/table_detail_action_bar.dart`
- `lib/widgets/table_detail/table_total_card.dart`
- `test/widget_test.dart`
- `docs/BACKEND_API_REQUIREMENTS.md`
- `docs/LOGIN_IMPLEMENTATION.md`
- `docs/HOME_DASHBOARD_IMPLEMENTATION.md`
- `docs/TABLE_MANAGEMENT_IMPLEMENTATION.md`
- `docs/TABLE_DETAIL_IMPLEMENTATION.md`
- `docs/CREATE_ORDER_IMPLEMENTATION.md`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- `dart format`: thành công.
- `flutter analyze`: không có lỗi.
- Widget test luồng Thu ngân tại Chi tiết bàn S02: pass.
- `flutter test --no-pub`: 18/18 tests pass.

## 2026-10-15 — Menu nghiệp vụ tại Chi tiết bàn

### Đã thực hiện

- Thêm menu ba chấm AppBar: Chuyển bàn, Ghép bàn, Tách bill, Điều chỉnh bill và
  Kết thúc phiên phục vụ.
- Thêm menu riêng cho từng lượt order: Xem chi tiết, Sửa/Yêu cầu sửa món,
  Hủy/Yêu cầu hủy món và Hủy order.
- Thêm policy `OrderChangeMode` phân biệt order chưa gửi Bar, đã gửi, đang pha,
  hoàn thành và đã thanh toán; khóa hoặc đổi sang luồng yêu cầu phù hợp.
- Giữ `Gọi thêm món` là CTA chính; chuyển Chuyển bàn lên menu để tránh trùng.
- Thêm dialog xác nhận cho thao tác hủy/kết thúc phiên và banner mock state cho
  yêu cầu đang chờ; không tự giả lập Bar/quản lý duyệt hoặc thanh toán thành công.
- Ẩn menu nghiệp vụ và thanh Gọi thêm món ở bàn Trống/Chờ dọn.
- Sửa popup menu responsive để không overflow tại viewport 360px.
- Cập nhật tài liệu BE với endpoint thao tác phiên bàn, bill và change request
  cho order.

### File liên quan

- `lib/models/table_model.dart`
- `lib/screens/table_detail_screen.dart`
- `lib/widgets/table_detail/order_round_card.dart`
- `lib/widgets/table_detail/table_detail_action_bar.dart`
- `test/widget_test.dart`
- `docs/TABLE_DETAIL_IMPLEMENTATION.md`
- `docs/BACKEND_API_REQUIREMENTS.md`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- `dart format`: thành công.
- `flutter analyze`: không có lỗi.
- Regression test menu/policy Chi tiết bàn ở viewport 360px: pass.
- `flutter test --no-pub`: 18/18 tests pass.

## 2026-10-15 — Bổ sung khu vực đơn Mang về

### Đã thực hiện

- Thêm chip `Mang về` riêng trên Sơ đồ bàn; không cộng đơn mang về vào 30 bàn
  vật lý và không áp dụng trạng thái Trống/Có khách/Chờ dọn.
- Thêm ba đơn demo `MV-*` với khách hàng, mã nhận, thời gian, danh sách món,
  tổng tiền và trạng thái Chờ Bar/Đang pha/Sẵn sàng.
- Hỗ trợ tìm kiếm đơn mang về theo mã order, mã nhận hoặc tên khách.
- Thêm card responsive và bottom sheet xem chi tiết đơn mang về.
- Sửa layout hàng tổng tiền/CTA và footer sheet để không overflow ở 360px.
- Bổ sung contract `GET /api/v1/orders/takeaway` cho Backend.

### File liên quan

- `lib/models/takeaway_order.dart`
- `lib/screens/table_screen.dart`
- `lib/widgets/tables/table_filters.dart`
- `lib/widgets/tables/takeaway_order_card.dart`
- `lib/widgets/tables/takeaway_order_detail_sheet.dart`
- `test/widget_test.dart`
- `docs/TABLE_MANAGEMENT_IMPLEMENTATION.md`
- `docs/BACKEND_API_REQUIREMENTS.md`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- `dart format`: thành công.
- `flutter analyze`: không có lỗi.
- Regression test Mang về ở viewport 360px: pass 1/1, không còn RenderFlex
  overflow và mở được bottom sheet chi tiết.
- `flutter test --no-pub`: 16/16 tests pass.

## 2026-10-14 — Bắt buộc đăng nhập khi khởi động ứng dụng

### Đã thực hiện

- Đổi route khởi động mặc định của `AicosApp` từ `/home` sang `/login`.
- Trang chủ chỉ được mở sau khi thông tin demo được xác thực thành công và màn
  đăng nhập gọi `pushReplacementNamed('/home')`.
- Cho phép truyền `initialRoute` vào `AicosApp` để widget test có thể kiểm tra
  độc lập các màn sau đăng nhập mà không thay đổi hành vi production.
- Bổ sung regression test xác nhận lần mở app đầu tiên thấy Đăng nhập và chưa
  render dữ liệu Home/Sơ đồ bàn.

### File liên quan

- `lib/main.dart`
- `test/widget_test.dart`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- `dart format lib/main.dart test/widget_test.dart`: thành công.
- `flutter analyze`: không có lỗi.
- `flutter test --no-pub test/widget_test.dart`: 12/12 tests pass, gồm kiểm tra
  app khởi động ở Login và đăng nhập demo thành công mới hiển thị Home.

## 2026-10-14 — Đặc tả API Backend theo UI hiện có

### Đã thực hiện

- Thêm tài liệu riêng liệt kê API BE cần cho các màn đã code: Đăng nhập, Home,
  Sơ đồ bàn, Chi tiết bàn và Tạo đơn / Gọi thêm món.
- Chia roadmap P0–P4, nêu rõ API nào có thể triển khai song song, dependency và
  thứ tự bàn giao để Mobile tích hợp sớm.
- Chuẩn hóa enum bàn, Bar, in bill, thanh toán; quy ước tiền, thời gian,
  idempotency, phân quyền Waiter và response lỗi.
- Thêm mẫu request/response JSON cho Auth, Bàn, Chi tiết bàn, Menu, Tạo order,
  Hoàn tất dọn bàn, Dashboard và Tiếp nhận yêu cầu hỗ trợ.
- Ghi rõ realtime có thể làm sau và các API chưa cần cho phạm vi UI hiện tại.

### File liên quan

- `docs/BACKEND_API_REQUIREMENTS.md`
- `docs/README.md`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- Đối chiếu contract với model và mock repository Flutter hiện tại.
- Không thay đổi code Flutter, cấu hình Gradle, commit hoặc push.

## 2026-10-14 — Sửa thanh giỏ hàng che toàn màn Tạo đơn

### Đã thực hiện

- Xác định `Column` hiển thị tạm tính trong `FloatingCartBar` dùng
  `MainAxisSize.max`, khiến `Scaffold.bottomNavigationBar` giãn theo chiều cao
  khả dụng và container màu nâu che gần toàn bộ màn hình.
- Đổi cột nội dung sang `MainAxisSize.min` để thanh giỏ hàng chỉ cao theo nội
  dung, giữ nguyên số lượng, tổng tiền và nút `Xem giỏ hàng`.
- Bổ sung regression test xác nhận thanh giỏ hàng cao dưới 120px sau khi thêm
  món.

### File liên quan

- `lib/widgets/create_order/floating_cart_bar.dart`
- `test/widget_test.dart`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- `dart format`: thành công.
- `flutter analyze`: không có lỗi.
- Regression test luồng tạo đơn và chiều cao `FloatingCartBar`: pass 1/1.
- `flutter build apk --debug --no-pub`: build APK thành công.
- Dừng kiểm tra emulator theo yêu cầu; không thao tác trên thiết bị thật đang
  kết nối.

## 2026-10-14 — Sửa lỗi chiều rộng âm tại Quick Actions

### Đã thực hiện

- Xác định nguyên nhân lỗi tại phép tính `(constraints.maxWidth - 10) / 2`:
  khi `LayoutBuilder` nhận chiều rộng tạm thời bằng `0`, kết quả trở thành
  `-5` và được truyền vào `SizedBox`.
- Tách `ResponsiveTwoColumnWrap` để tính layout hai cột an toàn theo chiều rộng
  hữu hạn; tự chuyển về một cột khi không đủ chỗ và không tạo width âm/infinity.
- Áp dụng helper cho Quick Actions và Operations vì cả hai section dùng cùng
  phép tính không an toàn; giữ nguyên toàn bộ nút và giao diện hai cột trên các
  kích thước Android mục tiêu.
- Bổ sung widget test cho viewport 360px, 393px, 430px và regression test với
  constraint rộng 0px.

### File liên quan

- `lib/widgets/home/quick_actions_section.dart`
- `lib/widgets/home/operations_section.dart`
- `lib/widgets/home/responsive_two_column_wrap.dart`
- `test/widget_test.dart`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- `dart format lib test`: thành công.
- `flutter analyze`: không có lỗi.
- `flutter test`: 14/14 tests pass.
- Build và cài debug APK thành công trên Pixel 4a emulator (Android 17/API 37).
- Khởi chạy app bằng Android Activity, process vẫn hoạt động; log thiết bị không
  có `BoxConstraints`, `RenderBox was not laid out`, assertion `LayoutBuilder`,
  `FATAL EXCEPTION` hoặc lỗi rendering Flutter.
- Phiên `flutter run` đầu tiên mất kết nối debug service protocol sau khi app đã
  được cài và Flutter engine khởi động; việc kiểm tra runtime sau đó được thực
  hiện trực tiếp bằng log Android.

## 2026-10-13 — Audit và hoàn thiện toàn bộ UI Tạo đơn

### Đã thực hiện

- Đọc lại toàn bộ HTML/Tailwind/JavaScript và lập bảng đối chiếu trước khi sửa
  tại `CREATE_ORDER_UI_AUDIT.md`.
- Hoàn thiện màn hình chính theo thiết kế: nhãn số món, gọi nhanh, product card,
  disabled state và floating cart có badge/CTA riêng.
- Làm lại bottom sheet tùy chỉnh với size grid theo món; accordion đường/đá có
  icon, mô tả, badge, chevron, selected background/border và dấu check.
- Hoàn thiện topping: tìm kiếm không dấu, clear search, badge số lượng/phụ thu,
  Khuyên dùng, Các topping khác, checkbox, bộ đếm tối đa 5 và empty state.
- Làm lại footer cố định gồm bộ đếm món, CTA và giá cập nhật tức thời; giữ xử lý
  keyboard, SafeArea và chiều cao 88%.
- Hoàn thiện giỏ hàng với header/subtitle/badge bàn, chi tiết cấu hình, sửa/xóa,
  tổng số lượng, tạm tính, ghi chú quy trình và hai CTA.
- Hoàn thiện bottom sheet xác nhận với badge loại đơn, đầy đủ option món, tổng
  cộng và card lưu ý nghiệp vụ; không thêm VAT/phí chưa được cấu hình.
- Tách modal gửi thành ba trạng thái riêng: loading, success và failure. Failure
  cho phép retry cùng request id hoặc quay lại giỏ; chỉ xóa giỏ sau khi lưu đơn.
- Giữ nguyên navigation/repository và các trạng thái Chờ Bar, chưa phát hành bill,
  chưa thanh toán.
- Tách code theo trách nhiệm thành header, option/accordion, topping, footer,
  sheet phối hợp và dialog trạng thái để dễ đọc, kiểm thử và debug.

### File liên quan

- `lib/screens/create_order_screen.dart`
- `lib/repositories/mock_product_repository.dart`
- `lib/widgets/create_order/product_customization_sheet.dart`
- `lib/widgets/create_order/product_catalog.dart`
- `lib/widgets/create_order/customization_header.dart`
- `lib/widgets/create_order/customization_options.dart`
- `lib/widgets/create_order/topping_selector.dart`
- `lib/widgets/create_order/customization_footer.dart`
- `lib/widgets/create_order/cart_bottom_sheet.dart`
- `lib/widgets/create_order/order_confirmation_sheet.dart`
- `lib/widgets/create_order/order_submission_dialog.dart`
- `lib/widgets/create_order/floating_cart_bar.dart`
- `lib/widgets/create_order/product_card.dart`
- `test/widget_test.dart`
- `docs/CREATE_ORDER_UI_AUDIT.md`
- `docs/CREATE_ORDER_IMPLEMENTATION.md`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- `dart format lib test`: thành công.
- `flutter analyze`: không có lỗi.
- `flutter test`: 12/12 tests pass.
- Test UI chạy ở 360px, 393px và 430px; bao phủ accordion/topping và modal
  loading/failure/retry/success, không ghi nhận overflow.
- Không chạy Android Emulator trong phiên này.

## 2026-10-13 — Tạo đơn / Gọi thêm món

### Đã thực hiện

- Thêm màn hình Flutter native dùng chung cho tạo đơn bàn Trống và gọi thêm món
  ở bàn Có khách, giữ theme AICOS và tối ưu viewport 360–412px.
- Thêm tìm kiếm món không dấu, bộ lọc danh mục và khóa chọn món Tạm hết.
- Thêm tùy chỉnh size, đường, đá, topping, ghi chú, số lượng; giỏ hàng hỗ trợ
  sửa, xóa, tăng giảm và gộp món cùng cấu hình.
- Thêm bước xác nhận, loading chống bấm lặp, kết quả thành công/thất bại và giữ
  giỏ hàng khi gửi lỗi.
- Thêm mock product/order repository; mã order tuần tự và idempotency theo
  `requestId`.
- Đồng bộ đơn mới vào `DemoTableRepository`: trạng thái Bar là Chờ Bar, bill
  chưa phát hành và chưa thanh toán; không giả lập bill thành công.
- Nối luồng từ Sơ đồ bàn và Chi tiết bàn; chặn bàn Chờ dọn.
- Ghi nhận project chưa có màn hình Danh sách đơn nên chưa thể nối UI đó.
- Sửa overflow hàng điều chỉnh số lượng trong giỏ ở chiều rộng 360px.

### File liên quan

- `lib/screens/create_order_screen.dart`
- `lib/controllers/create_order_controller.dart`
- `lib/models/order_creation_models.dart`
- `lib/repositories/mock_product_repository.dart`
- `lib/repositories/mock_order_repository.dart`
- `lib/models/demo_table_repository.dart`
- `lib/widgets/create_order/`
- `lib/screens/table_screen.dart`
- `lib/screens/table_detail_screen.dart`
- `test/create_order_controller_test.dart`
- `test/widget_test.dart`
- `docs/CREATE_ORDER_IMPLEMENTATION.md`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- `dart format lib test`: thành công.
- `flutter analyze`: không có lỗi.
- `flutter test`: 10/10 tests pass.
- Test mới bao phủ tìm kiếm không dấu, lọc danh mục, gộp cấu hình, chống gửi
  trùng và luồng tạo đơn đến dữ liệu Chi tiết bàn ở viewport 360px.
- Không chạy Android Emulator trong phiên này.

## 2026-10-12 — Màn hình đăng nhập AICOS STAFF

### Đã thực hiện

- Chuyển thiết kế Google Stitch từ HTML/Tailwind CSS sang Flutter Widgets thuần.
- Khôi phục toàn bộ nội dung tiếng Việt bị lỗi encoding trong source HTML.
- Áp dụng các màu, khoảng cách, bo góc và shadow theo Tailwind config gốc.
- Thêm font local `Be Vietnam Pro` và `Space Grotesk`.
- Tải và sử dụng logo AICOS Staff dưới dạng local asset.
- Thêm nhập tài khoản, mật khẩu và chức năng hiện/ẩn mật khẩu.
- Thêm chọn hoặc nhập chi nhánh và tùy chọn ghi nhớ ca.
- Thêm dialog hướng dẫn khi quên mật khẩu.
- Thêm trạng thái loading và thông báo đăng nhập thất bại.
- Không tích hợp backend và không giả lập đăng nhập thành công.
- Dùng nội dung cuộn và `SafeArea` để tránh overflow khi bàn phím mở.
- Thêm widget tests cho render, hiện/ẩn mật khẩu, loading và lỗi đăng nhập.

### Cấu trúc liên quan

```text
lib/
├── main.dart
├── screens/
│   └── login_screen.dart
├── theme/
│   └── app_theme.dart
└── widgets/login/
    ├── login_brand_header.dart
    ├── login_error_alert.dart
    ├── login_footer.dart
    ├── login_form_card.dart
    └── login_input_field.dart
```

### Kiểm tra

- `flutter pub get`: thành công.
- `flutter analyze`: không có lỗi tại thời điểm triển khai ban đầu.
- `flutter test`: 2 tests pass tại thời điểm triển khai ban đầu.
- Không chạy `flutter run` vì không có Android Emulator đang hoạt động.

## 2026-10-12 — Refactor cấu trúc màn hình đăng nhập

### Đã thực hiện

- Rút gọn `login_screen.dart` để file chỉ quản lý state và hành vi màn hình.
- Tách brand header, form card, input field, error alert và footer thành các widget riêng.
- Giữ các widget chi tiết chỉ dùng nội bộ ở chế độ private để API thư mục widget gọn.
- Tạo file nhật ký này để lưu lại các thay đổi của project.
- Thêm `AGENTS.md` để duy trì quy tắc tách code và cập nhật nhật ký cho các lần làm việc sau.

### Kiểm tra sau refactor

- `dart format lib test`: thành công.
- `flutter analyze`: không có lỗi.
- `flutter test`: 2/2 tests pass.

## 2026-10-13 — Home Dashboard cho AICOS Staff

### Đã thực hiện

- Chuyển giao diện Home Dashboard từ HTML Google Stitch sang Flutter Widgets thuần.
- Thêm header, thông tin ca làm, banner Bar hoàn thành món, danh sách cần xử lý,
  thao tác một chạm, theo dõi order tại Bar, thống kê vận hành, lưu ý ca và
  bottom navigation.
- Loại bỏ các section trùng lặp trong HTML và giữ đúng một section cho từng
  nhóm nội dung nghiệp vụ.
- Tách dữ liệu demo vào `HomeDashboardData`; số yêu cầu hỗ trợ trên thống kê
  được tính từ trạng thái danh sách thay vì hardcode riêng.
- Nút `Tiếp nhận` cập nhật yêu cầu S03 sang trạng thái đã tiếp nhận và cập nhật
  số liệu vận hành tương ứng.
- Thêm bottom sheet chi tiết món đã hoàn thành, gồm trạng thái in bill và thanh
  toán độc lập; không thêm quyền xác nhận thanh toán hoặc xuống bill cho Waiter.
- Phạm vi triển khai chỉ gồm UI và tương tác demo cục bộ; không gọi API, không
  thêm backend và không triển khai logic nghiệp vụ thanh toán.
- Cho phép mở bottom sheet chỉ đọc cho order đang được Bar xử lý.
- Các thao tác chưa có màn hình đích trong project hiển thị `SnackBar` phù hợp,
  không tạo màn hình nghiệp vụ giả.
- Giữ màn hình đăng nhập hiện có tại route `/login` và dùng Home Dashboard làm
  màn hình khởi chạy để phục vụ kiểm tra giao diện mới.
- Bổ sung widget tests cho render dashboard, tiếp nhận yêu cầu và bottom sheet.

### File liên quan

- `lib/main.dart`
- `lib/theme/app_theme.dart`
- `lib/models/home_dashboard_data.dart`
- `lib/screens/home_screen.dart`
- `lib/widgets/home/*.dart`
- `test/widget_test.dart`
- `docs/IMPLEMENTATION_LOG.md`

### Dữ liệu demo và phần chờ tích hợp

- Banner bàn N04, yêu cầu S03/L02, order Bar S03/S02, số bàn và số món hiện là
  dữ liệu demo tập trung, sẵn sàng thay bằng API.
- Tạo đơn, sơ đồ bàn, món đã xong, đổi/gộp bàn, danh sách đơn, thông báo và cá
  nhân đang chờ các màn hình/route nghiệp vụ tương ứng.

### Kiểm tra

- `dart format lib test`: thành công.
- `flutter analyze`: không có lỗi.
- `flutter test`: 3/3 widget tests pass, gồm kiểm tra layout rộng 360px.
- Không chạy `flutter run` vì chưa có Android Emulator hoạt động trong phiên này.

## 2026-10-13 — Hoàn thiện giao diện Chi tiết bàn

### Đã thực hiện

- Thay chi tiết dạng bottom sheet bằng màn hình toàn trang theo HTML mới.
- Đồng bộ S02 về Tầng trệt, 3 khách, bắt đầu 14:15 và nhân viên Thùy Linh.
- Thời lượng phục vụ được tính động từ `startedAt`.
- Đồng bộ hai lượt order `#BK-881` và `#BK-885` với dữ liệu Sơ đồ bàn.
- Hiển thị độc lập trạng thái Bar, in bill và thanh toán trên từng lượt.
- Thêm danh sách món, tổng 165.000đ và còn chưa thanh toán 55.000đ.
- Giữ quyền Waiter ở chế độ xem, không có xác nhận thanh toán hoặc đóng bill.
- Các nút Xem bill, Đổi bàn và Gọi thêm món chỉ là điểm tích hợp UI.
- Thêm `TABLE_DETAIL_IMPLEMENTATION.md` và cập nhật mục lục tài liệu.

### File liên quan

- `lib/screens/table_detail_screen.dart`
- `lib/screens/table_screen.dart`
- `lib/models/table_model.dart`
- `lib/models/demo_table_repository.dart`
- `lib/widgets/table_detail/`
- `test/widget_test.dart`
- `docs/TABLE_DETAIL_IMPLEMENTATION.md`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- `dart format lib test`: thành công.
- `flutter analyze`: không có lỗi.
- `flutter test`: 6/6 widget tests pass.
- Test Chi tiết bàn chạy ở viewport 360px và xác nhận không có RenderFlex
  overflow sau khi điều chỉnh card bàn và nhãn thông tin.
- Không chạy `flutter run` vì chưa có Android Emulator hoạt động trong phiên này.

## 2026-10-13 — Tài khoản đăng nhập demo

### Đã thực hiện

- Thêm tài khoản cố định `NV1024` với mật khẩu `123456`.
- Hiển thị thông tin tài khoản demo ngay dưới nút đăng nhập.
- Xác thực cục bộ sau trạng thái loading; đúng thông tin sẽ chuyển sang `/home`,
  sai thông tin sẽ hiển thị thông báo lỗi hiện có.
- Không gọi API và không bổ sung backend hoặc lưu trữ thông tin đăng nhập.

### File liên quan

- `lib/models/demo_credentials.dart`
- `lib/screens/login_screen.dart`
- `lib/widgets/login/login_form_card.dart`
- `test/widget_test.dart`
- `docs/LOGIN_IMPLEMENTATION.md`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- `dart format lib test`: thành công.
- `flutter analyze`: không có lỗi.
- `flutter test`: 6/6 widget tests pass, gồm đăng nhập bằng tài khoản demo và
  điều hướng thành công đến Home.
- Không chạy `flutter run` vì chưa có Android Emulator hoạt động trong phiên này.

## 2026-10-13 — Sơ đồ bàn và tách tài liệu theo màn hình

### Đã thực hiện

- Thêm UI Sơ đồ bàn gồm 30 bàn, ba khu vực và ba trạng thái.
- Thêm tìm kiếm, bộ lọc kết hợp, empty state và số liệu tính từ mock data.
- Thêm bottom sheet chi tiết theo từng bàn với order, bill, tổng tiền và tiền
  chưa thanh toán.
- Tách riêng trạng thái Bar, trạng thái phát hành/in bill và trạng thái thanh toán.
- Thêm dialog xác nhận `Dọn xong` và cập nhật state demo cho bàn hợp lệ.
- Nối Bottom Navigation và thao tác nhanh giữa Home với Sơ đồ bàn.
- Dùng `DemoTableRepository` chung cho số liệu bàn và order S02/S03 trên Home.
- Giữ nguyên N04 trên banner Home và ghi nhận mâu thuẫn với danh mục S/L/B.
- Ghi nhận tổng hợp 17/10/3 trong HTML không khớp 30 card thực tế 14/13/3; UI
  dùng số đếm tính từ danh sách card.
- Chỉ triển khai UI và mock state cục bộ, không gọi API hoặc thêm backend.
- Chia tài liệu chi tiết thành `LOGIN_IMPLEMENTATION.md`,
  `HOME_DASHBOARD_IMPLEMENTATION.md` và `TABLE_MANAGEMENT_IMPLEMENTATION.md`;
  thêm `docs/README.md` làm mục lục.

### File liên quan

- `lib/main.dart`
- `lib/models/table_model.dart`
- `lib/models/demo_table_repository.dart`
- `lib/models/home_dashboard_data.dart`
- `lib/screens/home_screen.dart`
- `lib/screens/table_screen.dart`
- `lib/widgets/app_bottom_navigation.dart`
- `lib/widgets/tables/`
- `lib/widgets/home/operations_section.dart`
- `test/widget_test.dart`
- `docs/*.md`

### Kiểm tra

- `dart format lib test`: thành công.
- `flutter analyze`: không có lỗi.
- `flutter test`: 5/5 widget tests pass.
- Widget tests bao phủ viewport 360px, điều hướng Home ↔ Bàn, tìm kiếm và bộ lọc
  kết hợp, bottom sheet S02, trạng thái bill chưa phát hành và `Dọn xong`.
- Không chạy `flutter run` vì chưa có Android Emulator hoạt động trong phiên này.

## 2026-11-05 — Kitchen status có điều kiện và audit vận hành phi thanh toán

- Mobile: đọc `remakeCount` của Kitchen ticket; PUT trạng thái kèm `expectedStatus`/`expectedRemakeCount` sau khi kiểm tra capability; chặn thao tác lặp trên cùng ticket, reload sau 409. Server cũ thiếu capability dừng trước khi cập nhật. Sửa thông báo sai về tên người gọi món.
- Backend Kitchen: thêm capability và optimistic state check tương thích request cũ; dùng chung PostgreSQL advisory transaction lock cho status/remake/delivery/cancel/completion handlers. Không thay đổi Payment/Bill, schema hoặc migration.
- Tài liệu: `STAFF_ORDER_OPERATIONS_PROGRESS.md`, `SERVING_MULTI_STAFF_AND_RECOVERY_DESIGN.md` nêu rõ Serving từng món, staff claim, sửa/hủy order, ghép bàn, durable Redis recovery còn BLOCKED do schema/policy.
- File Mobile: `lib/models/main_operations.dart`, `lib/repositories/main_operations_repository.dart`, `lib/screens/main_staff_screen.dart`, `lib/services/main_backend_client.dart`, `lib/widgets/serving/main_order_information_card.dart`; tests `test/main_operations_repository_test.dart`, `test/main_operational_completion_test.dart`.
- File Backend: `Features/KitchenTicketWrites.cs`, `Features/KitchenTicketTransitions.cs`, `Features/KitchenEndpoints.cs`, `Features/KitchenOrderDeliveredHandler.cs`, `Features/KitchenEventHandlers.cs`, `tests/KitchenTests.cs`.
- Kiểm tra chuyên biệt Kitchen: 21 PASS, 0 FAIL, 0 SKIP trên HTTP/EF InMemory. PostgreSQL lock/Redis E2E chưa chạy; không chứng nhận claim độc quyền.
- Regression sau thay đổi: Backend vận hành **216 PASS, 0 FAIL, 0 SKIP** (HTTP/EF InMemory); Flutter full suite **149 PASS**, analyzer **0 issues**, Dart format **0 thay đổi**. Không chạy PostgreSQL/Redis E2E.

- Sau khi thêm case stale 409, test Mobile liên quan **10 PASS**; full suite trước case này **149 PASS**. Case mới chỉ kiểm tra phản hồi 409, không thay đổi code sản phẩm.

## 2026-11-05 — Kiểm thử vận hành với PostgreSQL/Redis thật; chốt thiết kế MVP BLOCKED

- Đọc tiến độ và source hiện tại. Người dùng duyệt tạo schema test tạm bằng EnsureCreated; không chạy migration. Dựng riêng PostgreSQL 16/Redis 7 trên dedicated bridge, tmpfs, random loopback ports; credentials ngẫu nhiên trong environment. Guard exact ID/cluster/db/network/port trước test DDL/fixtures; các container cũ không đổi, tài nguyên tạm đã cleanup.
- Backend chỉ sửa test harness: `tests/AICOS.Services.IntegrationTests/TestKit.cs`; thêm `OperationalTestTarget.cs`, `StaffOperationsInfrastructureTests.cs`, `scripts/Test-StaffOperationsInfrastructure.ps1`. Không sửa business code hoặc Payment/Bill.
- Kiểm thử cuối: infrastructure 7 PASS/0 FAIL/0 SKIP, PostgreSQL pg_locks contention + Redis transport thật; regression Backend 216 PASS/0 SKIP. Redis live reconnect PASS, mất event khi Kitchen offline vẫn FAIL theo yêu cầu recovery. Fault-injection timeout là mất response sau commit, chưa test proxy/network kill thật. Lần đầu thiếu cấu hình 7 SKIP; lần thực thi đầu 5 PASS/2 FAIL do fixture/port harness, đã sửa và chạy lại PASS.
- Flutter analyzer 0 issues; 18 tests liên quan PASS; Dart format 195 file 0 thay đổi. Không chạy lại full Flutter vì không đổi Dart; 149 full tests là kết quả lịch sử.
- Tài liệu mới `docs/STAFF_OPERATIONS_INTEGRATION_TEST_RESULTS.md`; mở rộng `docs/SERVING_MULTI_STAFF_AND_RECOVERY_DESIGN.md`, cập nhật `docs/STAFF_ORDER_OPERATIONS_PROGRESS.md`. Backend có bản tương ứng và evidence `docs/STAFF_OPERATIONS_INFRASTRUCTURE_RUN.md`.
- Serving từng món, exclusive claim, sửa/hủy sau submit, occupied merge, outbox/inbox vẫn BLOCKED; đã mô tả dữ liệu/API/state/RBAC/migration/Web impact/test/MVP, chưa triển khai. Không main DB, migration, deploy hoặc commit/push.
## 2026-11-05 — Thiết kế P0 Kitchen admission recovery, chưa code nghiệp vụ

- Đọc báo cáo integration, thiết kế trước và source publish/subscribe/POS/QR/pickup/Kitchen consumer, unique index/operation lock/audit/security hiện tại.
- Tạo `docs/KITCHEN_ORDER_ADMISSION_RECOVERY_P0_DESIGN.md`: root cause có source evidence; so sánh Outbox/Inbox/Reconciliation/Streams; đề xuất PostgreSQL outbox + scoped internal HTTP ACK + shared idempotent admission + reconciliation. Bao gồm schema, DTO/API, workers, retry/lease/fencing, terminal/hold policy, ảnh hưởng Web, rollback, test nghiệm thu và thứ tự triển khai.
- SQL mới chỉ để review trong Backend: `docs/proposals/kitchen-recovery/01_ordering_expand.sql`, `02_kitchen_expand.sql`; 3 bảng và 1 cột nullable, không thực thi. Chưa tạo EF migrations. Không thay đổi business code, Payment/Bill, Docker/container, database hoặc credentials.
- Cập nhật tiến độ, mục lục và liên kết thiết kế. Recovery thực tế còn FAIL theo kết quả integration trước; tests/SQL/implementation cho giải pháp mới NOT RUN. Không deploy/commit/push.
- Kiểm tra tài liệu/SQL: diff whitespace và quét tĩnh không có DML/destructive/GRANT PASS; SQL PostgreSQL syntax/apply/rollback và acceptance recovery mới NOT RUN. Mobile formatter 195 file không đổi, analyzer 0 issues, 10 repository mock tests PASS theo AGENTS.md; không chứng minh giải pháp recovery đã chạy.

## 2026-11-06 — Nâng menu thật lên 50 món

- Thêm 22 món vào tenant local aicos-cashier-local qua API Menu, giữ nguyên 28 món cũ; tổng 30 đồ uống, 15 đồ ăn/bánh, 5 combo trong 6 danh mục. Publish tại 3 chi nhánh: 50 món/chi nhánh, changed=66. Chạy lại initializer changed=0, không trùng món.
- API GET thật xác minh cả 3 chi nhánh: 50 ID duy nhất, khả dụng/giá dương, 32 nhóm topping không giới hạn 2 lựa chọn, required Single groups có đúng 1 default. Preview options 0 món cần thay đổi.
- Backend: sửa docs/fixtures/local-staff-menu.psd1, scripts/Initialize-LocalStaffMenu.ps1, scripts/Expand-LocalStaffMenuOptions.ps1; dữ liệu tiếng Việt UTF-8 BOM, validation fixture/cú pháp PASS. Không sửa business API hoặc migration.
- Tài liệu: docs/MENU_50_PRODUCTS.md ở cả hai repo, docs/README.md và docs/MENU_AND_GUEST_COUNT.md; Backend docs/LOCAL_MENU_FIXTURES.md có liên kết cập nhật.
- Bật container hiện có PostgreSQL/Redis/Identity/Menu/Gateway với migrations=false để gọi API; không recreate/khởi động các service khác hoặc thay volume. Credential DPAPI không ghi Git/log, session đã logout. Không đổi UI/Demo Mode, Payment/Bill, deploy hoặc commit/push.
- Kiểm tra Mobile: formatter 195 file không đổi; analyzer 0 issues; menu_food_combo_test.dart 2 PASS (HTTP mock). Kiểm tra API menu thật 3 chi nhánh được thực hiện riêng, không coi mock test là kiểm thử PostgreSQL.

## 2026-11-06 — Sửa đường kết nối USB Mobile → Gateway local

- Gateway và các service main đang chạy; máy tính GET /health/live trả 200, route Identity /auth/me trả 401 đúng khi chưa đăng nhập. Gateway chỉ publish cổng 8081 trên loopback.
- Điện thoại 506e58f8 đã authorized nhưng adb reverse --list ban đầu rỗng. App mặc định gọi http://127.0.0.1:8081 nên thiếu chuyển cổng thì gọi localhost của điện thoại.
- Thiết lập adb -s 506e58f8 reverse tcp:8081 tcp:8081; xác minh mapping UsbFfs tcp:8081 tcp:8081. GET /health/live từ Android bằng toybox nc sau sửa trả HTTP 200 và Healthy. Không tự đăng nhập hoặc thay dữ liệu Backend.
- Terminal không có adb trong PATH; README.md bổ sung cách gọi platform-tools/adb.exe bằng LOCALAPPDATA. Rút USB/reboot/đổi thiết bị cần thiết lập lại mapping.
- Không sửa Dart/Gradle/API/database, không restart container hoặc deploy/commit/push. Kiểm tra là HTTP thực qua thiết bị; không chạy lại unit tests cho thay đổi tài liệu.
## 2026-11-07 — Tự chuẩn bị kết nối Backend trước chạy Mobile

- Lỗi lặp lại: Gateway/Identity vẫn phản hồi nhưng adb reverse --list trên điện thoại authorized 506e58f8 lại rỗng. Chưa có bằng chứng thao tác cụ thể làm mất mapping; flutter run trực tiếp không tự thiết lập mapping.
- Thêm scripts/run-local.ps1: tìm SDK/adb từ local.properties, kiểm tra Gateway và Identity branches GET, kiểm tra thiết bị authorized, reverse+verify 8081 rồi chạy Flutter với đúng API mode/base URL. PrepareOnly phục vụ việc nối lại cổng hoặc IDE, không launch app.
- Thêm .vscode/tasks.json và preLaunchTask/toolArgs cho debug config AICOS-Mobile; profile/release giữ nguyên. README.md chuyển hướng dẫn chạy local chính sang runner; thêm docs/LOCAL_BACKEND_CONNECTIVITY.md với nguyên nhân, lệnh và giới hạn.
- Kiểm tra thực tế: parser PowerShell/JSON configs PASS; PrepareOnly trên điện thoại thật PASS; mapping xác minh PASS; Android GET /health/live trả HTTP 200 Healthy. Không khởi chạy thêm phiên Flutter hoặc F5, không tuyên bố IDE E2E đã chạy.
- Không sửa Dart/UI, Gradle, Firewall, cấu hình Backend/DB; không restart/recreate container, migration, deploy hoặc commit/push.
- Kiểm tra Mobile sau thay đổi workflow: formatter 195 file không đổi, analyzer 0 issues, 4 login/branch mock tests PASS. Kiểm tra HTTP thật từ điện thoại được ghi riêng.

## 2026-11-30 — Customer đặt trước, đến chi nhánh nhận món (R0 + Demo + đọc thật)

- R0: đọc source Backend `main` 5cfea68 (PickupOrderEndpoints, PickupSlotEndpoints, PickupOrderExpiryWorker, OrderDeliveryEndpoints, Payment `OnlinePaymentCreation`/`OrderChecks`, Kitchen admission/queue, thông báo) và Mobile; tạo `docs/CUSTOMER_PICKUP_PREORDER_PLAN.md`, `docs/CUSTOMER_PICKUP_API_MAPPING.md`, `docs/CUSTOMER_PICKUP_IMPLEMENTATION_PROGRESS.md`. Phát hiện 6 khoảng trống Backend (slot cần đăng nhập, idempotency không gắn payload, advisory lock không ổn định giữa tiến trình, giờ mở cửa theo cấu hình chung, expiry bỏ qua QR đang PENDING, đơn hẹn xa vào hàng pha ngay); chưa sửa Backend.
- Mobile: thêm luồng "Đặt trước đến lấy" (chi nhánh, menu/tùy chọn, giỏ riêng, chọn giờ, xác nhận, chi tiết đơn, nhóm "Đặt trước / Mang về" ở tab Đơn hàng). Demo tương tác đủ (slot, đầy, khóa, mất ACK, thanh toán thử, hết hạn, no-show). Main API chỉ đọc slot và đơn của tôi; tạo đơn/thanh toán/hủy tắt cho đến khi duyệt chính sách tiền.
- Không migration, không seed, không deploy, không đụng `aicos-main`, không commit/push. Kiểm thử: xem `CUSTOMER_PICKUP_IMPLEMENTATION_PROGRESS.md` mục 3.

## 2026-12-01 — Windows Cashier/Barista: D0–D2 (runner, shell, hai workspace Demo responsive)

- Worktree sạch `feature/windows-cashier-barista` từ `origin/main` cc8c97a (Backend main 128a21d chỉ đọc). Cây chính và WIP không bị đụng.
- D0: ma trận tái sử dụng và phạm vi file trong `docs/WINDOWS_DESKTOP_PROGRESS_D0_D2.md`. Phát hiện: `SignalRKitchenRefreshChannel` chỉ join `JoinPosGroup` (KDS cần `JoinKitchenGroup`, D5); `CustomerReceiptPrinter` chỉ Android.
- D1: bật `flutter config --enable-windows-desktop`, sinh `windows/` (15 tệp), `.metadata` thêm mục windows. Không có plugin native nào cho Windows; đồ thị import của `lib/main_desktop.dart` (86 tệp) chỉ dùng flutter và http. Ban đầu build/run Windows BLOCKED vì thiếu workload C++. **02/12:** theo yêu cầu của người dùng đã cài workload *Desktop development with C++* vào VS 2022 (sau khi chuyển 11 thư mục cache VS hỏng sang `Packages_corrupt_20261202`); `flutter doctor` sạch, `flutter build windows` debug và release PASS, bản release mở được cửa sổ và hiện đúng màn đăng nhập ở 4 cỡ cửa sổ (125% DPI). Hai workspace chưa thao tác tay trên Windows.
- D2: `lib/main_desktop.dart`, `lib/desktop/`, `lib/widgets/desktop/`. Đăng nhập chi nhánh/tài khoản (Demo và Main qua `MainIdentityRepository`), workspace theo vai trò, đăng xuất có xác nhận, hết phiên về đăng nhập. POS Demo (bàn, menu, giỏ, gửi đơn đến Bar, thu tiền mặt Demo) và KDS Demo (tiếp nhận, hoàn thành có xác nhận, 409, lọc bàn, lỗi/Thử lại) dùng bố cục 3 lớp theo chiều rộng 960/1280; trạng thái giữ qua resize. Phiên Main hiện "chưa nối API thật", không dùng dữ liệu Demo.
- Kiểm tra: `flutter analyze` 0 issue; `flutter test --dart-define=AICOS_MAIN_API=false` 1486 PASS / 10 SKIP / 0 FAIL ở D0–D2; sau D3 là 1500 PASS / 10 SKIP / 0 FAIL (88 test mới trong test/desktop, gồm ma trận 5 cỡ cửa sổ × 3 text scale × 3 màn). Kiểm chứng đột biến 3 chỗ (chân giỏ, khóa gửi đơn, khóa nhấp đúp KDS) đều làm test FAIL, đã hoàn nguyên. Đây là widget test, **chưa phải Windows E2E**; chưa chụp ảnh Windows hay kiểm DPI.
- Chưa commit/push, deploy, đổi database hoặc đụng aicos-main.

## 2026-12-02 — Windows Barista/KDS (D3): hàng chờ pha chế trên API thật

- Tách `KdsSource` (Demo/Main); `MainKdsSource` dùng lại `MainBaristaRepository`, `BaristaTicketRepository`, `updateKitchen`, `MainCupServingRepository`. Phiên Main mở hàng chờ thật cho Barista/Manager; Cashier Main vẫn "chưa nối API thật" (D4).
- Tiếp nhận có `Idempotency-Key` và expectedStatus/cycle; mất ACK khóa mọi lệnh và chỉ cho gửi lại đúng yêu cầu cũ; 409 giải thích và đọc lại; 401 về đăng nhập; phiếu hủy/khóa phục hồi bị chặn; ly (CupV1) có Bắt đầu/Hoàn thành kèm version; quá 30 phiếu có "Tải thêm".
- Phát hiện: `BaristaTicketRepository.retry()` xóa thông báo 409 do `refresh()` chạy sau; desktop tránh bằng lệnh nhận phiếu riêng. Mobile chưa sửa.
- Sửa UI: sidebar giãn hết chiều cao (Row căn giữa làm sidebar trôi xuống), chip viền nhạt, tiêu đề cửa sổ "AICOS Quầy".
- Test: test/desktop thêm 14 test KDS thật (đã kiểm chứng đột biến: đổi key khi retry làm test đỏ). Chưa chạy Backend thật, chưa Windows E2E, không đụng aicos-main/DB, không commit/push.

## 2026-12-02 — Windows Thu ngân (D4a): Trang chủ + Bàn trên API thật, chỉ đọc

- `DesktopCashierController` bọc `CashierDashboardController` hiện có và đọc sơ đồ bàn, phiên, Bill của bàn đang chọn (`/payments/bills?sessionId=`, kiểm tra khớp phiên/chi nhánh/bàn). Giao diện: Trang chủ (ca, khoản thu, Bill chờ, hoạt động) và Bàn (sơ đồ + chi tiết Bill), bố cục theo chiều rộng; trạng thái giữ qua resize.
- Chỉ GET: không tạo Bill/đơn/thanh toán/ca. Lỗi 401/403/404/503, bàn không phiên, billing.empty đều có thông báo.
- Test: 15 test mới với API giả (kiểm tra không có request ghi, resize, text scale 1.6); toàn bộ 1515 PASS / 10 SKIP / 0 FAIL, analyze sạch. Chưa chạy trên Backend thật, chưa Windows E2E; không đụng aicos-main/DB, không commit/push.

## 2026-12-02 — Windows Thu ngân (D4b-1): gọi món thật tại bàn

- `DesktopOrderController` + mục "Gọi món": menu thật của chi nhánh, giỏ (CreateOrderController), gửi bằng `submitCart` với Idempotency-Key theo giỏ và `expectedSessionId` khi bàn đã có phiên. Mất phản hồi khóa giỏ; chỉ gửi lại đúng đơn cũ, kiểm tra bill bàn, hoặc bỏ khóa có xác nhận. 4xx giữ giỏ và giải thích; 401 về đăng nhập.
- `PosMenuPanel` nhận `CreateOrderController` (Demo và Main dùng chung, danh mục Backend, trạng thái tải/lỗi); `PosCartLine` dùng chung có `locked`.
- Nút "Gọi món" chuyển lên đầu chi tiết bàn vì bị che ở cửa sổ thấp.
- Test: 18 test mới (API giả có idempotency; đột biến khóa giỏ và key đều làm test đỏ); toàn bộ 1533 PASS / 10 SKIP / 0 FAIL, analyze sạch. Chưa gửi đơn thật, chưa Windows E2E; không đụng aicos-main/DB, không commit/push.

## 2026-12-02 — Windows Thu ngân (D4b-2a): thu tiền mặt trên Bill bàn và ca thu ngân (tắt mặc định)

- `DesktopPaymentController` (dùng lại `MainSessionBillRepository`, `MainCashPrecheckRepository`, `MainCashierShiftRepository`) + hộp thoại số tiền/ca + vùng thanh toán dưới bill. Cờ `AICOS_DESKTOP_PAYMENTS` (mặc định tắt). Thu tiền mặt: precheck ca, tick "đã nhận đủ", đọc lại bill (fingerprint/tổng phải khớp), POST có Idempotency-Key; mất phản hồi khóa việc thu của bàn đó, chỉ gửi lại đúng yêu cầu cũ hoặc kiểm tra bill. Mở/kết ca có yêu cầu idempotent tương tự.
- Chi tiết bàn: vùng cuộn + chân ghim chứa Gọi món/Thu tiền mặt.
- Test: 21 test mới (API giả có idempotency; hai đột biến tiền đều làm test đỏ); toàn bộ 1554 PASS / 10 SKIP / 0 FAIL, analyze sạch, build release PASS. Chưa thu tiền thật, chưa Windows E2E, chưa có recovery qua restart; không đụng aicos-main/DB, không commit/push.

## 2026-12-02 — Windows D5a: sổ khôi phục qua khởi động lại (tiền mặt, ca, đơn)

- `RecoveryJournal` (tệp trong %LOCALAPPDATA%, ghi nguyên tử + checksum, tệp hỏng được cách ly): yêu cầu được ghi **trước khi gửi**, xóa khi có đáp án dứt khoát; ghi sổ lỗi thì không gửi. Không có mật khẩu/token/QR bàn trong sổ.
- `DesktopPaymentController` tự gửi lệnh tiền mặt và ca (bỏ `MainSessionBillRepository`/`MainCashierShiftRepository` ở đường ghi vì key riêng tư không ghi sổ được); `DesktopOrderController` ghi sổ trước khi `createOrder`. Banner khôi phục: Kiểm tra với Backend (chỉ đọc) / Gửi lại đúng yêu cầu cũ / Bỏ sau khi kiểm tra; bill đổi thì yêu cầu cũ bị vô hiệu; chặn tạo yêu cầu trùng cho cùng phiên/bàn/ca.
- Mở app chỉ đọc sổ, không gửi gì. Test: 22 test mới (đột biến tự gửi lại và bỏ ghi trước đều làm test đỏ); toàn bộ 1576 PASS / 10 SKIP / 0 FAIL, analyze sạch, build release PASS, bản release mở được cửa sổ. Chưa chạy Backend thật, chưa kill tiến trình thật trên Windows; không đụng aicos-main/DB, không commit/push.

## 2026-12-02 — Windows D5b: realtime, nối lại, polling dự phòng, sleep/wake

- `SignalRRealtimeLink` (JoinKitchenGroup cho Pha chế, JoinPosGroup cho Thu ngân, vào lại nhóm sau khi nối lại) và `RealtimeCoordinator`: gộp gợi ý thành một lần đọc, polling dự phòng 60 s/15 s, nối lại lùi thời gian, dừng khi thu nhỏ cửa sổ và đọc ngay khi quay lại, phát hiện sleep/wake bằng khoảng trễ nhịp đồng hồ. `refreshLive` đọc im lặng ở KDS và Thu ngân. Chip trạng thái kết nối kèm giờ cập nhật.
- Chỉ đọc: nối lại/wake/gợi ý không bao giờ gửi lệnh hay phát lại yêu cầu trong sổ khôi phục. Test: 19 test mới (đột biến wake và tạm dừng đều làm test đỏ); toàn bộ 1595 PASS / 10 SKIP / 0 FAIL, analyze sạch, build release PASS, bản release mở được. Chưa nối SignalR thật, chưa Windows sleep/wake thật; không đụng aicos-main/DB, không commit/push.

## 2026-12-02 — Windows D4b-2b: thu QR payOS và chuyển khoản (tắt mặc định)

- `DesktopPaymentController` tổng quát hóa lệnh trên bill (tiền mặt, chuyển khoản, tạo QR) qua sổ khôi phục; thêm `pollQr` (hỏi Backend mỗi 5 s), `queryQr`, `cancelQr`, `transferQr`. UI: nút Chuyển khoản và Tạo QR payOS, hộp thoại xác nhận chuyển khoản có tick "đã thấy tiền", panel QR chờ (mã ngân hàng do Backend trả về, hết hạn, đối soát, hủy). Không vẽ đường dẫn thanh toán thành QR ngân hàng; chỉ Backend xác nhận đã thanh toán.
- `PendingKind` thêm `transfer` và `qrCreate`; khôi phục sau restart kiểm tra bằng đọc bill. Hộp thoại dùng QR trong khung cố định (QR dùng LayoutBuilder làm AlertDialog lỗi).
- Test: 25 test mới (đột biến vẽ link thanh toán thành QR và bỏ tick đều làm test đỏ); toàn bộ 1620 PASS / 10 SKIP / 0 FAIL, analyze sạch, build release PASS, bản release mở được. Chưa thử payOS thật, chưa Windows E2E; không đụng aicos-main/DB, không commit/push.

## 2026-12-02 — Windows D6: preview K80, in qua Backend, đóng gói

- Biên lai: nút Xem tạm tính/hóa đơn K80 ở chi tiết bàn (dùng lại `SessionEstimateDocument`, `SessionPaidInvoiceDocument`, `CustomerReceiptPaper`); sao chép HTML; in qua giao diện `DesktopReceiptPrinter` (mặc định không có adapter, kết quả chỉ `unavailable`/`handedOff`, không bao giờ "đã in"). Mỗi lần xuất đọc lại bill. Đánh giá 4 phương án máy in, chưa chọn, chưa có máy.
- Pha chế: danh sách print job theo Backend, xem trước, yêu cầu tem và in lại qua Backend (Idempotency-Key, khóa khi mất phản hồi, xác nhận rủi ro job chưa xác minh); app không đánh dấu đã in.
- Đóng gói: `scripts/Build-WindowsBundle.ps1` (build, chép cả thư mục, DLL runtime kèm theo, quét phụ thuộc bằng dumpbin, SHA256, zip, chạy thử từ bản sao với môi trường tối thiểu). Bản `-Demo` 29,8 MB PASS trên máy này; chưa thử máy Windows sạch.
- Test: 19 test mới (13 biên lai, 6 in Pha chế; đột biến "đã in xong" và bỏ confirmUnknownRisk đều làm test đỏ); toàn bộ 1639 PASS / 10 SKIP / 0 FAIL, analyze sạch, bundle `-Demo` PASS lần cuối sau khi sửa chân ghim. Chưa máy in thật, chưa Windows sạch; không đụng aicos-main/DB, không commit/push.

## 2026-12-02 — Windows: đơn mang về

- Mục *Mang về* trong Cashier: danh sách + tóm tắt + chi tiết (đối soát), tạo đơn mang về (tên khách, Idempotency-Key theo giỏ, ghi sổ trước khi gửi), thu tiền mặt/chuyển khoản theo đơn qua `/payments/transactions/cash|transfer` (cash-precheck cho tiền mặt, `prepare` của repository Mobile, kiểm phản hồi khớp), giao món (đọc lại đơn sau khi gửi). Mất phản hồi/khởi động lại dùng chung sổ khôi phục (`takeawayCash`/`takeawayTransfer`): kiểm tra = đọc đơn, gửi lại đúng key+body, bỏ sau xác nhận.
- Test: 42 test mới (đột biến: ghi sổ, precheck, so số tiền, 409, phản hồi sai, mất phản hồi, chuyển khoản qua precheck). QR payOS cho đơn mang về chưa làm. Chưa Backend thật; không đụng aicos-main/DB, không commit/push.

## 2026-12-02 — Windows: đơn của phiên, giao món bàn, kết thúc phiên

- Chi tiết bàn có mục *Đơn của phiên* (đọc `orders?tableId` lọc theo phiên), nút *Giao món* cho đơn Ready (xác nhận, đọc lại sau khi gửi), nút *Kết thúc phiên* chỉ bật khi Backend trả `canClose` (dùng `MainSessionBillRepository`, xác minh cả hai service đã đóng). Không ghi sổ khôi phục (không chuyển tiền, lặp lại an toàn).
- Test: 27 test mới, 4 đột biến làm test đỏ. Phát hiện khi kiểm Backend thật: đơn S14 tạo từ app Windows, thu QR rồi hủy (payOS xác nhận nhả bill) và thu tiền mặt đều khớp Payment/Ordering/Reporting; phiên S14 còn mở do app chưa có nút đóng (nay đã có). Không đụng cơ sở dữ liệu.

## 2026-12-02 — Windows: hủy cả đơn của bàn

- Nút *Hủy đơn* trong *Đơn của phiên* + hộp thoại dùng `MainOrderCancellationRepository`: Backend quyết định, lý do 5–250 ký tự, xác nhận, key + body giữ đến khi có phản hồi, chỉ kiểm tra/tiếp tục yêu cầu cũ. 19 test (3 đột biến đỏ). Chưa Backend thật, không commit/push.

## 2026-12-03 — Windows: Hóa đơn, Ca thu ngân, Thông báo; sửa tên khách ở Mang về

- 3 mục chỉ đọc mới trong Cashier (mục 19). Sửa: tên khách ở danh sách Mang về lấy từ từng đơn (danh sách Backend không có ghi chú). 39 test mới. Đổi mật khẩu không làm: Mobile cũng không có. Chưa Backend thật, không commit/push.

## 2026-12-03 — Windows: khôi phục thư mục runner (lần 3)

- `windows/` lại mất 11 file runner mẫu (nguyên nhân chưa rõ, `windows/` chưa được commit). Tạo lại bằng `flutter create --platforms=windows --no-pub .` (main.cpp, Runner.rc, windows/CMakeLists.txt, .metadata giữ nguyên), 18 file, sao lưu ngoài worktree; build bundle PASS, analyze sạch, 1766 test đạt. Chi tiết và danh sách commit ở mục 20 của tài liệu tiến độ. Không commit/push, không đụng aicos-main.

## 2026-12-04 — Windows: hủy bớt món và giảm giá phiên

- Hộp thoại hủy bớt món (từ *Hủy đơn*) và hộp thoại giảm giá (nút ở chân chi tiết bàn), dùng repository và form của Mobile; key + body giữ đến khi có phản hồi; chỉ kiểm tra/tiếp tục yêu cầu cũ. 39 test mới, 8 đột biến đỏ. Thư mục `windows/` lại mất 11 file runner (lần 4): khôi phục từ bản sao lưu `%LOCALAPPDATA%\AICOS\private-backups\windows-runner-20261203` và đặt thuộc tính chỉ đọc. Chưa Backend thật, không commit/push.

## 2026-12-04 — Windows: giao diện theo mẫu (khung + Trang chủ)

- Thanh bên nâu với các mục Cashier, tiêu đề (chào, chip ca, kết nối, tải lại, chuông có số), Trang chủ 4 thẻ + thao tác nhanh + bảng đơn cần xử lý + biểu đồ theo giờ + hoạt động. 40 test mới, 3 đột biến đỏ. Nhãn "Tổng thu đã xác nhận" thay "Tổng doanh thu". Giai đoạn 3 (Báo cáo, Lịch sử giao dịch, Cài đặt, gộp Bán hàng) chưa làm. Chưa Backend thật, không commit/push.

## 2026-12-04 — Windows: trang Bán hàng theo mẫu

- Sơ đồ bàn / Bán hàng; thanh bàn và phiên; menu dạng lưới ảnh; đơn của phiên với đơn đã gửi và tiến trình; nút Gửi Barista / In phiếu tạm tính / Quay lại sơ đồ bàn; responsive nhiều tầng (thấp, chữ lớn). 21 test mới. Không có Lưu đơn, mã giảm giá (xem mục 23). Chưa Backend thật, không commit/push.

## 2026-12-04 — Windows: hoàn thiện panel "Đơn hàng của phiên bàn"

- Ô chọn đơn "Đơn #mã" ở đầu panel; thanh 4 bước có đường nối và giờ từng bước (`MainOrder.readyAt` mới); sửa tùy chọn dòng giỏ; tổng phiên (tạm tính, giảm giá, tổng sau giảm giá). Tách `sent_order_card.dart` và `session_totals_card.dart` khỏi `order_cart_panel.dart`. 8 test mới; đột biến (giờ sai bước, tổng lấy nhầm tạm tính, đường nối lệch) đều làm test đỏ. Chưa Backend thật, không commit/push.

## 2026-12-04 — Windows: mục Báo cáo

- Mục *Báo cáo* (khoản thu đã xác nhận theo khoảng ngày, tối đa 93 ngày, lọc phương thức, biểu đồ theo giờ/ngày, danh sách giao dịch, ghi rõ khi chỉ có 100 giao dịch gần nhất). Dùng lại API và kiểm tra của Mobile, chỉ đọc. 29 test mới, 7 đột biến đều làm test đỏ. Chưa Backend thật, không commit/push.

## 2026-12-04 — Windows: mục Lịch sử giao dịch

- Mục *Lịch sử giao dịch*: từng khoản thu đã xác nhận gom theo ngày Việt Nam, tìm theo mã tham chiếu hoặc số tiền, chi tiết + sao chép mã; dùng chung dữ liệu và khoảng ngày với *Báo cáo* (không có API tìm giao dịch toàn chi nhánh, tối đa 100 giao dịch gần nhất mỗi khoảng, nói rõ trên màn hình). Tách `report_filters.dart` dùng chung. 25 test mới; 6 đột biến đều làm test đỏ (một đột biến sống sót đã được bổ sung test). Chưa Backend thật, không commit/push.

## 2026-12-05 — Windows: Sơ đồ bàn theo mẫu

- Header + 3 thẻ (bàn đang mở, giao dịch, thu đã xác nhận), tab khu vực, chú thích 5 màu, mặt bằng 2D từ `positionX/Y` + `facilities` (bàn chưa đặt vị trí không bị ẩn, khu không tọa độ tự hiện lưới), chi tiết bàn 3 tab (Tổng quan, Chi tiết đơn, Lịch sử thao tác từ dữ liệu có giờ), cụm nút với menu *Thanh toán ▾* (giữ nguyên luồng tiền mặt/QR/chuyển khoản), *Xem chi tiết Bill*, in tạm tính/hóa đơn K80, *Đóng phiên*. Tách widget vào `lib/widgets/desktop/`, logic thuần vào `lib/desktop/table_*.dart`. Model có thêm trường tùy chọn (`positionX/Y`, `facilities`, `billRequestedAt`, `methodLabel`). Test mới `desktop_tables_test.dart`, ma trận 5 cỡ × chữ 1.0/1.3/1.6; test cũ cập nhật theo menu/tab mới. Chưa Backend thật, chưa so ảnh mockup, không commit/push.
