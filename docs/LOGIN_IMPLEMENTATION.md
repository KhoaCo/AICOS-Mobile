# Màn hình đăng nhập AICOS Staff

## Phạm vi UI

- Giao diện đăng nhập được chuyển từ thiết kế Google Stitch sang Flutter native.
- Sử dụng font local Be Vietnam Pro và Space Grotesk, logo local của AICOS.
- Có chọn chi nhánh, tài khoản, mật khẩu, hiện/ẩn mật khẩu, ghi nhớ ca và dialog
  hướng dẫn quên mật khẩu.
- Có trạng thái loading và thông báo đăng nhập thất bại.
- Tài khoản demo Thu ngân: `NV1024 / 123456`; Nhân viên phục vụ:
  `NV2048 / 123456`. Đăng nhập tạo session kèm role/permission tương ứng.
- Demo Mode vẫn xác thực cục bộ để chạy UI/test độc lập.
- API Mode gọi `POST /api/v1/identity/auth/login`, hỗ trợ response yêu cầu chọn
  chi nhánh rồi đăng nhập lại bằng `branchId`.
- Access/refresh token chỉ được lưu qua `flutter_secure_storage`, không lưu vào
  source, SharedPreferences hoặc log.
- Khi mở API Mode, ứng dụng đọc token an toàn, kiểm tra `/auth/me` và tự refresh
  nếu access token sắp hết hạn hoặc Backend trả 401.
- Refresh token hết hạn/bị thu hồi sẽ xóa phiên và quay về Login. Lỗi kết nối tạm
  thời hiển thị trạng thái thử lại, không xóa nhầm phiên còn hợp lệ.
- Đăng xuất và đổi tài khoản gọi `/auth/logout` để thu hồi refresh token, sau đó
  luôn xóa token trên thiết bị kể cả khi đang mất mạng.
- Router tập trung chặn `/home`, `/tables`, `/orders`, `/notifications` và
  `/profile` khi chưa có session; truy cập trực tiếp sẽ quay về Login.
- Route không tồn tại có fallback an toàn thay vì màn hình trắng/lỗi route.
- Test màn hình protected phải khởi tạo session rõ ràng, không còn bỏ qua Login
  bằng `initialRoute`.

## File liên quan

- `lib/screens/login_screen.dart`
- `lib/navigation/app_router.dart`
- `lib/repositories/demo_session_repository.dart`
- `lib/main.dart`
- `lib/models/demo_credentials.dart`
- `lib/models/authentication_models.dart`
- `lib/config/app_config.dart`
- `lib/repositories/authentication_repository.dart`
- `lib/repositories/api_authentication_repository.dart`
- `lib/repositories/demo_authentication_repository.dart`
- `lib/services/app_dependencies.dart`
- `lib/services/token_store.dart`
- `lib/widgets/login/`
- `lib/widgets/auth/session_bootstrap_view.dart`
- `lib/screens/profile_screen.dart`
- `lib/widgets/profile/profile_actions_card.dart`
- `lib/theme/app_theme.dart`
- `assets/images/aicos_staff_emblem.png`
- `assets/fonts/`

## Kiểm tra

- Nội dung dùng `SafeArea` và cuộn để tránh overflow khi bàn phím mở.
- `flutter analyze` không có issue và toàn bộ 72/72 Flutter test pass sau khi
  hoàn thiện vòng đời phiên Identity.

## Chạy API Mode

```powershell
flutter run --dart-define=AICOS_API_MODE=true `
  --dart-define=AICOS_API_BASE_URL=http://<IP-máy-chạy-backend>:8080
```

Máy thật không dùng `localhost` để gọi máy phát triển. Debug Android cho phép HTTP
nội bộ; bản release phải dùng HTTPS. Demo Mode là mặc định khi không truyền flag.

## Phần tiếp theo

- HTTP client dùng chung đã hoàn tất; xem `AUTHENTICATED_API_CLIENT.md`.
- Thay repository mock tiếp theo bằng API Mode theo thứ tự master plan, bắt đầu
  từ Sơ đồ bàn và phiên bàn trước Catalog/Ordering.
