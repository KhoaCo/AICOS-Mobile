# Sửa và hủy order bằng mock state

## Phạm vi đã làm

- Thay dialog chi tiết đơn giản bằng bottom sheet hiển thị người tạo, thời gian gọi,
  gửi Bar, Bar hoàn tất, danh sách món và lịch sử sửa/hủy.
- Cho chọn đúng món, sửa số lượng và ghi chú.
- Cho hủy từng món hoặc toàn bộ order với bước nhập lý do xác nhận.
- Order chưa gửi Bar được sửa/hủy trực tiếp; số lượng và tổng tiền được tính lại.
- Order đã gửi Bar chỉ tạo yêu cầu chờ Bar hoặc Bar/Quản lý duyệt.
- Order đã thanh toán, đóng bill hoặc đã hủy bị khóa.
- Chống gửi trùng cùng loại yêu cầu cho cùng order/món khi yêu cầu cũ còn chờ.
- Lưu người thao tác, mã nhân viên, thời gian, lý do và trạng thái request.

Đây là UI và mock state trong bộ nhớ. Mobile không tự giả lập Bar hay Quản lý đã
duyệt yêu cầu và không thay đổi bill đối với yêu cầu còn chờ.

## Quy tắc trạng thái

| Trạng thái order | Sửa/hủy |
| --- | --- |
| Chưa gửi Bar | Áp dụng trực tiếp và ghi audit |
| Đã gửi, Bar đang chờ | Tạo yêu cầu `pendingBar` |
| Bar đang pha | Tạo yêu cầu `pendingApproval` |
| Bar đã hoàn thành | Chỉ yêu cầu điều chỉnh món; không hủy cả order |
| Đã thanh toán/đóng bill | Khóa thao tác |

## File liên quan

- `lib/models/order_change_request.dart`
- `lib/models/table_model.dart`
- `lib/models/demo_table_repository.dart`
- `lib/repositories/demo_order_change_repository.dart`
- `lib/screens/table_detail_screen.dart`
- `lib/widgets/table_detail/order_item_change_sheet.dart`
- `lib/widgets/table_detail/order_cancel_dialog.dart`
- `lib/widgets/table_detail/order_detail_sheet.dart`
- `lib/widgets/table_detail/order_change_notice.dart`
- `lib/widgets/table_detail/order_round_card.dart`
- `test/order_change_repository_test.dart`
- `test/order_change_widget_test.dart`

## Điểm chờ Backend

- Backend quyết định quyền sửa/hủy từ token và trạng thái order mới nhất.
- Direct mutation và change request cần `expectedOrderVersion` cùng
  `Idempotency-Key`.
- Backend tự tính lại giá; Mobile không gửi tổng tiền làm nguồn sự thật.
- Request pending chỉ đổi order khi có kết quả duyệt thật qua REST/realtime.

## Kiểm tra

- Unit test bao phủ sửa/hủy trực tiếp, tính lại tổng, request Bar, request cần duyệt,
  chống trùng, khóa order đã thanh toán và hủy toàn order.
- Widget test bao phủ luồng yêu cầu trên màn Chi tiết bàn và responsive
  360px/393px/430px.
- `flutter analyze`: không có lỗi.
- Toàn bộ test project: 42/42 pass.
