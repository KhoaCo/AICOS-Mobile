# Tạo đơn mang về tại quầy

## Phạm vi đã làm

- Hiển thị `Mang về (nhận tại quầy)` ngay trên Sơ đồ bàn như một khu vực riêng.
- Khu vực có hai card đồng bộ thiết kế card bàn: `Xem danh sách` và `Tạo đơn`.
- Card danh sách hiển thị số đơn hiện có và số đơn đã sẵn sàng tại Bar.
- Thêm nút `Tạo đơn mang về · Nhận tại quầy` ở đầu tab Mang về.
- Thêm Floating Action Button cùng chức năng để luôn nhìn thấy kể cả khi tìm kiếm
  không có kết quả.
- Dùng chung menu, tìm kiếm, tùy chỉnh món, topping, giỏ hàng và xác nhận gửi Bar.
- Thu ngân có thể nhập tên khách hoặc để trống để dùng `Khách lẻ`.
- Khi tạo thành công, mock sinh mã order `MV-*` và mã nhận món `A*`.
- Đơn mới được thêm ngay đầu danh sách Mang về với trạng thái `Chờ Bar`.
- Draft đơn mang về được lưu riêng bằng key `TAKEAWAY`, không trộn với draft bàn.

Phạm vi chỉ là khách mua mang về và nhận trực tiếp tại quầy. Không có địa chỉ,
phí giao hàng, tài xế/shipper hoặc trạng thái vận chuyển.

## Luồng UI

`Sơ đồ bàn → Khu vực Mang về → Tạo đơn → Chọn món → Giỏ hàng → Tên khách →
Xác nhận gửi Bar → Nhận mã lấy món → Danh sách Mang về`

## File liên quan

- `lib/models/takeaway_order.dart`
- `lib/repositories/demo_takeaway_order_repository.dart`
- `lib/screens/table_screen.dart`
- `lib/screens/create_order_screen.dart`
- `lib/widgets/create_order/create_order_header.dart`
- `lib/widgets/create_order/cart_bottom_sheet.dart`
- `lib/widgets/create_order/order_confirmation_sheet.dart`
- `lib/widgets/create_order/takeaway_customer_sheet.dart`
- `lib/widgets/create_order/takeaway_submission_dialog.dart`
- `lib/widgets/tables/takeaway_area_card.dart`
- `test/takeaway_order_repository_test.dart`
- `test/widget_test.dart`

## Điểm chờ Backend

- Backend sinh `orderCode`, `pickupCode`, giá và tổng tiền.
- Mobile gửi `fulfillmentType: TAKEAWAY_COUNTER_PICKUP`; không gửi địa chỉ.
- API tạo đơn cần `Idempotency-Key` để tránh tạo trùng khi retry.
- Trạng thái Bar và thanh toán chỉ đổi theo dữ liệu thật từ Backend.

## Kiểm tra

- Unit test xác nhận tạo đơn không cần bàn hoặc địa chỉ giao hàng.
- Widget test đi trọn luồng từ tab Mang về đến mã nhận món và danh sách cập nhật.
- Widget test xác nhận hai card khu vực hoạt động và không overflow tại 360px,
  393px, 430px.
- `flutter analyze`: không có lỗi.
- Toàn bộ test project: 47/47 pass.
