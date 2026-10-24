# HTTP client xác thực dùng chung

## Phạm vi

- `AuthenticatedApiClient` là lớp hạ tầng cho các repository API của Mobile.
- Tự đọc access/refresh token từ `TokenStore` dùng chung với Identity.
- Tự gắn `Authorization: Bearer ...` và `Accept: application/json`.
- Chủ động refresh khi access token còn dưới 30 giây.
- Khi API trả `401`, refresh và retry request đúng một lần, không lặp vô hạn.
- Các request đồng thời dùng chung một refresh đang chạy để tránh rotate refresh
  token nhiều lần.
- Refresh token hết hạn hoặc Backend từ chối sẽ xóa secure token và phát
  `SessionExpiredException` cho tầng repository/UI xử lý.

## File liên quan

- `lib/services/authenticated_api_client.dart`
- `lib/services/app_dependencies.dart`
- `lib/services/token_store.dart`
- `test/authenticated_api_client_test.dart`

## Kiểm tra

- Có test Bearer header, refresh chủ động, retry một lần sau `401` và phiên hết hạn.
- Không log token, không lưu token trong source hoặc SharedPreferences.
- `flutter analyze`: không có issue.
- `flutter test`: 77/77 test pass.

## Phần tiếp theo

- Dùng client này trong `ApiTableRepository` cho sơ đồ bàn và phiên bàn.
- Khi `SessionExpiredException` phát sinh từ API nghiệp vụ, xóa session UI và
  điều hướng tập trung về Login.
