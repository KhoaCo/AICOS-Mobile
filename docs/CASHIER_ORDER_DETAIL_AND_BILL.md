# Cashier Order Detail và Session Bill — 2026-11-14

## Cập nhật UI 17/11/2026

Tiếp tục QR: `SessionQrPaymentScreen` chỉ đọc/poll proof, không xác nhận tiền hoặc đóng phiên; có action xem lại QR trên Bill. Flutter QR E2E cô lập PASS trong runner 58 PASS/3 BLOCKED, giữ Mock-only và khóa QR Mang về. Xem `SESSION_QR_PAYMENT_PROGRESS.md` và đề xuất `TAKEAWAY_QR_CONTRACT_REVIEW.md`.

Session Bill giữ route/repository hiện có, dùng header AICOS nâu và một card dòng món theo quote Backend. Trạng thái bàn tách khỏi thanh toán. Trang `BillPaymentScreen` dùng chung Dine-in/Mang về, chỉ Cash/QR, không thẻ ngân hàng. Cash Precheck trước form; retry giữ key cũ; không tự PAID/đóng phiên. Split mặc định ẩn khi chưa có capability; không mở Item Transfer V2. Xem [chi tiết thay đổi và giới hạn QR](CASHIER_BILL_PAYMENT_UI.md) và kết quả cuối tại `IMPLEMENTATION_LOG.md`. Các blocker/lịch sử bên dưới thuộc checkpoint cũ.

## Phạm vi

Giữ màn hình và theme AICOS, Demo Mode, luồng Barista/Staff. Không deploy, bật SessionBilling ở runtime, apply migration vận hành hoặc commit/push trong task này.

## Những phần đã sửa

- Chi tiết đơn tại bàn giữ `tableSessionId` từ Ordering và mở màn Session Bill hiện có. Không đọc lịch sử/settlement theo từng order để kết luận thanh toán Dine-in. Giá trị lượt gọi món chỉ là tham khảo.
- Nếu bàn đã mở phiên mới, không dùng Bill của phiên mới cho đơn cũ. Chỉ cho xem hóa đơn PAID của đúng phiên cũ khi Payments xác minh được; trường hợp khác báo lỗi an toàn.
- Session Bill có danh sách lượt gọi món, mở rộng món, lịch sử giao dịch, tiền mặt nhập số tiền/chọn nhanh/tiền trả lại và xác nhận đã nhận đủ tiền. Sau PAID ẩn thao tác tạo thanh toán mới.
- PAID không mất chỉ vì kiểm tra điều kiện đóng phiên bị lỗi. Lỗi đóng phiên được hiển thị riêng và chặn đóng cho đến khi Backend xác minh lại.
- Retry Bill giữ cùng body/key và ràng buộc tài khoản thu ngân ban đầu. Takeaway ưu tiên xác minh request cũ sau timeout thay vì tạo giao dịch mới.
- Takeaway dùng Cash API hiện có. Tạm tính và hóa đơn PAID là bản xem trước từ Order + settlement + giao dịch thật, kiểm tra số lượng/đơn giá/tổng tiền/scope. Không gọi GET receipt cũ vì endpoint đó tăng bộ đếm in.
- Bản cho khách không có “Còn phải thu”. Tên thu ngân được lấy qua Identity khi có quyền; thiếu tên hiển thị chưa xác minh, không tự bịa tên.
- Tách form thu tiền, action bar, lịch sử, preview và điều hướng theo trách nhiệm trong `lib/widgets/billing/`, `lib/services/`, `lib/navigation/`.

## API và mức hỗ trợ

| API | Trạng thái và mục đích |
| --- | --- |
| GET `/orders/{id}` | Giữ nguyên, đọc món và `tableSessionId` |
| GET `/payments/bills?sessionId=...` | Bill Dine-in duy nhất, Backend là nguồn trạng thái |
| POST `/payments/bills/{id}/payments/cash` | Đã nối, bắt buộc nhận đủ tiền và idempotency |
| POST `/payments/bills/{id}/payments/qr` | Đã nối khi Backend cho phép; hiện provider Bill chỉ hỗ trợ Mock test |
| GET `/payments/bills/{id}/invoice` | Chỉ hiển thị snapshot PAID/CLOSED đã xác minh |
| GET `/payments/bills/{id}/history?sessionId=...` | API additive mới, Counter roles, đúng tenant/branch; tối đa 100 attempts và 100 event metadata, không trả journal payload |
| GET `/orders/qr/sessions/{id}/close-eligibility` | Kiểm tra đóng phiên, lỗi không phủ nhận bằng chứng PAID |
| POST `/orders/qr/sessions/{id}/close` | Backend kiểm tra lại; Mobile không tự giải phóng bàn |
| GET `/payments/transactions/?orderId=...&branchId=...&limit=50`, GET `/payments/orders/{id}/settlement` | Takeaway; không thay Bill Dine-in |
| POST `/payments/transactions/cash` | Takeaway Cash hiện có, cùng key khi retry |
| Bill theo `orderId` | Chưa có; không giả lập một session/Bill cho đơn mang về |

Đường dẫn trong bảng nằm dưới `/api/v1`. Đối chiếu path Takeaway chính xác trong `MainOperationsRepository` nếu Backend đổi contract.

## Phân quyền và an toàn

Mobile hỗ trợ tập roles SERVER + CASHIER mà không đổi vai trò để thu tiền; SERVER đơn thuần không được thu tiền. Backend Identity hiện vẫn dùng primary role; Cashier đã có quyền vận hành phục vụ. Task không tạo schema multi-role hoặc làm yếu authorization Backend.

Không tự tạo PAID, không có nút tự xác nhận QR. Khi feature/schema/machine contract chưa sẵn sàng, thông báo không khả dụng và chặn mutation. Mở Bill/history/preview không tạo Bill, thu tiền hoặc đánh dấu in thành công.

## Blocker trước vận hành

1. Hai migration Session Billing/five tables và ACL đã chuẩn bị trước đó chưa được duyệt/apply vào DB vận hành. Task không tạo migration mới.
2. SessionBilling vẫn OFF ở môi trường vận hành, cần rollout phối hợp Ordering/Payments/Kitchen, machine authentication và preflight riêng; không chỉ bật một cờ.
3. QR Bill ngân hàng thật chưa có provider xác minh; Mock chỉ chứng minh luồng test. Legacy QR cũng chưa có hợp đồng retry/verification tương đương Bill nên không mở luồng thu QR mới ở Takeaway.
4. Ledger Bill chưa đồng bộ Reporting/ca thu ngân. Không phát sự kiện thanh toán từng order để giả lập doanh thu vì có nguy cơ đếm trùng.
5. Bill theo orderId cho Takeaway chưa có, cần Backend design riêng nếu muốn hợp nhất hoàn toàn contract.
6. Chưa thử máy in thật hoặc E2E thao tác tay trên điện thoại. Preview/HTML copy không phải in thành công.

Kết quả kiểm thử cuối cùng ghi trong `IMPLEMENTATION_LOG.md` và báo cáo Backend `CASHIER_ORDER_DETAIL_AND_BILL.md`. Không dùng số test cũ để tuyên bố runtime đã mở thanh toán.
