# aicos_mobile

Ứng dụng AICOS Staff mặc định kết nối Backend trên Railway
`https://gateway-production-1cc8bc43.up.railway.app`, mã thương hiệu `caphenha`.
Đã có adapter cho Identity, bàn, menu, order và Kitchen.

Chạy trên thiết bị Android (Railway, không cần Docker local):

```powershell
.\scripts\run-railway.ps1
```

Chạy với Backend Docker local trên máy:

```powershell
.\scripts\run-local.ps1
```

Script tự tìm `adb`, kiểm tra Gateway/Identity, nối cổng USB 8081 rồi chạy Flutter
với cấu hình API local. Khi có nhiều thiết bị, thêm `-DeviceId <DEVICE_ID>`.
Trong VS Code, F5 với cấu hình **AICOS-Mobile** cũng tự chuẩn bị chuyển cổng.
Chi tiết chẩn đoán: [Kết nối Backend local](docs/LOCAL_BACKEND_CONNECTIVITY.md).

Nếu cần thiết lập chuyển cổng thủ công:

```powershell
& "$env:LOCALAPPDATA\Android\sdk\platform-tools\adb.exe" reverse tcp:8081 tcp:8081
flutter run
```

Đăng nhập bằng tài khoản Backend main. Chạy lại `adb reverse` khi kết nối lại thiết bị.
Nếu có nhiều thiết bị, dùng `adb -s <DEVICE_ID> reverse tcp:8081 tcp:8081`
và `flutter run -d <DEVICE_ID>`.

Demo không cần Backend: `flutter run --dart-define=AICOS_MAIN_API=false`;
thu ngân demo: `NV1024 / 123456`.
Đổi Gateway bằng `--dart-define=AICOS_MAIN_BASE_URL=https://<gateway>`.
Chọn chi nhánh làm việc ở màn đăng nhập; danh sách lấy từ Backend.
Mã thương hiệu mặc định là `aicos-cashier-local`, đổi bằng
`--dart-define=AICOS_MAIN_TENANT_CODE=<ma-thuong-hieu>` nếu cần.
Chi tiết dữ liệu hiện tại 3 chi nhánh/9 khu vực/90 bàn và card bàn gọn:
[Cập nhật 10 bàn mỗi khu](docs/COMPACT_TABLES_AND_AREA_DATA.md).
Luồng chọn chi nhánh và dữ liệu khởi tạo:
[Chi nhánh và Sơ đồ bàn thật](docs/MAIN_BRANCH_AND_FLOOR_PLAN.md).
Các cờ `AICOS_API_*` cũ không còn hiệu lực.

Cách bật API mới, đối chiếu UI và tiến độ từng phần:
[Tích hợp Backend main](docs/MAIN_BACKEND_INTEGRATION.md).
Các màn hình nghiệp vụ dùng API main khi chạy mặc định. Tiến độ và giới hạn
kiểm thử thực tế: [Đồng bộ Backend main](docs/MAIN_BACKEND_SYNC_STATUS.md).
Chế độ API cần tài khoản Backend main và runtime tương thích; thanh toán ghi/in bill chưa mở.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.
