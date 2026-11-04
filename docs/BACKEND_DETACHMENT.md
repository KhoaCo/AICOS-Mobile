# Gỡ kết nối Backend cũ — 2026-11-02

## Trạng thái hiện tại

Mobile chỉ chạy giao diện và dữ liệu demo cục bộ, chưa kết nối Backend main.
Các màn hình, theme, tài khoản demo, phân quyền UI, order tại bàn/mang về,
bill/thanh toán demo và điều hướng được giữ lại. Đây không phải dữ liệu thật
hoặc bằng chứng Backend/Bar đã xử lý giao dịch.

Chạy bằng `flutter run`. Đăng nhập demo thu ngân: `NV1024 / 123456`;
phục vụ: `NV2048 / 123456`. Vẫn phải đăng nhập trước khi vào các trang được bảo vệ.

## Phần đã gỡ

- `lib/config/app_config.dart`: bỏ Base URL và cờ `AICOS_API_MODE` cũ.
- Sáu repository `api_*`: authentication, catalog, table map/detail, ordering
  và staff operations; không giữ các endpoint/JSON mapping của BE cũ trong app.
- HTTP client xác thực, refresh token, secure token store và startup khôi phục
  phiên qua API; bỏ bootstrap widget chỉ phục vụ luồng đó.
- Dependency trực tiếp `http`, `flutter_secure_storage`; cập nhật lockfile và
  các plugin registrant được Flutter sinh tự động.
- Bảy test HTTP adapter cũ và test bootstrap API cũ được bỏ cùng phần triển khai
  đã gỡ. Đây là test bị loại khỏi scope, không phải test được chạy thành công.

## Phần điều chỉnh

- `AppDependencies` chỉ cung cấp repository demo/mock qua các interface hiện có.
- App khởi động ở đăng nhập; không đọc/refresh token BE cũ. Các dart-define API
  cũ không còn tác dụng, kể cả khi truyền nhầm lúc chạy.
- Login, Home, Bàn và Tạo đơn không còn phụ thuộc API client cũ. Giữ lỗi hết phiên
  trong model xác thực chung, không gắn với HTTP transport.
- Request ID cho tạo đơn dùng bộ sinh ID độc lập thay vì bộ đếm cục bộ theo màn
  hình, tránh trùng key giữa các lần mở màn khi repository dùng chung.
- Giữ bản sửa chiều cao login không âm và test responsive 0/30/360/393/430px đã
  có trước task; chỉ cập nhật cách khởi tạo app trong test cho API constructor mới.

Không truy cập/xóa token đã lưu trên thiết bị, không thay đổi database,
container, credentials, repository BE, Gradle hoặc cấu hình bảo mật Android.
Khi tích hợp main cần xác định lại token storage namespace để không tái dùng
token cũ. Các báo cáo API cũ vẫn được giữ làm lịch sử.

## Kiểm thử

Kết quả cuối cùng được ghi trong `IMPLEMENTATION_LOG.md`. Test
`offline_repositories_test.dart` chặn việc tạo HTTP client, xác minh đăng nhập
demo đúng/sai, catalog, bảng và staff operations vẫn dùng được cục bộ. Đây là
test Mobile với dữ liệu demo, không phải integration test của Backend main.

## Bước tiếp theo

Audit API/role/JSON của Backend main, chốt phạm vi tích hợp rồi viết adapter mới
qua các repository interface. Không tự nối UI vào main chỉ bằng đổi Base URL.
