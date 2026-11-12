# Kết nối Flutter với Backend local qua Android

## Bổ sung 2026-11-12: giữ mapping trong phiên Flutter

Sau các lần chạy lại, mapping reverse 8081 tiếp tục được quan sát là trống trong khi Gateway/Identity vẫn HTTP 200. Chưa xác định thao tác nào xóa mapping; không kết luận Flutter tự xóa cổng.

Runner `scripts/run-local.ps1` giờ tạo một PowerShell job trong thời gian chạy Flutter: mỗi 5 giây kiểm tra đúng device đã chọn, chỉ khôi phục reverse 8081 nếu thiết bị authorized và mapping thiếu. Không restart adb, không chạm port khác, container, Firewall hoặc database. Job dừng/dọn trong finally khi Flutter kết thúc. PrepareOnly chỉ nối một lần, không để lại watcher; F5 preLaunchTask hiện vẫn là PrepareOnly.

Dùng `./scripts/run-local.ps1 -DeviceId 506e58f8` thay cho `flutter run` nếu cần tự phục hồi mapping trong phiên terminal. Gõ `flutter run` trực tiếp không kích hoạt runner/watch job. Với app đang mở, PrepareOnly phục hồi ngay mà không cài lại app.

Parser và PrepareOnly kiểm tra thực tế PASS; watcher smoke chạy với mapping đang tồn tại rồi dọn job. Chưa cố ý xóa mapping trong phiên app của người dùng để thử recovery, chưa tạo thêm phiên Flutter hoặc chứng nhận gửi đơn thành công.

Cập nhật 2026-11-07. App mặc định dùng `http://127.0.0.1:8081`; Docker Gateway chỉ publish trên loopback của máy tính. Với điện thoại, địa chỉ này cần ADB reverse để chuyển cổng sang máy tính. Cùng Wi-Fi không thay thế chuyển cổng trong cấu hình hiện tại.

## Chẩn đoán thực tế

- Backend/container đang chạy. GET Gateway `/health/live` trên máy tính trả 200; route Identity `/auth/me` trả 401 đúng khi không có token.
- Điện thoại `506e58f8` đang authorized nhưng `adb reverse --list` rỗng ở hai lần kiểm tra riêng biệt. Đã xác nhận mapping bị mất; không có bằng chứng để kết luận chính xác thao tác nào đã xóa mapping. Rút/kết nối lại USB, reboot hoặc ADB reset có thể làm mapping mất.
- Sau khi chạy script chuẩn bị, mapping `tcp:8081 → tcp:8081` xuất hiện. GET `/health/live` từ Android thật trả **HTTP 200, Healthy**.
- Không restart container, sửa Firewall, đổi database hoặc deploy code Backend mới để xử lý lỗi này.

## Chạy local

```powershell
.\scripts\run-local.ps1
```

Script tìm adb/Flutter từ `android/local.properties`, có fallback Android SDK trong LOCALAPPDATA; không cần thêm adb vào PATH. Nó kiểm tra Gateway và GET branches active của tenant local, kiểm tra thiết bị authorized, thiết lập và xác minh ADB reverse, rồi chạy Flutter với `AICOS_MAIN_API=true` và `AICOS_MAIN_BASE_URL=http://127.0.0.1:8081`.

Khi nhiều thiết bị:

```powershell
.\scripts\run-local.ps1 -DeviceId 506e58f8
```

Chỉ chuẩn bị kết nối, không mở app:

```powershell
.\scripts\run-local.ps1 -PrepareOnly
```

VS Code cấu hình debug **AICOS-Mobile** có preLaunchTask gọi PrepareOnly trước F5. Nếu có nhiều Android devices, PrepareOnly nối cổng cho các thiết bị authorized để thiết bị được IDE chọn dùng được Gateway. Profile/release configurations giữ nguyên. Browser/web không dùng ADB; không dùng runner này để launch Chrome.

`flutter run` trực tiếp không chạy script hoặc VS Code preLaunchTask. Nếu chuyển cổng bị mất trong một phiên debug đang mở, chạy PrepareOnly để phục hồi rồi thử lại thao tác trong app. Khi kết nối lại thiết bị hoặc khởi động lại app, dùng runner/F5 để chuẩn bị kết nối tự động.

## Kiểm tra và giới hạn

- PowerShell parser và JSON/JSONC configs: PASS.
- Flutter formatter: 195 file không thay đổi; analyzer 0 issues; 4 test login/branch (HTTP mock) PASS. Các test này không thay thế bằng chứng HTTP thật từ điện thoại.
- Runner PrepareOnly chạy trên điện thoại thật: PASS; reverse mapping xác minh lại: PASS.
- HTTP từ điện thoại tới Gateway sau PrepareOnly: 200 Healthy.
- Chưa khởi chạy thêm một phiên Flutter/F5 để tránh thay thế phiên đang dùng; run branch dùng Flutter SDK đã cấu hình. Không sửa Dart/UI, Gradle hoặc Android network policy.
- Script dừng với lỗi rõ nếu Gateway/Identity chưa lên, chưa có thiết bị authorized hoặc chọn nhầm device. Không tự start/recreate Backend, chạy migration hoặc sửa dữ liệu.
