# Bill và Thanh toán mock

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
