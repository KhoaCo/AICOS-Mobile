# Sơ đồ bàn AICOS Staff

## Phạm vi UI

- Header Sơ đồ bàn và thông tin chi nhánh.
- Danh sách 30 bàn bằng grid 2 cột theo ba khu vực S01–S10, L01–L10 và B01–B10.
- Khu vực `Mang về` tách riêng khỏi bàn vật lý, hiển thị các đơn `MV-*`, mã
  nhận đơn, khách hàng, món, tổng tiền và trạng thái Bar.
- Khu vực `Mang về` xuất hiện ngay đầu Sơ đồ bàn bằng hai card cùng kiểu lưới
  bàn: xem danh sách đơn và tạo đơn nhận tại quầy.
- Có nút tạo đơn mang về trực tiếp, dùng chung menu/giỏ hàng và sinh mã nhận món
  tại quầy; không có luồng giao hàng.
- Ba trạng thái độc lập: Trống, Có khách và Chờ dọn.
- Tìm kiếm mã bàn không phân biệt hoa thường.
- Bộ lọc khu vực và trạng thái hoạt động kết hợp, có empty state.
- Chip `Mang về` có tìm kiếm theo mã đơn, mã nhận hoặc tên khách; trạng thái
  Trống/Có khách/Chờ dọn không áp dụng cho đơn mang về.
- Số liệu tổng hợp được tính trực tiếp từ danh sách mock dùng chung.
- Bàn có khách mở màn hình Chi tiết bàn, lấy đúng order và bill của bàn được chọn.
- Bàn Trống mở màn hình Tạo đơn; gửi thành công chuyển bàn sang Có khách ngay
  trên repository dùng chung.
- Trạng thái Bar, phát hành/in bill và thanh toán được mô hình hóa riêng.
- `Dọn xong` có dialog xác nhận và chỉ đổi bàn Chờ dọn không còn phiên khách
  sang Trống trong state demo.
- Bottom Navigation chuyển qua lại giữa Home và Sơ đồ bàn.

## File liên quan

- `lib/screens/table_screen.dart`
- `lib/models/table_model.dart`
- `lib/models/demo_table_repository.dart`
- `lib/models/takeaway_order.dart`
- `lib/repositories/demo_takeaway_order_repository.dart`
- `lib/widgets/tables/table_card.dart`
- `lib/widgets/tables/table_filters.dart`
- `lib/widgets/tables/takeaway_area_card.dart`
- `lib/widgets/tables/takeaway_order_card.dart`
- `lib/widgets/tables/takeaway_order_detail_sheet.dart`
- `lib/screens/table_detail_screen.dart`
- `lib/widgets/table_detail/`
- `lib/widgets/app_bottom_navigation.dart`

## Mock data và điểm chờ tích hợp

- Toàn bộ 30 bàn, order và bill hiện là mock data trong `DemoTableRepository`.
- Đơn mang về nằm trong `DemoTakeawayOrderRepository`; có thể tạo mới và reset
  trong memory, chờ API tạo/danh sách order mang về từ Backend.
- `+ Tạo đơn` đã được nối với màn hình Tạo đơn; nghiệp vụ bill/thanh toán mở từ
  Chi tiết bàn và đang chờ tích hợp Backend.
- Không có API, backend hoặc chức năng xác nhận thanh toán/đóng bill.

## Mâu thuẫn dữ liệu cần xác nhận

- Home dùng bàn N04 cho banner Bar hoàn thành món.
- Sơ đồ bàn được yêu cầu chỉ có mã S01–S10, L01–L10 và B01–B10.
- N04 chưa được thêm hoặc đổi mã để tránh tự ý sửa nghiệp vụ mẫu.
- 30 card trong HTML gồm 14 bàn Trống, 13 bàn Có khách và 3 bàn Chờ dọn,
  nhưng dòng tổng hợp HTML lại ghi 17/10/3. UI tính 14/13/3 trực tiếp từ danh
  sách card để không hardcode số liệu sai lệch.

## Kiểm tra

- `dart format lib test`: thành công.
- `flutter analyze`: không có lỗi.
- `flutter test`: 5/5 tests pass; có kiểm tra viewport 360px, lọc kết hợp,
  bottom sheet và xác nhận dọn bàn.
- Chưa chạy Android Emulator trong phiên triển khai này.
