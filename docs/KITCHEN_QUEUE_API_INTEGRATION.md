# Home Dashboard với Kitchen Queue API

Ngày triển khai: 2026-10-24.

## Phạm vi đã nối

- API Mode gọi `GET /api/v1/kitchen/queue` bằng HTTP client có Bearer token và
  cơ chế refresh token dùng chung.
- Home hiển thị các order đang `PENDING` hoặc `PREPARING`, gồm mã order, danh
  sách món, size, số lượng, trạng thái và thời gian tạo.
- Đồng thời refresh `GET /api/v1/tables/map` để số bàn có khách và tổng số bàn
  lấy từ Backend thật.
- Có loading, lỗi/thử lại và đưa người dùng về Login khi phiên hết hạn.
- Demo Mode giữ nguyên dữ liệu và hành vi hiện tại.

## Không suy diễn dữ liệu

- Kitchen response chưa trả `sessionId` hoặc mã bàn, nên order `DINE_IN` chỉ
  hiển thị `Phục vụ tại bàn`; Mobile không tự đoán mã bàn.
- Endpoint queue loại các item `READY`, nên Mobile chưa hiển thị “Món đã xong”
  từ API.
- API Mode ẩn QR order, yêu cầu hỗ trợ, bill chờ thanh toán và các quick action
  phụ thuộc API chưa tồn tại; không trộn dữ liệu demo vào dữ liệu thật.
- Mobile chỉ đọc queue. Route cập nhật trạng thái Kitchen hiện giới hạn cho
  Manager/SystemAdmin nên Staff Mobile không gọi mutation này.

## File liên quan

- `lib/repositories/api_staff_operations_repository.dart`
- `lib/repositories/staff_operations_repository.dart`
- `lib/services/app_dependencies.dart`
- `lib/screens/home_screen.dart`
- `lib/widgets/home/dashboard_load_state.dart`
- `lib/widgets/home/bar_order_card.dart`
- `lib/widgets/home/operations_section.dart`
- `test/api_staff_operations_repository_test.dart`

Không có thay đổi schema, migration hoặc dữ liệu PostgreSQL.

## Kiểm tra

- `flutter analyze --no-pub`: không có issue.
- `flutter test --no-pub`: 86/86 test pass.

