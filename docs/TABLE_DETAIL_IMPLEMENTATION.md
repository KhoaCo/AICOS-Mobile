# Chi tiết bàn AICOS Staff

## Phạm vi chỉnh sửa

- Nâng cấp giao diện chi tiết bàn hiện có thành màn hình toàn trang theo HTML
  Google Stitch, giữ nguyên theme AICOS và dữ liệu dùng chung với Sơ đồ bàn.
- Header riêng, thông tin bàn, cảnh báo Bar, các lượt gọi món, danh sách món,
  tổng tiền và thanh thao tác cố định phía dưới.
- Nút Gọi thêm món hiện đã được nối ở hạng mục Tạo đơn / Gọi thêm món kế tiếp.

## Dữ liệu demo S02

- Khu vực: Tầng trệt; 3 khách; bắt đầu 14:15; phục vụ bởi Thùy Linh.
- Lượt 1: `#BK-881`, 2 món, Bar đã hoàn thành, bill `#BL-881` trị giá
  110.000đ, in thành công và đã thanh toán.
- Lượt 2: `#BK-885`, 1 món, Bar đang pha chế, trị giá 55.000đ, chưa phát hành
  bill và chưa thanh toán.
- Tổng tiền 165.000đ; còn chưa thanh toán 55.000đ.

## Quy tắc trạng thái

- Trạng thái Bar, trạng thái in bill và trạng thái thanh toán hiển thị thành ba
  nhãn độc lập trên từng lượt order.
- Bar hoàn thành không tự suy ra bill đã in hoặc khách đã thanh toán.
- Waiter chỉ xem trạng thái; UI không có nút xác nhận thanh toán hoặc đóng bill.
- Thời lượng phục vụ được tính từ `startedAt` tại thời điểm render, không lưu
  chuỗi thời lượng cố định trong model.

## File liên quan

- `lib/screens/table_detail_screen.dart`
- `lib/models/table_model.dart`
- `lib/models/demo_table_repository.dart`
- `lib/widgets/table_detail/`
- `lib/screens/table_screen.dart`
- `test/widget_test.dart`

## Điểm chờ tích hợp

- `Gọi thêm món` mở màn hình chọn món và thêm lượt order vào phiên hiện tại.
- `Xem bill` và `Đổi bàn` vẫn chỉ phản hồi bằng SnackBar vì chưa có màn hình
  nghiệp vụ tương ứng.
- Không gọi API hoặc triển khai backend.

## Kiểm tra

- `dart format lib test`: thành công.
- `flutter analyze`: không có lỗi.
- `flutter test`: 6/6 widget tests pass.
- Đã kiểm tra Chi tiết bàn ở viewport 360px, dữ liệu S02, ba nhóm trạng thái,
  tổng tiền và không có quyền xác nhận thanh toán.
- Không chạy Android Emulator trong phiên này.
