# Home Dashboard AICOS Staff

## Phạm vi UI

- Header, ca làm việc, banner món hoàn thành, yêu cầu cần xử lý, thao tác nhanh,
  order tại Bar, số liệu vận hành, lưu ý ca và Bottom Navigation.
- Bottom sheet món hoàn thành thể hiện riêng trạng thái Bar, in bill và thanh
  toán; Waiter không có nút xác nhận thanh toán hoặc đóng bill.
- Nút tiếp nhận thay đổi state demo cục bộ; không gọi API.
- Tab `Bàn`, thao tác `Sơ đồ bàn` và yêu cầu đổi bàn đã nối tới màn hình Sơ đồ bàn.

## File liên quan

- `lib/screens/home_screen.dart`
- `lib/models/home_dashboard_data.dart`
- `lib/widgets/home/`
- `lib/widgets/app_bottom_navigation.dart`

## Dữ liệu dùng chung

- Trạng thái và tổng số bàn lấy từ `DemoTableRepository`, cùng nguồn với màn
  hình Sơ đồ bàn.
- Order Bar của S02 và S03 được ánh xạ từ order trong dữ liệu bàn dùng chung.
- Banner N04 vẫn là dữ liệu mẫu của thiết kế Home nhưng không tồn tại trong danh
  mục S/L/B của Sơ đồ bàn. Chưa tự đổi mã hoặc tạo thêm bàn để chờ xác nhận.

## Chờ tích hợp

- API Home, hỗ trợ tại bàn và cập nhật thời gian thực.
- Các màn hình tạo order, danh sách món hoàn thành, đơn hàng, thông báo và cá nhân.
