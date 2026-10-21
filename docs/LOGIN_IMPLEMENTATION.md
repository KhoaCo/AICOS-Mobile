# Màn hình đăng nhập AICOS Staff

## Phạm vi UI

- Giao diện đăng nhập được chuyển từ thiết kế Google Stitch sang Flutter native.
- Sử dụng font local Be Vietnam Pro và Space Grotesk, logo local của AICOS.
- Có chọn chi nhánh, tài khoản, mật khẩu, hiện/ẩn mật khẩu, ghi nhớ ca và dialog
  hướng dẫn quên mật khẩu.
- Có trạng thái loading và thông báo đăng nhập thất bại bằng dữ liệu demo.
- Tài khoản demo Thu ngân: `NV1024 / 123456`; Nhân viên phục vụ:
  `NV2048 / 123456`. Đăng nhập tạo session kèm role/permission tương ứng.
- Xác thực hoàn toàn cục bộ và điều hướng đến `/home`; chưa tích hợp backend.

## File liên quan

- `lib/screens/login_screen.dart`
- `lib/models/demo_credentials.dart`
- `lib/widgets/login/`
- `lib/theme/app_theme.dart`
- `assets/images/aicos_staff_emblem.png`
- `assets/fonts/`

## Kiểm tra

- Nội dung dùng `SafeArea` và cuộn để tránh overflow khi bàn phím mở.
- Các lần kiểm tra formatter, analyze và widget test được ghi trong
  `IMPLEMENTATION_LOG.md`.
