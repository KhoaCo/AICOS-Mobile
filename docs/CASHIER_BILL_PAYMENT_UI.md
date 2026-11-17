# Bill Detail & Payment UI — 17/11/2026

Cập nhật QR tiếp theo: đã có trang theo dõi QR GET-only, mở sau tạo/mở lại attempt; Flutter QR qua Gateway/PostgreSQL/Redis thật **PASS**, toàn runner **58 PASS/3 BLOCKED**, Mock only. Xem `SESSION_QR_PAYMENT_PROGRESS.md` cho bằng chứng và `TAKEAWAY_QR_CONTRACT_REVIEW.md` cho phần cần duyệt. Bảng bên dưới giữ checkpoint Bill/Cash trước bước QR, không thay thế kết quả mới.

## Triển khai

- Giữ `SessionBillDetailScreen`, thêm header AICOS nâu/kem dùng chung và card danh sách món có ảnh, customization, ghi chú, số lượng, đơn giá/thành tiền. Lấy dòng món từ quote Bill khi Backend cung cấp; không định giá lại theo Menu. Giữ danh sách tất cả lượt gọi món và điều hướng xem Order.
- Trạng thái bàn và trạng thái thanh toán hiển thị riêng. Số tiền chưa có dữ liệu vẫn là chưa xác minh, không thay bằng 0.
- `BillPaymentScreen` dùng chung cho phiên bàn và Mang về, chỉ có **Cash/QR**. Không có thẻ ngân hàng. QR không được hỗ trợ thì disable rõ ràng; Mock hiển thị cảnh báo thử nghiệm.
- `CashCollectionForm` dùng lại cho trang mới và dialog cũ của Takeaway; gợi ý tiền động theo mức 10k/50k/100k, loại trùng, tối đa 100 triệu đồng. Tiền VND dùng số nguyên. Có checkbox nhận đủ tiền và khóa nút sau xác nhận để tránh pop hai lần.
- Cash Precheck chạy trước khi render form, có loading/lỗi/thử lại. Thiếu ca điều hướng màn mở ca hiện có, quay lại kiểm tra Backend lần nữa. Không suy diễn chính sách từ flag Mobile.
- Session Bill kiểm tra phiên, quote fingerprint và danh sách Order trước khi nhận lựa chọn; repository tiếp tục dùng idempotency key cũ khi kết quả chưa rõ. Backend vẫn là nơi xác minh Cash/QR, quyền, ca và concurrency.
- Takeaway tiếp tục prepare/settlement theo `orderId`, không tạo Bill/Session giả. Dine-in chỉ thu Bill tổng theo `sessionId`. PAID không tự đóng phiên.
- Split mặc định ẩn (`splitBillEnabled=false`), không kích hoạt group payment hoặc Item Transfer V2 khi chưa có capability được duyệt. Không bổ sung Backend contract trong task này.

## API tái sử dụng

| Luồng | API |
|---|---|
| Cash eligibility | GET `/api/v1/payments/cashier-shifts/cash-precheck` |
| Session quote | GET `/api/v1/payments/bills?sessionId=...` |
| Cash theo Bill | POST `/api/v1/payments/bills/{billId}/payments/cash` |
| QR theo Bill | POST `/api/v1/payments/bills/{billId}/payments/qr` |
| PAID/invoice/history | GET `/api/v1/payments/bills/{billId}/invoice`, `/history?sessionId=...` |
| Đóng phiên | POST `/api/v1/orders/qr/sessions/{sessionId}/close`; giữ xác minh settlement/phục vụ |
| Takeaway | POST `/api/v1/payments/transactions/cash`; prepare, GET settlement/history theo Order hiện có |

## Checkpoint kiểm thử Bill/Cash trước bước QR

| Kiểm tra cuối 17/11 | Kết quả |
|---|---|
| Flutter analyze / format / whitespace | PASS, 0 issues |
| Full regression (Demo flag, API clients inject riêng) | 368 PASS, 7 SKIP |
| Targeted Bill/Cash/Precheck/reference layout | 58 PASS, không cộng dồn với full suite |
| PostgreSQL/Redis/Gateway, Flutter Cash UI thật | 57 nhóm PASS, 3 BLOCKED; runner exit 0 |
| Dine-in Cash và Takeaway Cash UI | PASS, xác nhận một payment/receipt, đúng tiền thối/ca |
| QR Mock callback/duplicate/restart | Backend HTTP PASS; Flutter QR E2E NOT RUN |
| QR Takeaway mới / ngân hàng thật | BLOCKED / NOT RUN |
| Máy in, thiết bị thật | NOT RUN |

Ba blocker của suite: policy gross/net/refund/Manager, Identity chưa cấp tài khoản đa role SERVER+CASHIER thật, và tổng Bill toàn chi nhánh chưa có contract. Giữ BLOCKED, không giả JWT/doanh thu/nhóm thanh toán. E2E dùng cluster **7708822047128227881**; container vận hành giữ nguyên, stack test đã được dọn. Kết quả và lịch sử lần chạy lỗi/khắc phục đầy đủ trong Implementation Log.

Kết quả cuối cùng được ghi tại `IMPLEMENTATION_LOG.md`. Tests dùng MockClient là widget/repository integration, **không phải PostgreSQL E2E**. Live tests chỉ chạy khi runner cấp URL/credentials của stack cô lập; vẫn chặn port vận hành 8080/8081/5101.

Lệnh regression Demo: `flutter test --dart-define=AICOS_MAIN_API=false`. Các test API dùng repository/client được inject riêng, không thay bằng Demo. Analyzer: `flutter analyze`.

Chưa có contract QR mới cho Takeaway với bằng chứng xác minh/retry đầy đủ nên không mở lựa chọn QR đó. Không coi QR Mock là ngân hàng thật. Không bật SessionBilling, worker hoặc feature vận hành; không migration/ghi vào database chính, không commit/push/deploy.
