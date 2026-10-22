# Home Dashboard AICOS Staff

## Phạm vi UI

- Header, ca làm việc, banner món hoàn thành, yêu cầu cần xử lý, thao tác nhanh,
  đơn QR mới, order tại Bar, số liệu vận hành, lưu ý ca và Bottom Navigation.
- Bottom sheet món hoàn thành thể hiện riêng trạng thái Bar, in bill và thanh
  toán; quick action và lưu ý ca thay đổi theo role Nhân viên phục vụ/Thu ngân.
- Nút tiếp nhận thay đổi repository mock dùng chung; không gọi API.
- Tab `Bàn`, thao tác `Sơ đồ bàn` và yêu cầu đổi bàn đã nối tới màn hình Sơ đồ bàn.
- Khối `Đơn QR mới` phân biệt rõ nguồn `Khách order qua QR`, hiển thị bàn, thời
  gian, món, tổng tiền và cho phép xem/tiếp nhận bằng mock state cục bộ.
- `Đơn QR mới` và `Cần xử lý ngay` chỉ hiển thị tối đa 2 card trên Home. Khi có
  nhiều hơn, nút `Xem tất cả (n)` mở bottom sheet cao 82% màn hình với danh sách
  cuộn độc lập, tránh kéo dài dashboard trong giờ đông khách.
- `Tiếp nhận` chỉ xác nhận nhân viên đã kiểm tra order QR; không tự chuyển Bar sang
  đã nhận, không phát hành bill và không xác nhận thanh toán.
- `Theo dõi order tại Bar` lấy từ toàn bộ order bàn, chỉ preview 2 card và có
  danh sách `Xem tất cả` riêng khi đông order.
- Quick action mở đúng danh sách bàn/order/bill đã lọc thay vì chỉ hiện thông báo.

## File liên quan

- `lib/screens/home_screen.dart`
- `lib/models/home_dashboard_data.dart`
- `lib/models/qr_order_request.dart`
- `lib/repositories/demo_staff_operations_repository.dart`
- `lib/widgets/home/`
- `lib/widgets/app_bottom_navigation.dart`

## Dữ liệu dùng chung

- Trạng thái và tổng số bàn lấy từ `DemoTableRepository`, cùng nguồn với Sơ đồ bàn.
- Món sẵn sàng lấy từ `DemoServingRepository`, cùng nguồn với Đơn hàng.
- QR, yêu cầu hỗ trợ, badge thông báo và selector Dashboard đi qua
  `DemoStaffOperationsRepository`, không reset khi đổi tab.
- Dữ liệu bàn `N04` không tồn tại đã được loại bỏ; Home chỉ dùng mã bàn thật.

## Chờ tích hợp

- API Home, hỗ trợ tại bàn và cập nhật thời gian thực.
- Backend Dashboard/Tables/Orders và realtime hoặc polling.
