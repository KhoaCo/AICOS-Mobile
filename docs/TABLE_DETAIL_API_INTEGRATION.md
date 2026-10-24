# Chi tiết bàn bằng Ordering API

## Phạm vi đã thực hiện

- Bàn `OCCUPIED` trong API Mode mở màn Chi tiết bàn hiện có, không tạo màn hình
  trùng lặp.
- Mobile gọi `GET /api/v1/orders/?sessionId=...` bằng session ID từ Table map.
- Ánh xạ order, món, variant, option, ghi chú, số lượng, giá và trạng thái pha chế
  vào model UI hiện tại.
- Sau khi Gọi thêm món và quay lại, màn hình tự tải lại danh sách order.
- Có loading, thông báo lỗi, thử lại và điều hướng Login khi phiên hết hạn.

## Chế độ chỉ đọc an toàn

Ordering API hiện chỉ có API tạo/đọc order. Vì vậy trong API Mode:

- Menu chuyển/ghép/tách/điều chỉnh/kết thúc phiên bị ẩn.
- Menu mỗi order chỉ còn `Xem chi tiết`; không chạy sửa/hủy mock.
- Nút Bill và thanh toán bị ẩn.
- Không hiển thị nhãn `Chưa thanh toán` hoặc `Chưa phát hành` giả. UI ghi rõ
  trạng thái bill/thanh toán đang chờ Billing API.
- Tổng tiền được ghi là `Tổng Ordering`, chưa coi là số dư cần thanh toán.
- Số khách hiển thị `Chưa có dữ liệu` vì Table API chưa trả trường này.

Demo Mode vẫn giữ nguyên toàn bộ thao tác UI/mock hiện có.

## File liên quan

- `lib/repositories/table_detail_repository.dart`
- `lib/repositories/demo_table_detail_repository.dart`
- `lib/repositories/api_table_detail_repository.dart`
- `lib/controllers/table_detail_controller.dart`
- `lib/screens/table_detail_screen.dart`
- `lib/widgets/table_detail/`
- `test/api_table_detail_repository_test.dart`

Không có migration hoặc thay đổi dữ liệu PostgreSQL trong bước này.

## Kiểm tra

- `flutter analyze --no-pub`: không có issue.
- `flutter test --no-pub`: 85/85 test pass.
- Các test responsive Android 360px, 393px và 430px hiện có tiếp tục đạt.
