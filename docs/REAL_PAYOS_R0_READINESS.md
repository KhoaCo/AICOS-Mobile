# payOS thật — R0 baseline và R1 (QR ngân hàng): trạng thái sẵn sàng — 24/11/2026

Phạm vi lượt này: R0 (baseline chỉ đọc) + phần chuẩn bị/test an toàn của R1 (hợp đồng QR ngân hàng cộng thêm). **Chưa nhập khóa, chưa mở HTTPS, chưa bật payOS, chưa tạo link, chưa chuyển tiền, chưa commit/push, chưa đổi database vận hành.** WIP T7/T5 trong worktree cũ giữ nguyên.

## 1. Kết luận ngắn

- Code Backend + Mobile cho **QR ngân hàng thật (VietQR/EMV từ `qrCode` của payOS)** đã xong và có test; chạy trong worktree sạch từ `origin/main`. Nó **không** thay đổi nghĩa của `checkoutUrl`/`qrPayload` cũ.
- **Chưa thể chạy tiền thật.** Còn 6 blocker (mục 5); 3 blocker là việc của bạn (khóa payOS, quyết định ingress, số tiền/đơn thử), 3 là việc của tôi/Codex sau khi bạn duyệt (schema, build ảnh Payments, script sửa guard cũ).
- Chưa có bằng chứng cấu trúc `qrCode` thật của payOS. Validator **nghiêm và fail-safe**: sai/thiếu thì không có QR ngân hàng, Mobile quay về QR mở trang payOS có nhãn rõ "không phải QR quét trực tiếp bằng app ngân hàng". Gate D là lần đầu xác minh cấu trúc thật.

## 2. Baseline đã đo (chỉ đọc)

| Mục | Kết quả |
|---|---|
| Mobile | `main`/`3ede5b7` đã push; còn WIP T5 + tài liệu chưa commit (Codex làm) cộng thay đổi QR ngân hàng của lượt này |
| Backend | `origin/main` = `514ef53` (PR #50/#51 đã merge). Worktree sạch cho payOS: `C:\Users\ASUS\AppData\Local\Temp\aicos-payos-bankqr-20261124`, nhánh `be/payos-bank-qr-20261124`, chưa commit |
| WIP giữ nguyên | worktree `aicos-payment-main-integration-20261119` (nhánh `be/line-cancel-20261124`): T7/T5 + 4 file payOS (`docs/PAYOS_STAFF_PAYMENTS.md`, `scripts/Save-PayOsLocalCredentials.ps1`, `docs/PAYOS_LIVE_SETUP_PROGRESS.md`, `scripts/Start-PayOsLocalTunnel.ps1`). Không sửa, không chạy `-Run` |
| Container | 10 container `aicos-main-*` đang chạy (order, kitchen, payment, table, reporting, gateway, menu, identity, redis, postgres) |
| Payments | container `d62676000d6b…`, ảnh `aicos-main/payment:nocharge-20261124-2401be4d` (`sha256:8ed690f91a2d…`); `Database__MigrateOnStartup=false`; **không có biến `Payments__PayOs__*` nào** ⇒ `StaffPaymentsEnabled=false`, không có ReturnUrl/ResultPageUrl/ReceivingAccountNumber/MerchantTenantId |
| DB `aicos_payment` | **không có** dòng `payment_providers`, **không có** `merchant_settings`; `payments` = 4 dòng Cash/Succeeded; `session_bill_attempts` = 8 dòng Cash/SUCCEEDED; chưa có cột `bank_qr_payload`; schema `payment` không có bảng `__EFMigrationsHistory` (migration áp thủ công bằng SQL như T7/T8) |
| Gateway | alias `gateway` trên `aicos-main_default` có; `GET /api/v1/payments/payos/return` với header read-only trả 302 |
| Chi nhánh | tenant `a9bb6a51-d073-4a4b-8c7d-b0f9dd731ef0`; **Nguyễn Huệ (Q.1) = `4b0d7554-ce15-411c-b7bf-86a7540f7448`** (đã chọn cho pilot); Hồ Con Rùa `4f04dcdc-…`, Phan Xích Long `6bb141f9-…` phải **không** có merchant setting PayOS |
| Khóa payOS | thư mục `%LOCALAPPDATA%\AICOS\payos-staff` **rỗng**: chưa có `credentials.dpapi.json` |
| Tunnel | `cloudflared 2026.11.1` đã có, SHA256 `341deda3…8955e35` khớp bản official; **không có tiến trình cloudflared**, không có bản ghi tunnel, cổng 18081 trống |
| `Start-PayOsLocalTunnel.ps1 -Check` | **FAIL "Payments runtime mismatch"** (đã chạy chỉ đọc): script cứng id container `f84c1a13…` / ảnh `e5b000fe…`, nay là `d6267600…` / `8ed690f9…` |
| `Apply-LocalPayOsPayment.mjs` | **không dùng lại được**: cứng id/ảnh cũ và từ chối chạy nếu đã có `PAYOS_LOCAL_RUNTIME_RESULT.json` |

## 3. Hợp đồng QR ngân hàng (R1) — cộng thêm, tương thích ngược

- Payments tạo link payOS như cũ (`POST /v2/payment-requests`, chữ ký HMAC bao cả `qrCode`). Nếu phản hồi đã ký hợp lệ có `qrCode`, Backend chỉ nhận khi `PayOsBankQr.TryValidate` đúng: CRC-16/CCITT-FALSE đúng; khởi tạo động (`01=12`); `53=704`, `58=VN`; `54` = đúng số tiền; tag 38 GUID `A000000727` + dịch vụ `QRIBFTTA`; **số tài khoản = `ReceivingAccountNumber`**; BIN khớp `bin` payOS trả (nếu có); nội dung (tag 62/08) = `description` đã gửi; không trùng tag, không dư byte, ≤512 ký tự ASCII. Không đạt ⇒ ghi cảnh báo (mã lý do, không log payload) và attempt **không có QR ngân hàng**; `checkoutUrl` vẫn dùng được.
- Lưu cùng attempt: `payment.payments.bank_qr_payload` (Takeaway) và `payment.session_bill_attempts.bank_qr_payload` (Bill) — cột nullable, 512 ký tự. Restart/đọc lại trả đúng QR cũ, **không gọi payOS tạo link thứ hai**.
- Takeaway `GET/POST …/staff/takeaway/{orderId}/payos` (Version 3): thêm `bankQrPayload`, `bankQrFormat="VietQR-EMV"`; `qrPayload` vẫn là checkout URL. Bill: `BillAttemptView` thêm `bankQrPayload`, `bankQrFormat`. Chỉ có khi attempt **PENDING** + PayOS (Takeaway còn yêu cầu chưa hết hạn); attempt đã PAID/FAILED/hết hạn ⇒ `null`.
- Mobile: `lib/utils/vietqr_payload.dart` tự kiểm CRC/định dạng/số tiền lần nữa; chỉ vẽ khi hợp lệ, không bao giờ dựng QR từ checkout URL. Có QR ngân hàng ⇒ chỉ hiện QR đó ("Quét bằng ứng dụng ngân hàng…"); không có ⇒ QR mở trang payOS kèm dòng "Chưa có QR ngân hàng cho giao dịch này".
- Xác nhận thanh toán vẫn **chỉ** do webhook có chữ ký hoặc truy vấn payOS ở Backend; Mobile không xác nhận tiền.

### Giới hạn đã biết (phải đọc)

1. **Mất ACK sau khi payOS đã tạo link**: payOS không trả lại `qrCode` khi truy vấn và AICOS cấm tạo link thứ hai ⇒ attempt đó **không có QR ngân hàng**, chỉ khôi phục bằng webhook/truy vấn (đã có test khóa hành vi này). Khách vẫn có thể trả nếu người thu dùng link checkout (đã lưu nếu ACK về) — nếu không, đối soát như hiện nay.
2. Cấu trúc `qrCode` thật chưa được quan sát; CRC chỉ chứng minh định dạng, tính xác thực đến từ HMAC của phản hồi create.
3. Attempt payOS cũ: **không có** (DB chỉ có Cash) ⇒ không cần backfill; sau khi thêm cột, attempt tạo trước đó (nếu có) hiện `bankQrPayload=null` và dùng đường dự phòng.

## 4. Việc script cũ cần sửa trước khi dùng (chưa làm, chờ duyệt)

- `Start-PayOsLocalTunnel.ps1`: thay guard cứng id/ảnh Payments bằng so khớp động (đang chạy + có cờ `MigrateOnStartup=false` + `StaffPaymentsEnabled` đúng giai đoạn); giữ allowlist proxy, hash cloudflared, không ghi đè bản ghi tunnel.
- Script nạp khóa từ DPAPI vào provider (`Set-PayOsProviderFromDpapi.ps1`, Gate A) **đã viết** ở lượt sau, thử với Gateway giả; chưa chạy với dữ liệu thật. Xem blocker B2.
- `Apply-LocalPayOsPayment.mjs` thay bằng quy trình `recreate-container.mjs` (đã dùng cho T7/T8/T10: giữ nguyên toàn bộ cấu hình, chỉ đổi ảnh/biến listed, có container dự phòng và rollback).

## 5. Blocker và người xử lý

| # | Blocker | Chặn gate | Ai | Cách gỡ |
|---|---|---|---|---|
| B1 | Chưa có khóa payOS (Client ID, API key, Checksum key) và số tài khoản nhận trong DPAPI | A | **Bạn** | Gate A bước A1 (nhập ẩn trong console riêng). Tôi không đọc/hiển thị giá trị |
| B2 | Chưa có đăng nhập SuperAdmin/BrandAdmin dùng được (file credential cũ không còn). Script nạp khóa **đã viết** (`Set-PayOsProviderFromDpapi.ps1`, thử với Gateway giả) | A | Bạn | Bạn gõ ẩn mật khẩu SuperAdmin + BrandAdmin trong console riêng khi chạy `-Check`/`-Apply`; bạn đọc script trước |
| B3 | Cột `bank_qr_payload` chưa có trong DB vận hành | C | Tôi, **bạn duyệt** | Gate C bước C1: backup + SQL expand (xem `REAL_PAYOS_SCHEMA_PROPOSAL.md`). Phải làm **trước** khi đổi ảnh Payments, nếu không mọi truy vấn Payments lỗi |
| B4 | Ảnh Payments có tính năng QR ngân hàng chưa build | C | Tôi | Build từ worktree sạch sau khi Codex commit nhánh `be/payos-bank-qr-20261124` (ưu tiên build từ commit có SHA) |
| B5 | Public HTTPS: Quick Tunnel đổi URL mỗi lần ⇒ phải đăng ký lại webhook payOS và đổi `ReturnUrl`/`ResultPageUrl`/`CallbackUrl` mỗi lần mở; script `-Check` hỏng guard cũ | B | **Bạn quyết**, tôi sửa script | Bạn chọn: Quick Tunnel tạm thời (rủi ro: mất URL khi tắt máy) hoặc tên miền cố định (cần domain + Cloudflare account) |
| B6 | Chưa có đơn thử, số tiền và tài khoản người trả được duyệt | D | **Bạn** | Tôi đề xuất: 1 đơn Takeaway ≤ 10.000 đ (chuyển lại tay sau), rồi 1 Bill tại bàn ≤ 10.000 đ; người chuyển là bạn, tài khoản của bạn |

Thứ tự gate và lệnh cụ thể: `REAL_PAYOS_ACTIVATION_RUNBOOK.md`. Kết quả test: `REAL_PAYOS_TEST_RESULTS.md`. Schema: `REAL_PAYOS_SCHEMA_PROPOSAL.md`.
