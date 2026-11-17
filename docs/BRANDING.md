# Logo AICOS

## Nguồn chính thức

- Ảnh do người dùng cung cấp: `assets/images/aicos_logo.jpg` (1426×1103).
- SHA256: `5B5A1282A7FBCA49631E4C56392DA8CF37C1CE747453EDB499C80460563C6097`.
- Giữ nguyên bytes ảnh gốc. Widget chỉ cắt khoảng trắng ngoài bằng layout; bản in chuyển đơn sắc khi render.
- Dùng chung `lib/widgets/aicos_logo.dart`. Không vẽ lại logo bằng icon cốc cà phê.

## Phạm vi đã thay

- Đăng nhập, Home, Cashier Dashboard, header hóa đơn/thanh toán, preview tem Barista và hóa đơn khách.
- Icon Android, iOS, macOS, Web/favicon: 32 PNG; splash Android và iOS.
- Đã bỏ asset emblem cũ và đăng ký logo mới trong `pubspec.yaml`.
- Các icon cà phê biểu thị món/chức năng vẫn được giữ. Repository hiện không có Windows app.

## Tạo lại icon

Từ thư mục Mobile, chạy `powershell -NoProfile -File scripts/update-brand-icons.ps1`.
Script dùng ảnh gốc, crop khoảng trắng và chừa safe inset; không thêm dependency hoặc thay Gradle.
Android splash có bản sao ảnh tại `android/app/src/main/res/drawable-nodpi/aicos_logo.jpg`; khi đổi ảnh gốc phải cập nhật bản sao này.

## Kiểm chứng

Hash ảnh nguồn và asset trùng nhau. Đã kiểm tra trực quan icon Web 192px; Flutter regression kiểm tra layout các màn liên quan.
Android debug APK build PASS; analyzer 0 issues.
Chưa kiểm tra icon/splash trên thiết bị iOS/macOS thật.
