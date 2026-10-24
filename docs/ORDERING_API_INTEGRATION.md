# Tích hợp Table Session và Ordering API

## Phạm vi đã thực hiện

- API Mode cho phép mở màn Tạo đơn từ bàn `AVAILABLE` trong Sơ đồ bàn thật.
- Khi gửi order cho bàn trống, Mobile gọi
  `POST /api/v1/tables/sessions` để mở phiên phục vụ trước.
- Sau đó gọi `POST /api/v1/orders/` với:
  - `orderType: DINE_IN`;
  - `sessionId` thật;
  - UUID v4 làm `requestId` để Backend chống tạo trùng;
  - `variantId`, `quantity`, `note` và `optionIds` thật từ Catalog.
- Nếu Backend báo conflict lúc mở phiên, Mobile tải lại map và tái sử dụng phiên
  đang mở thay vì tạo phiên trùng.
- ID phiên trong response mở bàn được dùng ngay cả khi refresh map tạm thời lỗi.
- Sau khi tạo order thành công, Mobile refresh sơ đồ bàn.

## Đồng bộ tùy chọn món

- `ProductSize` giữ `variantId` của Backend.
- Nhóm Đường/Đá dùng option name để hiển thị nhưng giữ option ID trong model.
- Topping API có số lượng tối đa 1 vì payload Backend là tập `optionIds` duy nhất,
  không hỗ trợ số lượng riêng cho cùng một option.
- Trước khi gửi, Mobile kiểm tra số option đã chọn theo `minSelect/maxSelect`.
- Sản phẩm có nhóm option bắt buộc mà UI chưa hỗ trợ sẽ bị khóa thay vì gửi
  payload thiếu và báo thành công giả.

## Giới hạn hiện tại

- `guestCount` vẫn chỉ phục vụ UI vì Table Session contract hiện chưa có trường
  lưu số khách. Mobile không tuyên bố rằng Backend đã lưu giá trị này.
- Sau khi tạo order API, nút xem chi tiết quay về Sơ đồ bàn; màn Chi tiết bàn thật
  sẽ được bật ở bước đọc `GET /api/v1/orders/?sessionId=...` tiếp theo.
- Đơn mang về API chưa được bật trong bước này.
- Demo Mode và toàn bộ workflow mock hiện có vẫn giữ nguyên.

## File liên quan

- `lib/repositories/order_repository.dart`
- `lib/repositories/api_order_repository.dart`
- `lib/repositories/mock_order_repository.dart`
- `lib/services/request_id_generator.dart`
- `lib/services/app_dependencies.dart`
- `lib/models/order_creation_models.dart`
- `lib/screens/table_screen.dart`
- `lib/screens/create_order_screen.dart`
- `lib/widgets/create_order/product_customization_sheet.dart`
- `lib/widgets/create_order/topping_selector.dart`
- `test/api_order_repository_test.dart`

Không có migration hoặc thay đổi dữ liệu PostgreSQL trong bước này.

## Kiểm tra

- `flutter analyze --no-pub`: không có issue.
- `flutter test --no-pub`: 84/84 test pass.
- Test UI hiện có tiếp tục bao phủ Android 360px, 393px và 430px.
