# Tích hợp Catalog API

## Phạm vi đã thực hiện

- API Mode gọi `GET /api/v1/menu/catalog` bằng HTTP client có Bearer token.
- Tách `ProductCatalogRepository` khỏi `CreateOrderController`; controller chỉ
  quản lý loading, lỗi, tìm kiếm, lọc và giỏ hàng.
- Ánh xạ category, product, variant, giá, option group và option từ Backend.
- Giá thấp nhất của variant là giá cơ sở; các size còn lại lưu phần chênh lệch
  để tương thích cách tính tổng hiện tại của Mobile.
- Chỉ nhóm có ý nghĩa topping/add-on được đưa vào danh sách topping. Nhóm Đường
  và Đá được giữ trong `ProductOptionGroup`, không bị tính nhầm thành topping.
- Sản phẩm không có variant được đánh dấu không khả dụng để tránh tạo order
  thiếu variant ID.
- Màn menu có trạng thái đang tải, lỗi và nút thử lại; hết phiên quay về Login.

## Chế độ dữ liệu

- Demo Mode dùng `MockProductRepository` như trước.
- API Mode dùng `ApiProductCatalogRepository` qua `AppDependencies`.
- Tạo order API vẫn chưa được bật từ Sơ đồ bàn vì còn phải nối mở Table Session
  và Ordering API. Mobile không gửi order mock trong API Mode.

## Endpoint

```text
GET /api/v1/menu/catalog
```

Base URL phải là API Gateway, ví dụ `http://192.168.1.7:8080` trên điện thoại
cùng mạng LAN với máy chạy Backend.

## File liên quan

- `lib/repositories/product_catalog_repository.dart`
- `lib/repositories/api_product_catalog_repository.dart`
- `lib/repositories/mock_product_repository.dart`
- `lib/controllers/create_order_controller.dart`
- `lib/models/order_creation_models.dart`
- `lib/widgets/create_order/product_catalog.dart`
- `lib/screens/create_order_screen.dart`
- `lib/services/app_dependencies.dart`
- `test/api_product_catalog_repository_test.dart`

Không có migration hoặc thay đổi dữ liệu PostgreSQL trong bước này.

## Kiểm tra

- `flutter analyze --no-pub`: không có issue.
- `flutter test --no-pub`: 82/82 test pass.
- Các test UI 360px, 393px và 430px hiện có tiếp tục đạt.
