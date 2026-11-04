# Thu tiền mặt — Backend main và Staff Mobile

Ngày: 2026-11-04. Giữ UI/theme và Demo Mode; server chỉ nằm trong AICOS-BE.

## Cách sử dụng

1. Mở Đơn hàng → Chi tiết đơn, hoặc Chi tiết bàn → xem một lượt gọi món.
2. Cashier/Manager có thể chọn Tiền mặt khi đơn chưa trả tiền, không bị hủy/đóng,
   có số tiền dương và kết quả đối soát cho phép chuẩn bị thu tiền.
3. App đọc lại đơn, lịch sử giao dịch và đối soát. Nhập tiền khách đưa, xem tiền
   thừa, đánh dấu đã nhận đủ tiền rồi xác nhận. Không có thao tác tự thu tiền.
4. Chỉ hiển thị Đã ghi nhận tiền mặt sau khi nhận response hợp lệ từ API.
   Giữ số tiền khách đưa, tiền thừa, mã giao dịch và thu ngân từ dữ liệu thật.
5. App tải lại Order/settlement; không tự gán Paid hoặc đóng phiên. Khi trở về
   Chi tiết bàn, tải lại tổng tiền và phiên. Kết thúc phiên có kiểm tra riêng.

Nếu timeout/500, không thu lại tiền. App giữ nguyên mã yêu cầu và nội dung để
kiểm tra cùng xác nhận cũ. Không tự retry POST. Nếu đã ghi nhận tiền nhưng chưa
tải lại được Order, receipt được giữ và không mở thêm một lần thu tiền mới.
Thông tin đang chờ đồng bộ không được trình bày như đã đóng bill/in thành công.

## API và phân quyền

- GET /api/v1/payments/staff/capabilities: kiểm tra Cash v1/idempotency/block pending.
  BE cũ chưa có contract thì không gửi cash POST.
- POST /api/v1/payments/transactions/cash: orderId, branchId, amount, amountTendered;
  header Idempotency-Key ổn định cho một xác nhận. Lần đầu 201, replay hợp lệ 200.
- Response thêm optional amountTendered/change trong payment để lịch sử vẫn đọc
  được sau khi mở lại app. Dòng cũ không có dữ liệu thì không giả định tiền thừa.
- Không cho Barista thu tiền. BE kiểm tra lại tenant/branch/role, đơn và số tiền.
- 409 khi đã thanh toán, key dùng với nội dung khác, online còn chờ hoặc có bằng
  chứng provider đã nhận tiền cần đối soát. Pending online không bị hủy ngầm.
- QR vẫn bị khóa; không gọi simulate hoặc giả lập xác nhận nhận chuyển khoản.

## Tách code

- models/main_cash_payment.dart: xác nhận bất biến và kiểm tra receipt khớp đơn,
  branch, thu ngân, phương thức/trạng thái, số tiền và tiền thừa.
- repositories/main_cash_payment_repository.dart: contract, fresh preflight,
  request/response API và quyền. Không có EF/SQL/server trong Mobile.
- widgets/billing/main_cash_payment_dialog.dart: nhập tiền/xác nhận và dialog retry.
- widgets/billing/main_cash_receipt_card.dart: kết quả ghi nhận thật.
- MainPaymentHistory/MainOrderDetailView: phối hợp UI cũ, trạng thái và callbacks.
- MainOrderDetailScreen: state/điều hướng; MainTableDetailScreen refresh sau quay lại.
- MainBackendClient: thông báo lỗi tiền mặt bằng tiếng Việt, không lộ raw response.

BE bổ sung transaction/advisory locks theo tenant/order và cashier/request key,
retry đúng execution strategy; expiry/failure/cancel đọc lại dưới khóa để không ghi
đè tiền đã nhận. Request hash/tiền khách đưa lưu vào Description hiện có. Không có
migration, cột/index mới hoặc thay đổi contract cũ gây mất field.

## Kiểm thử và triển khai

- Formatter PASS; flutter analyze: 0 issues.
- Full Flutter suite: 139 PASS, không FAIL. HTTP MockClient, không phải E2E DB thật.
- Test mới: quyền/BE cũ/đơn hủy/đã trả/pending/đối soát, không tự retry, giữ key/body
  sau lỗi 500, receipt sai bị từ chối, nhập tiền/xác nhận ở 360/393/430px, UI retry.
- Full Backend suite: 448 PASS, 11 SKIP do chưa có env PG riêng trong lượt đó.
- Chạy riêng cả 11 PostgreSQL facts: 11 PASS, 0 SKIP. PG thật + HTTP handlers;
  directory Identity/Ordering, event bus và JWT vẫn là test doubles/test tokens.
  Bao gồm hai thu ngân đồng thời, cùng/khác key, cash/online, rollback, mất phản hồi
  commit, expiry/failure/cancel đua success và lưu tiền khách đưa/tiền thừa.
- PG test là container mới riêng aicos_cashflow_test, network riêng, dữ liệu RAM,
  random loopback port; guard cluster trước EnsureCreated và dữ liệu test. Không
  dùng PostgreSQL Windows, aicos_db, Gate D hoặc DB vận hành. Đã dọn tài nguyên
  do test tạo; không xóa volume hay dữ liệu đang sử dụng.
- Build/triển khai riêng aicos-main-payment. Migration/simulation vẫn false;
  health/ready 200, Cash v1 qua Gateway với đăng nhập Cashier thật PASS. Các container
  khác giữ nguyên ID/image/thời điểm chạy. Payment DB vẫn 0 rows / 92 cột trước-sau.
- Chỉ smoke GET trên runtime, không thu tiền giả vào đơn của người dùng. Chưa chạy
  bản Mobile trên thiết bị hoặc mutation E2E qua Redis và toàn bộ microservices.

## Giới hạn cần biết

Mã xác nhận chưa rõ kết quả giữ trong màn hình hiện tại; sau khởi động lại phải xem
lịch sử trước. Server vẫn khóa theo đơn để chặn thêm cash row. Không có transactional
outbox; tiền đã lưu nhưng event thất lạc có thể cần đối soát/gửi lại xác nhận cũ.
CashPaymentRecorded không được tuyên bố đảm bảo giao đúng một lần tới mọi consumer.

Không ngăn được khách chuyển tiền bên ngoài sau khi giao dịch online hết hạn/hủy;
tiền thật đến muộn phải được ghi nhận/đối soát, không giấu như chưa nhận. Hủy đơn ở
Ordering và thanh toán ở Payments không phải distributed transaction. QR thực tế,
test E2E đa service cô lập và outbox/reconciliation worker là các bước tiếp theo.

Không sửa Gradle, schema/ACL vận hành, migration, commit hoặc push.
Chi tiết BE: AICOS-BE/docs/CASH_COLLECTION_MAIN.md.
