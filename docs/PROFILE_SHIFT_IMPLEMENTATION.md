# Cá nhân và Ca làm việc

## Phạm vi đã làm

- Thêm màn `Cá nhân` và nối đầy đủ destination thứ năm của Bottom Navigation.
- Hiển thị tên, mã nhân viên, vai trò và chi nhánh từ `StaffSession` hiện tại.
- Hiển thị ca làm việc, giờ bắt đầu/kết thúc, thời gian đã làm, thời gian còn lại
  và thanh tiến độ được tính theo đồng hồ hiện tại.
- Hiển thị đúng danh sách quyền của `WAITER` hoặc `CASHIER`.
- Nút `Đổi tài khoản` và `Đăng xuất` đều yêu cầu xác nhận, xóa session local và
  đưa người dùng về màn Đăng nhập.
- Có empty state khi route Cá nhân được mở mà không còn phiên đăng nhập.
- Nối icon Cá nhân và Thông báo trên Home tới màn hình thật.

Task này chỉ triển khai UI và mock session cục bộ. Không gọi API, không chốt két,
không tổng hợp doanh thu và không lưu access token thật.

## Dữ liệu ca demo

- `06:00–14:00`: Ca Sáng.
- `14:00–22:00`: Ca Chiều.
- `22:00–06:00`: Ca Tối.

Ca demo được chọn theo giờ hiện tại khi đăng nhập. Thời lượng không hardcode trong
widget mà được tính từ `startedAt`, `endsAt` và `DateTime.now()`.

## File liên quan

- `lib/main.dart`
- `lib/models/staff_session.dart`
- `lib/models/demo_credentials.dart`
- `lib/repositories/demo_session_repository.dart`
- `lib/screens/login_screen.dart`
- `lib/screens/profile_screen.dart`
- `lib/screens/home_screen.dart`
- `lib/screens/table_screen.dart`
- `lib/screens/orders_screen.dart`
- `lib/screens/notifications_screen.dart`
- `lib/widgets/app_bottom_navigation.dart`
- `lib/widgets/home/home_header.dart`
- `lib/widgets/profile/`
- `test/widget_test.dart`

## Điểm chờ Backend

- Dùng `POST /api/v1/auth/login` để nhận staff, branch, shift và permissions.
- Dùng `GET /api/v1/auth/me` để phục hồi/kiểm tra phiên đang đăng nhập.
- Dùng `POST /api/v1/auth/logout` để hủy refresh token/session phía server.
- Mobile phải dùng permission Backend trả về; không tự suy quyền từ nhãn vai trò.

## Kiểm tra

- Responsive 360px, 393px và 430px.
- Kiểm tra điều hướng Home → Cá nhân.
- Kiểm tra xác nhận đăng xuất, xóa session và quay về Đăng nhập.
- Kiểm tra màn Đăng nhập không overflow ở 360px sau khi quay về.
- `flutter analyze`: không có lỗi.
- Toàn bộ test project: 51/51 pass.
