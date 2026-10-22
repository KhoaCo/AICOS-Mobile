# Nghiệp vụ bàn và bill mock

## Phạm vi đã làm

- Chuyển toàn bộ phiên khách, order và bill sang một bàn trống đủ chỗ.
- Ghép hai phiên bàn khi bàn đích đủ tổng số chỗ; giữ toàn bộ order/bill.
- Bàn nguồn sau Chuyển/Ghép chuyển sang `Chờ dọn`, không còn phiên hoặc order.
- Tách bill theo món và số lượng thành **bản nháp**; bill hiện tại chưa bị sửa.
- Điều chỉnh bill thành **yêu cầu chờ duyệt**; tổng tiền chưa đổi trước khi duyệt.
- Lưu lịch sử thao tác gồm loại, trạng thái, người thực hiện, mã nhân viên và thời gian.
- Chỉ role Thu ngân có permission `tableOperations`; nhân viên phục vụ chỉ xem lịch sử.

Đây là UI và mock state trong bộ nhớ. Ứng dụng không giả lập việc Backend/Quản lý
đã duyệt bản tách hay điều chỉnh bill.

## Quy tắc kiểm tra

- Chuyển bàn: bàn nguồn phải có phiên, bàn đích phải trống và đủ chỗ.
- Ghép bàn: cả hai bàn phải có phiên; tổng khách không vượt số ghế bàn đích.
- Tách bill: chỉ chọn món của bill `UNPAID`; số lượng hợp lệ; phần tách phải nhỏ
  hơn tổng chưa thanh toán.
- Điều chỉnh: chỉ áp dụng cho bill `UNPAID`, số tiền khác 0, tổng sau điều chỉnh
  không âm và phải nhập lý do.
- Kết thúc phiên: mọi bill phải thanh toán/đóng; bàn chuyển sang `Chờ dọn`.

## File liên quan

- `lib/models/table_operation.dart`
- `lib/models/demo_table_repository.dart`
- `lib/models/staff_session.dart`
- `lib/repositories/demo_table_operations_repository.dart`
- `lib/screens/table_detail_screen.dart`
- `lib/widgets/table_detail/table_target_sheet.dart`
- `lib/widgets/table_detail/split_bill_sheet.dart`
- `lib/widgets/table_detail/bill_adjustment_sheet.dart`
- `lib/widgets/table_detail/table_operation_history_sheet.dart`
- `test/table_operations_repository_test.dart`

## Điểm chờ Backend

- Backend phải khóa/version phiên bàn khi Chuyển/Ghép để tránh hai máy cùng thao tác.
- Backend là nguồn sự thật cho giá, phần bill tách, phê duyệt điều chỉnh và audit log.
- Mobile gửi ID món/order và số lượng, không gửi tổng tiền làm nguồn sự thật.
- Bản nháp/chờ duyệt mock hiện mất khi đóng ứng dụng.

## Kiểm tra

- Đã chạy formatter cho các file thay đổi.
- Đã thêm unit test cho chuyển bàn, thiếu chỗ, ghép bàn, bản nháp tách bill và yêu
  cầu điều chỉnh không làm thay đổi bill.
- `flutter analyze`: không có lỗi.
- 6/6 unit/widget test riêng của module pass, gồm responsive 360px, 393px và 430px.
- Toàn bộ test project: 35/35 pass.
