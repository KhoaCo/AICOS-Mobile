# Chi tiết bàn AICOS Staff

## Phạm vi chỉnh sửa

- Nâng cấp giao diện chi tiết bàn hiện có thành màn hình toàn trang theo HTML
  Google Stitch, giữ nguyên theme AICOS và dữ liệu dùng chung với Sơ đồ bàn.
- Header riêng, thông tin bàn, cảnh báo Bar, các lượt gọi món, danh sách món,
  tổng tiền và thanh thao tác cố định phía dưới.
- Menu ba chấm cấp bàn gồm Chuyển bàn, Ghép bàn, Tách bill, Điều chỉnh bill và
  Kết thúc phiên phục vụ.
- Mỗi lượt order có menu riêng: Xem chi tiết, Sửa/Yêu cầu sửa món, Hủy/Yêu cầu
  hủy món và Hủy order.
- `Gọi thêm món` vẫn là CTA chính ở thanh dưới, không nằm trong menu ba chấm.
- Nút Gọi thêm món hiện đã được nối ở hạng mục Tạo đơn / Gọi thêm món kế tiếp.
- Nút `Bill & thanh toán` mở danh sách từng bill để Thu ngân phát hành/in lại bill,
  xác nhận thanh toán theo phương thức và đóng bill.
- Với Nhân viên phục vụ, cùng khu vực này chỉ cho gửi yêu cầu thanh toán; các nút
  phát hành/in bill, xác nhận thanh toán và đóng bill được ẩn theo permission.

## Dữ liệu demo S02

- Khu vực: Tầng trệt; 3 khách; bắt đầu 14:15; phục vụ bởi Thùy Linh.
- Lượt 1: `#BK-881`, 2 món, Bar đã hoàn thành, bill `#BL-881` trị giá
  110.000đ, in thành công và đã thanh toán.
- Lượt 2: `#BK-885`, 1 món, Bar đang pha chế, bill nháp `#BL-885` trị giá
  55.000đ, chưa phát hành/in và chưa thanh toán.
- Tổng tiền 165.000đ; còn chưa thanh toán 55.000đ.

## Quy tắc trạng thái

- Trạng thái Bar, trạng thái in bill và trạng thái thanh toán hiển thị thành ba
  nhãn độc lập trên từng lượt order.
- Bar hoàn thành không tự suy ra bill đã in hoặc khách đã thanh toán.
- Thu ngân có thao tác phát hành/in bill, xác nhận thanh toán và đóng bill theo
  trạng thái của từng bill.
- Order chưa gửi Bar cho phép thao tác trực tiếp; order đã gửi chuyển sang yêu
  cầu; order đang pha cần Bar/quản lý duyệt; order hoàn thành chỉ điều chỉnh
  theo quyền; order đã thanh toán bị khóa sửa/hủy.
- Hủy order, đóng bill và kết thúc phiên có dialog xác nhận. Mock UI chỉ ghi nhận
  trạng thái đang chờ, không giả lập Bar/quản lý đã duyệt, máy in thành công hay
  thanh toán/bill đã hoàn tất.
- Không cho kết thúc phiên khi còn bill chưa thanh toán.
- Bàn Trống và Chờ dọn không hiển thị menu nghiệp vụ của bàn Có khách hoặc nút
  Gọi thêm món.
- Thời lượng phục vụ được tính từ `startedAt` tại thời điểm render, không lưu
  chuỗi thời lượng cố định trong model.

## File liên quan

- `lib/screens/table_detail_screen.dart`
- `lib/controllers/table_detail_controller.dart`
- `lib/models/table_model.dart`
- `lib/models/demo_table_repository.dart`
- `lib/widgets/table_detail/table_detail_app_bar.dart`
- `lib/widgets/table_detail/table_orders_section.dart`
- `lib/widgets/table_detail/`
- `lib/screens/table_screen.dart`
- `test/table_detail_controller_test.dart`
- `test/widget_test.dart`

## Cấu trúc code

- `TableDetailScreen` điều phối bottom sheet, dialog và navigation.
- `TableDetailController` tập trung permission và mutation liên quan bàn,
  order-change, bill/payment; screen không gọi các repository này rải rác.
- `TableDetailAppBar` sở hữu header và menu thao tác bàn.
- `TableOrdersSection` sở hữu tiêu đề, số lượt/món và danh sách order card.
- Controller lắng nghe table/order-change repository và phát cập nhật về screen.
- Sau refactor, `table_detail_screen.dart` giảm từ 740 xuống 556 dòng, không đổi
  business rule hoặc trạng thái mock.

## Điểm chờ tích hợp

- `Gọi thêm món` mở màn hình chọn món và thêm lượt order vào phiên hiện tại.
- `Bill & thanh toán` hiện là UI/mock state chờ tích hợp API phát hành bill, print
  job, payment và đóng bill; trạng thái chỉ đổi khi Backend phản hồi.
- Không gọi API hoặc triển khai backend.

## Kiểm tra

- `dart format lib test`: thành công.
- `flutter analyze`: không có lỗi.
- Test controller/UI liên quan gần nhất: 32/32 đạt.
- Toàn bộ test suite gần nhất: 63/63 đạt.
- Đã kiểm tra Chi tiết bàn ở viewport 360px, dữ liệu S02, ba nhóm trạng thái và
  luồng thao tác thu ngân không tự giả lập thành công.
- Không chạy Android Emulator trong phiên này.
