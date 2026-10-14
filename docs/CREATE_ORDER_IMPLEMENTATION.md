# Tạo đơn / Gọi thêm món AICOS Staff

## Phạm vi UI

- Triển khai Flutter Widgets thuần cho hai ngữ cảnh dùng chung một màn hình:
  bàn Trống tạo phiên phục vụ mới và bàn Có khách gọi thêm một lượt món.
- Header hiển thị bàn, khu vực, sức chứa, trạng thái và số khách. Số khách chỉ
  được chỉnh trong luồng tạo đơn mới, trong giới hạn sức chứa.
- Thực đơn có tìm kiếm không dấu, lọc theo danh mục và trạng thái `Tạm hết`.
- Bottom sheet tùy chỉnh món hỗ trợ size, đường, đá, topping, số lượng và ghi chú.
- Accordion đường/đá có icon, mô tả, badge lựa chọn, chevron và option được chọn
  bằng màu nền, border cùng dấu check.
- Topping có tìm kiếm không dấu, xóa từ khóa, badge số lượng/phụ thu, empty state
  và hai nhóm Khuyên dùng / Các topping khác theo từng sản phẩm.
- Giỏ hàng hỗ trợ sửa, xóa, đổi số lượng và tự gộp các món có cùng cấu hình.
- Bottom sheet xác nhận hiển thị đúng tạm tính; không tự thêm VAT hoặc phí dịch
  vụ khi project chưa có cấu hình tương ứng.
- Trạng thái loading khóa thao tác gửi lặp. Thành công hiển thị mã order; lỗi giữ
  nguyên giỏ hàng để thử lại.
- Modal gửi đơn có ba state riêng: loading, thành công và thất bại; state lỗi có
  thử lại ngay hoặc đóng về kiểm tra giỏ.
- Bàn Chờ dọn bị chặn tạo đơn và có hướng dẫn hoàn tất dọn bàn trước.

## Dữ liệu và đồng bộ demo

- `MockProductRepository` chứa danh mục 8 món và topping theo mẫu HTML.
- `MockOrderRepository` mô phỏng gửi đơn cục bộ, sinh mã `#BK-*` tuần tự và
  chống ghi trùng theo `requestId`.
- Order mới luôn có trạng thái Bar `Chờ Bar`, chưa phát hành bill và chưa thanh
  toán; không tạo bill giả khi Bar chưa hoàn thành.
- `DemoTableRepository` là nguồn state dùng chung. Gửi đơn cho bàn Trống chuyển
  bàn sang Có khách và tạo phiên phục vụ; gọi thêm cho bàn Có khách giữ nguyên
  phiên và thêm lượt order mới.
- Sơ đồ bàn và Chi tiết bàn được cập nhật ngay từ repository dùng chung.
- Project hiện chưa có màn hình Danh sách đơn, nên chưa có điểm giao diện thứ ba
  để nối; model/repository đã giữ order mới tập trung để màn hình này dùng sau.
- Đây là UI và mock state cục bộ, không gọi API, không có backend, thanh toán hay
  nghiệp vụ phát hành bill thật.

## File liên quan

- `lib/screens/create_order_screen.dart`
- `lib/controllers/create_order_controller.dart`
- `lib/models/order_creation_models.dart`
- `lib/repositories/mock_product_repository.dart`
- `lib/repositories/mock_order_repository.dart`
- `lib/models/demo_table_repository.dart`
- `lib/widgets/create_order/`
- `lib/screens/table_screen.dart`
- `lib/screens/table_detail_screen.dart`
- `test/create_order_controller_test.dart`
- `test/widget_test.dart`

## Kiểm tra

- `dart format lib test`: thành công.
- `flutter analyze`: không có lỗi.
- `flutter test`: 12/12 tests pass.
- Test bao phủ viewport 360px, 393px và 430px; tìm kiếm không dấu, lọc kết hợp,
  accordion/topping, gộp giỏ hàng, ba trạng thái gửi, chống gửi trùng và luồng
  tạo order đến Chi tiết bàn.
- Chưa chạy Android Emulator trong phiên triển khai này.
