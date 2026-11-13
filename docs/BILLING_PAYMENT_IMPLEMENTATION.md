> Cập nhật source Bill mới: [SESSION_BILL_INTEGRATION.md](SESSION_BILL_INTEGRATION.md). Các kết luận BLOCKED/API chưa có bên dưới thuộc checkpoint trước. Source Cash và QR test đã có; schema vận hành, QR ngân hàng thật và E2E toàn stack chưa được triển khai.

# Bill và Thanh toán mock

## P0 và xuất bản in — 2026-11-13

- Source BE đã chặn payment-only auto-close, pending replacement và thu lại từ
  local expiry/cancel chưa đối soát. Local expiry không phát failure để tự hủy đơn.
- API close-eligibility chỉ đọc đã nối Mobile; không mở khóa đóng phiên hoặc Cash/QR.
- Preview có xuất HTML bản tạm tính, có cột SL/đơn giá/thành tiền/tùy chỉnh/ghi chú.
  Escape text, không external assets/script, không số dư phải thu trên bản khách.
  Clipboard ACK không phải printer ACK. Không báo đã in hoặc tạo hóa đơn PAID.
- Chính sách: sau PAID phục vụ xong rồi đóng/mở phiên mới, không reopen để gọi thêm.
- Kết quả: Flutter 283 PASS/analyzer 0; BE 511 PASS/44 SKIP; PostgreSQL scratch
  13 PASS. Provider thật/máy in thật/full Bill E2E NOT RUN. Cash/QR bill-scoped và
  close used session vẫn chưa hoàn thành, không dùng Order aggregate thay Bill.

## Đối soát chỉ đọc và audit lại Backend — 2026-11-13

- Giữ UI Bill/khung món/preview đã hoàn thành. Tái dùng GET Payments settlement
  để thêm nút Kiểm tra giao dịch cho Cashier, tối đa 3 request đồng thời, kiểm tra
  lại đúng phiên/các lượt trước và sau đọc. Snapshot cũ khi dữ liệu đổi không còn
  được hiển thị như kết quả hiện tại.
- Pending/unresolved refunds/unknown được hiển thị thật theo dữ liệu trả về, không
  tạo hoặc thay QR, không cộng tiền thành Bill mới và không mở khóa Cash/QR/print/close.
  Nút review là single-flight; token expiry, lỗi từng lượt và response sai scope
  đều có guard. Không dùng POST query hoặc GET transaction detail có side effects.
- Audit xác định thêm auto-close sau Paid trong Ordering và replacement pending
  online trong Payments là P0 cần xử lý trước khi mở thanh toán Dine-in theo Bill.
  Backend vẫn một Role/JWT; Cashier canonical đã bao gồm quyền phục vụ hiện hành.
- Bảng source/runtime, phương án hợp đồng và điểm cần duyệt:
  [SESSION_BILL_BACKEND_AUDIT.md](SESSION_BILL_BACKEND_AUDIT.md).


## Điều chỉnh khung món — 2026-11-13

- Mỗi dòng món trên Bill có khung riêng, số thứ tự/mã đơn nguồn, ảnh, tên đầy đủ,
  tùy chỉnh và ghi chú. Ba cột Số lượng, Đơn giá, Thành tiền nằm riêng để đọc rõ.
- Dùng chung OrderItemTile với Chi tiết bàn, không tạo hai bản UI hoặc gộp các
  tùy chỉnh khác nhau. Tổng quantity và tổng tiền Backend không đổi.
- Chỉ thay layout; Cash/QR/in/close và các blocker ghi phía dưới không thay đổi.


## Cập nhật mới nhất — Session Bill UI/API main, 2026-11-13

**PARTIAL: đã hoàn thiện phần Mobile không phụ thuộc API còn thiếu.** Các mục
mock ở phía dưới là lịch sử Demo; QR manual-confirm/print giả lập trong Demo
không áp dụng cho production và không phải bằng chứng integration thành công.

### Bố cục và dữ liệu

- Tái sử dụng SessionBillDetailScreen, TableInformationCard, OrderItemTile,
  theme AICOS, SegmentedButton và OperationalRefreshScope. Không tạo screen trùng.
- Theo thứ tự ảnh: AppBar → bàn/phiên → tổng hợp đơn → danh sách món → chi tiết tiền
  → phương thức → thanh thao tác. Menu ba chấm chỉ có nếu tồn tại thao tác hợp lệ;
  hiện không thêm menu rỗng hoặc chức năng không có API.
- Trạng thái payment ở card thông tin là **Chưa xác minh**, tách khỏi Có khách/
  Đang phục vụ. Không lấy trạng thái bàn hoặc aggregate due=0 để suy ra PAID.
- Mỗi Order có mã/giờ/số món/trạng thái/chevron. API mode điều hướng đúng real
  orderId tới MainOrderDetailScreen; không tạo Bill theo Order. Mixed item status
  không làm cả Order thành đã phục vụ, CupV1 tiếp tục theo quy tắc từng ly.
- Danh sách món giữ từng dòng từ Order, không gộp theo tên; giá snapshot, số lượng,
  đường/đá/topping/note/ảnh optional. Tiêu đề đếm tổng quantity, không đếm số dòng;
  loại Order hủy và item có xác nhận hủy khỏi danh sách tính món hoạt động.
- SessionBillAmounts là display snapshot nullable, không phải Entity Payments hoặc
  contract giả. Total/paid/due từ Ordering aggregate hiện có; subtotal/discount/tax/
  serviceFee thiếu giữ unknown, không tự cộng line total hoặc giá menu thành tiền
  chính thức. Cashier thấy đã thu/còn phải thu; tài khoản chỉ đọc không có controls.
- Refresh khi mở, kéo tải lại và polling 15 giây trên route hiện. Phiên thay đổi,
  không có phiên, lỗi mạng, loading và token hết hạn có guard riêng. Navigation/
  preview chặn bấm trùng, refresh trước thao tác; repository do Table Detail sở hữu.

### Cash/QR — BLOCKED

Chưa có GET Payments Bill theo session và các mutation bill-scoped. UI chọn Cash/
QR chỉ lưu lựa chọn màn hình; Thanh toán cố định bị disable kèm lý do. Chưa mở
sheet thu tiền hoặc tạo QR giả. Không dùng Payments order endpoints để giả Bill.
Không tạo/gửi idempotency key giả cho endpoint chưa có. Cash/QR pending/success/
failed, query sau timeout và khôi phục payment qua restart chưa thể tích hợp;
phải thực hiện khi Backend contract được duyệt và triển khai.

### In/preview

- Nút In bill tạm tính mở **bản xem trước**, tooltip nói rõ chưa gửi máy in.
  Trước mở phải refresh thành công, đúng phiên, có total và danh sách món, có quyền
  và được adapter xác minh session. Mất mạng/đổi phiên/thiếu total thì không mở.
- Preview lấy snapshot mới nhất, không bị thay đổi theo lần refresh phía sau.
  Có AICOS Coffee/logo hiện có, chi nhánh/người lập nếu có, bàn/phiên, thời điểm lập,
  món/tùy chỉnh/quantity/đơn giá/thành tiền, chi tiết tiền và lời cảm ơn.
- **Không có dòng Còn phải thu** hoặc bảng thu tiền dành cho Cashier trên preview
  khách. Không có mã bill giả, không ghi ĐÃ THANH TOÁN khi chưa có Payments proof.
  Vì trạng thái thật chưa xác minh, dùng `TẠM TÍNH – CHƯA XÁC MINH THANH TOÁN`;
  mẫu `TẠM TÍNH – CHƯA THANH TOÁN` chỉ được dùng khi Backend xác nhận UNPAID.
- Nút Gửi máy in và In hóa đơn PAID đều bị disable. Chưa cài printer/PDF plugin,
  chưa chọn thiết bị/transport hoặc tạo print job/ACK. Bề rộng preview tối đa 320px
  là layout, chưa cam kết khổ giấy 80mm; cần cấu hình máy in trước khi xuất thật.
- In lại không tạo payment; chưa có lệnh in thật hoặc cơ chế ACK để báo thành công.
  Bill PAID/settlement chưa xác minh thì không cho đóng phiên; giữ guard cũ.

### File và kết quả

- Screen: `lib/screens/session_bill_detail_screen.dart`, phối hợp từ
  `main_table_detail_screen.dart`, `table_detail_screen.dart`.
- Model/format: `lib/models/session_bill_view.dart`, `lib/utils/display_formatters.dart`.
- Widgets: `billing/session_bill_content.dart`, `session_bill_orders.dart`,
  `session_bill_payment_details.dart`, `session_bill_action_bar.dart`,
  `session_bill_estimate_preview.dart`; shared `table_detail/order_item_tile.dart`.
  Bỏ MainSessionBillCard trùng trách nhiệm sau refactor; OrderRoundCard dùng tile chung.
- Tests mới `test/session_bill_detail_screen_test.dart`: quantity/customization,
  giá snapshot, tổng Backend, loading/retry, thiếu tiền chính thức, không phiên,
  session race, read-only role, double-open, preview snapshot, không lộ dư nợ và
  responsive 360/393/430px/chữ 1.4x. Cập nhật test Table Detail cho picker mới.
- Kết quả thực tế và giới hạn: xem mục Session Bill mới nhất trong
  [IMPLEMENTATION_LOG.md](IMPLEMENTATION_LOG.md). Tests dùng fake/MockClient; không
  coi là integration thanh toán/printing/PostgreSQL thật.
- Kết quả cuối: **263 tests PASS / 0 FAIL**, analyzer **0 issues**, formatter và
  diff check sạch. Không có smoke test tài chính hoặc lệnh in thật trên môi trường
  vận hành; bảng BLOCKED/NOT RUN bên dưới vẫn giữ nguyên.

### Kiểm thử chưa chạy được

| Kiểm thử nghiệp vụ | Trạng thái / phụ thuộc |
| --- | --- |
| Bill exists/not-found từ Payments API | BLOCKED / API chưa tồn tại; không nhầm no-session với 404 Bill |
| Cash bill/idempotency/change/timeout | BLOCKED / thiếu mutation và query Bill |
| QR pending/success/failure/lost ACK/reopen | BLOCKED / thiếu contract/provider Bill; không dùng QR mock thay kết quả |
| In thật, printer ACK, paid receipt | BLOCKED / chưa có device/print contract và verified PAID |
| Close sau payment, race add/close/serve | BLOCKED / safe settlement/fulfillment contract chưa hoàn chỉnh |
| Điện thoại/Web FE/PostgreSQL/Redis E2E | NOT RUN trong task UI này |

Không sửa Backend, database, migration, credentials; không deploy hoặc tự commit/push.

---

## Lịch sử Demo

Ngày triển khai: 2026-10-21.

## Phạm vi

- Thu ngân phát hành/in lại bill và trạng thái mock chuyển `Đang in` → `In thành công`.
- Thanh toán tiền mặt yêu cầu nhập tiền khách đưa, chặn số tiền thiếu và tính tiền thừa.
- Thanh toán QR chỉ chuyển sang `Chờ xác nhận`; không tự coi QR là thành công.
- Thu ngân phải thực hiện bước `Xác nhận tiền đã vào` trước khi bill chuyển `Đã thanh toán`.
- Bill đã thanh toán mới được đóng; thao tác trùng hoặc sai trạng thái bị từ chối.
- Chỉ kết thúc phiên khi không còn dư nợ; bàn chuyển sang `Chờ dọn`.
- Nhân viên phục vụ chỉ được gửi yêu cầu thanh toán, không được xác nhận tiền.

## State flow

```text
Print:   NOT_ISSUED/FAILED → PRINTING → SUCCEEDED
Cash:    UNPAID → PAID → CLOSED
QR:      UNPAID → AWAITING_CONFIRMATION → PAID → CLOSED
Table:   OCCUPIED → CLEANING (sau khi không còn dư nợ)
```

## File liên quan

- `lib/models/table_model.dart`
- `lib/models/demo_table_repository.dart`
- `lib/repositories/demo_billing_repository.dart`
- `lib/screens/table_detail_screen.dart`
- `lib/widgets/billing/payment_method_sheet.dart`
- `lib/widgets/table_detail/bill_payment_sheet.dart`
- `test/billing_repository_test.dart`
- `test/widget_test.dart`

## Chờ Backend

- Trạng thái in cần phản hồi từ print service; Mobile không được tự suy diễn thành công.
- QR cần webhook/transaction status và đối soát; thao tác xác nhận phải có quyền Thu ngân.
- Mọi mutation cần `expectedVersion` và `Idempotency-Key` để chống thanh toán/in trùng.
- Số tiền, tiền thừa và trạng thái cuối cùng phải được Backend kiểm tra lại.

## Kiểm tra

- `dart format`: thành công.
- `flutter analyze`: không có lỗi tại thời điểm triển khai.
