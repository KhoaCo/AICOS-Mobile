# Tích hợp Table API

## Phạm vi đã kết nối

- API Mode đọc sơ đồ bàn thật từ `GET /api/v1/tables/map` qua
  `AuthenticatedApiClient`.
- Ánh xạ khu vực, mã bàn, sức chứa, trạng thái `AVAILABLE`, `OCCUPIED`,
  `CLEANING` và phiên đang mở vào model Mobile.
- Thao tác `Dọn xong` gọi thật
  `POST /api/v1/tables/{tableId}/cleaned`, sau đó tải lại map từ Backend.
- Có trạng thái đang tải, lỗi kết nối và nút thử lại; lỗi không xóa map đã tải
  thành công trước đó.
- Access token hết hạn được chuyển về Login thông qua luồng session chung.

## Tách biệt Demo Mode và API Mode

- Demo Mode tiếp tục dùng `DemoTableRepository`, gồm Tạo đơn, Chi tiết bàn và
  khu vực Mang về hiện có.
- API Mode dùng `ApiTableRepository`; không hiển thị đơn mang về mock.
- Nút của bàn Trống/Có khách chưa mở workflow mock. Mobile thông báo rõ Catalog
  hoặc Ordering API chưa được nối thay vì giả lập tạo order thành công.
- Backend Table map hiện chưa trả số khách và nhân viên phục vụ. UI hiển thị
  `Đang phục vụ`, không dựng giá trị `0 khách` thành dữ liệu nghiệp vụ.

## Cấu hình chạy

Table và Identity là hai service khác nhau, vì vậy `AICOS_API_BASE_URL` phải trỏ
tới API Gateway khi kiểm thử luồng tích hợp đầy đủ:

```powershell
flutter run -d 506e58f8 `
  --dart-define=AICOS_API_MODE=true `
  --dart-define=AICOS_API_BASE_URL=http://192.168.1.7:8080
```

Port `5101` chỉ là Identity service trực tiếp; đăng nhập có thể hoạt động nhưng
request `/api/v1/tables/map` sẽ không tồn tại trên service đó.

## File liên quan

- `lib/repositories/table_repository.dart`
- `lib/repositories/api_table_repository.dart`
- `lib/services/app_dependencies.dart`
- `lib/screens/table_screen.dart`
- `lib/models/table_model.dart`
- `lib/widgets/tables/table_load_state.dart`
- `test/api_table_repository_test.dart`

## Phần tiếp theo

- Kết nối Catalog API để lấy menu thật.
- Kết nối Table session + Ordering API cho Tạo đơn tại bàn và Chi tiết order.
- Kết nối Ordering API cho đơn mang về, sau đó mới bật lại khu vực Mang về trong
  API Mode.

Không có migration hoặc thay đổi dữ liệu PostgreSQL trong bước này.

## Kiểm tra

- `flutter analyze --no-pub`: không có issue.
- `flutter test --no-pub`: 80/80 test pass.
- Test UI hiện có tiếp tục bao phủ viewport Android 360px, 393px và 430px.
