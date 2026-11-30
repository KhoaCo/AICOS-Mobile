# payOS thật — đề xuất schema `bank_qr_payload` (CHƯA áp dụng) — 24/11/2026

**Chưa chạy trên bất kỳ database nào.** Đây là đề xuất để duyệt ở Gate C bước C1. Migration EF đã sinh **offline** (không kết nối DB) và nằm trong worktree sạch Backend, chưa commit:

- `src/Services/Payments/AICOS.Payments.Api/Persistence/Migrations/20261124161452_PaymentsBankQrSnapshot.cs` (+ `.Designer.cs`) và `PaymentsDbContextModelSnapshot.cs` đã cập nhật.

## Thay đổi

Additive, nullable, không default, không index, không khóa dài (PostgreSQL 16: `ADD COLUMN` nullable không ghi lại bảng):

| Bảng | Cột | Kiểu |
|---|---|---|
| `payment.payments` | `bank_qr_payload` | `character varying(512)` NULL |
| `payment.session_bill_attempts` | `bank_qr_payload` | `character varying(512)` NULL |

Dữ liệu hiện có: `payments` = 4 dòng Cash, `session_bill_attempts` = 8 dòng Cash ⇒ không có attempt payOS cần backfill; cột mới của các dòng này là NULL và đúng nghĩa "không có QR ngân hàng".

## Thứ tự bắt buộc

Cột phải có **trước** khi ảnh Payments mới chạy (EF chọn cột này trong mọi truy vấn `payments`/`session_bill_attempts`). Ảnh cũ vẫn chạy bình thường khi cột đã tồn tại (EF cũ bỏ qua cột lạ) ⇒ expand trước, đổi ảnh sau, rollback ảnh không cần rollback cột.

## SQL (một transaction, sau khi backup đã verify)

```sql
-- EXPAND (idempotent)
BEGIN;
SET LOCAL lock_timeout = '5s';
ALTER TABLE payment.payments               ADD COLUMN IF NOT EXISTS bank_qr_payload character varying(512) NULL;
ALTER TABLE payment.session_bill_attempts  ADD COLUMN IF NOT EXISTS bank_qr_payload character varying(512) NULL;
COMMIT;
```

Schema `payment` không có `__EFMigrationsHistory` (`MigrateOnStartup=false`, migration áp thủ công như T7/T8) ⇒ không ghi history.

## Verify (chỉ đọc)

```sql
SELECT table_name, column_name, data_type, character_maximum_length, is_nullable
FROM information_schema.columns
WHERE table_schema='payment' AND column_name='bank_qr_payload' ORDER BY table_name;
-- kỳ vọng 2 dòng: payments, session_bill_attempts | character varying | 512 | YES
SELECT count(*) FROM payment.payments;                -- kỳ vọng vẫn 4
SELECT count(*) FROM payment.session_bill_attempts;   -- kỳ vọng vẫn 8
SELECT count(*) FROM payment.payments WHERE bank_qr_payload IS NOT NULL;              -- 0
SELECT count(*) FROM payment.session_bill_attempts WHERE bank_qr_payload IS NOT NULL; -- 0
```

Và so sánh fingerprint (số dòng + hash dòng) của 10 database trước/sau: chỉ `aicos_payment` đổi cấu trúc, số dòng không đổi.

## Rollback

Ưu tiên giữ cột (vô hại, nullable). Chỉ khi bắt buộc và khi **không** còn ảnh Payments mới đang chạy:

```sql
BEGIN;
ALTER TABLE payment.payments               DROP COLUMN IF EXISTS bank_qr_payload;
ALTER TABLE payment.session_bill_attempts  DROP COLUMN IF EXISTS bank_qr_payload;
COMMIT;
```

Nếu đã có attempt payOS mang QR, DROP làm mất QR ngân hàng của chúng (vẫn còn checkout URL và đối soát bằng webhook/truy vấn) ⇒ dump trước.

## Chính sách dữ liệu

- Payload công khai theo bản chất (chuỗi VietQR của tài khoản nhận) nhưng chứa số tài khoản nhận: không log, không đưa vào audit/analytics; chỉ xuất ra API cho vai trò thu ngân/quản lý qua endpoint hiện có và chỉ khi attempt PENDING.
- Không lưu khóa payOS ở đây; khóa vẫn ở `payment_providers` mã hóa bằng `SecretProtector`.
- Không tạo lại payload từ checkout URL; cột chỉ nhận giá trị đã qua `PayOsBankQr.TryValidate`.

## Bổ sung bắt buộc: quyền cột (25/11/2026)

Role `payment_svc` chỉ có UPDATE theo **cột** trên `payment.session_bill_attempts`; `payments` có UPDATE toàn bảng. Ngay sau expand phải chạy:

```sql
GRANT UPDATE (bank_qr_payload) ON payment.session_bill_attempts TO payment_svc;
```

Nếu thiếu, `POST /bills/{id}/payments/qr` trả 500 (`42501`) **sau khi** payOS đã tạo link, để lại attempt PENDING không URL. Rollback: `REVOKE UPDATE (bank_qr_payload) ON payment.session_bill_attempts FROM payment_svc;`. Đã áp ở DB local lúc 18:3x UTC ngày 25/11.
