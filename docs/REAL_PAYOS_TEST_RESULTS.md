# payOS thật — kết quả test an toàn (R1) — 24/11/2026

Tất cả test dưới đây dùng **double HTTP** cho payOS (`FakePayOsApi`, chữ ký HMAC tự tính bằng khóa giả `isolated-payos-checksum-not-a-real-key`) và EF InMemory/TestServer. **Không** gọi payOS thật, **không** có khóa thật, **không** chạm database/container vận hành. Đây không phải E2E PostgreSQL, không phải E2E điện thoại/ngân hàng.

## Backend (worktree sạch `aicos-payos-bankqr-20261124`, từ `origin/main` 514ef53)

| Lượt chạy | Kết quả |
|---|---|
| `dotnet test tests/AICOS.Services.IntegrationTests --filter "FullyQualifiedName~PayOs\|FullyQualifiedName~TakeawayPayOs"` | **84 PASS / 2 SKIP / 0 FAIL** (2 SKIP là test PostgreSQL cần biến môi trường) |
| Toàn bộ `AICOS.Services.IntegrationTests` | **801 PASS / 69 SKIP / 0 FAIL** (3 phút 25 giây). 69 SKIP = test cần PostgreSQL thật, giống baseline |

Test mới (27) trong `tests/AICOS.Services.IntegrationTests/PayOsBankQrTests.cs`; `PayOsBillFixture` (`PayOsBillTests.cs`) thêm `BankQr`/`BuildQr` để phản hồi create đã ký có `qrCode`+`bin`:

- **Validator `PayOsBankQr` (12):** giá trị CRC chuẩn (`"123456789"` → `29B1`); QR động đúng được chấp nhận (có/không BIN); CRC sai; sai số tiền / tài khoản / BIN / nội dung / GUID NAPAS / dịch vụ, thiếu tài khoản cấu hình; QR tĩnh (`01=11`), sai tiền tệ/quốc gia, thiếu tag 62; trùng tag, giá trị ngắn hơn độ dài khai báo, dư byte sau CRC; null/rỗng/khoảng trắng/URL checkout/chuỗi ngắn; ký tự không ASCII, quá dài.
- **Bill (6 test, 9 ca):** trả QR ngân hàng đã xác minh cạnh `checkoutUrl` không đổi, đọc lại và retry vẫn đúng một QR, chỉ **1** lần POST tạo link; không có `qrCode` ⇒ chỉ có checkout; QR sai tiền / sai tài khoản / sai CRC / là checkout URL ⇒ **không lưu** (cột DB null) nhưng checkout còn; công tắc StaffPayments tắt không xóa QR của attempt đang chờ; mất ACK ⇒ không bịa QR, không tạo link thứ hai; attempt FAILED/PAID ⇒ `bankQrPayload=null`.
- **Takeaway (4 test, 6 ca):** trả `bankQrPayload`/`bankQrFormat` cộng thêm, `qrPayload` vẫn là checkout URL, đọc lại đúng cùng QR, 1 POST; không có QR ⇒ null; QR sai tiền / sai nội dung / là URL ⇒ null; hết hạn ⇒ null, còn hạn ⇒ có lại, `Confirmed` sau truy vấn ⇒ null.
- Test payOS cũ (Bill/Takeaway/Webhook/Return, forged callback, switch-off, cross-branch) **vẫn PASS không sửa assert**, chứng minh tương thích ngược.

## Mobile (`AICOS-Mobile`)

| Lượt chạy | Kết quả |
|---|---|
| `flutter analyze` | **0 issues** |
| `flutter test --dart-define=AICOS_MAIN_API=false` (toàn bộ) | **837 PASS / 10 SKIP / 0 FAIL** |
| `test/payos_bank_qr_test.dart` (mới, 12) | PASS: CRC chuẩn; từ chối khác số tiền/CRC hỏng/URL/rỗng/dư byte/không ASCII/quá dài/QR tĩnh/sai tiền tệ/sai quốc gia; Takeaway giữ checkout + lộ QR đã xác minh, không lộ QR sai-tiền/CRC hỏng/sai format/là URL/đơn đã `Confirmed`; Bill phân tích + `verifiedBankQr`; widget hiện QR ngân hàng **thay** QR checkout, và quay về QR checkout có nhãn "Chưa có QR ngân hàng" khi không có QR hợp lệ |
| Test payOS/Takeaway/Bill cũ (`payos_payment_test`, `takeaway_qr_payment_test`, `takeaway_sandbox_test`, `session_qr_payment_screen_test`) | PASS không sửa assert (360/393/430 px) |

## Không kiểm chứng được ở lượt này

- Cấu trúc `qrCode` thật của payOS và việc app ngân hàng thật quét được: **NOT RUN** (cần Gate D).
- Áp migration/SQL lên PostgreSQL: **NOT RUN** (chưa được duyệt); chỉ có migration EF sinh offline (không kết nối DB) và biên dịch/model snapshot khớp.
- Tunnel/HTTPS, đăng ký webhook, bật cờ, chuyển tiền: **NOT RUN** (các gate chưa được duyệt).
- Build ảnh Docker Payments từ worktree sạch: **NOT RUN**.
