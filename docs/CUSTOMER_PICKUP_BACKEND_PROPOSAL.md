# Customer đặt trước — Đề xuất thay đổi Backend (cần duyệt trước khi áp dụng)

Ngày: 2026-11-30. Cơ sở: `CUSTOMER_PICKUP_API_MAPPING.md` (GAP-1…6) và chính sách P1–P6 đã được duyệt theo khuyến nghị.
**Không mục nào dưới đây đã được áp dụng lên môi trường nào.** Chỉ mục 1 đã có code + test trên nhánh Backend riêng (chưa commit/push).

## 1. GAP-4 — Khóa sức chứa slot ổn định giữa các instance Ordering (đã có code, không migration)

- Lỗi: `PickupOrderEndpoints.SaveWithinCapacityAsync` dùng `HashCode.Combine(branchId, slot)` làm khóa `pg_advisory_xact_lock`. Giá trị này ngẫu nhiên theo từng tiến trình .NET, nên hai instance Ordering lấy hai khóa khác nhau cho cùng một slot và có thể cùng thấy "còn chỗ cuối".
- Sửa: khóa theo chuỗi cố định `aicos:pickup-slot:{tenant}:{branch}:{slot UTC}` qua `hashtextextended(chuỗi, 0)`, đúng quy ước các khóa advisory khác trong Ordering (`PickupSlotLock.Name`).
- Phạm vi: 1 file sửa, 1 file mới, không đổi schema, không đổi hợp đồng API.
- Kiểm thử: test đơn vị ổn định tên khóa PASS; 38 test Pickup hiện có PASS (InMemory, không chạy khóa thật). **Hai instance cùng tranh một slot trên PostgreSQL: NOT RUN** (cần môi trường cô lập).
- Nhánh: `feature/pickup-slot-lock-20261130` trong worktree Backend `aicos-be-pickup-audit-20261130`.

## 2. GAP-3 — Idempotency gắn với nội dung đơn (cần migration additive)

**Cập nhật 2026-11-30: đã có code, migration và test trên nhánh Backend `feature/pickup-idempotency-kitchen-gate-20261130` (chưa commit/áp dụng). Xem `docs/CUSTOMER_PICKUP_BACKEND_CHANGES.md` trong repo Backend.**

- Hiện: khóa tra theo `TenantId + CustomerId + IdempotencyKey`; cùng khóa khác nội dung vẫn trả đơn cũ.
- Đề xuất: thêm cột nullable `IdempotencyFingerprint varchar(64)` vào `ordering.orders` (SHA-256 của chi nhánh, slot, danh sách món/tùy chọn/ghi chú đã chuẩn hóa). Gặp lại khóa: cùng vân tay → 200 đơn cũ; khác → 409 `pickup.request_key_conflict`. Đơn cũ (cột NULL) giữ hành vi hiện tại.
- SQL review (không chạy): `ALTER TABLE ordering.orders ADD COLUMN "IdempotencyFingerprint" varchar(64) NULL;` — additive, khôi phục không cần.
- Mobile đã sinh khóa mới cho mỗi nội dung mới nên không phụ thuộc mục này, nhưng cần để chặn client khác.

## 3. GAP-6 — Cổng "hiện cho bar từ giờ hẹn trừ N phút" (cần migration additive ở Kitchen)

**Cập nhật 2026-11-30: đã làm cùng nhánh trên (cột `release_at_utc`, `PickupReleaseWorker`).**

- Hiện: ticket đã trả của đơn hẹn giờ hiện ngay ở hàng chờ pha và in sticker ngay; chỉ xếp ưu tiên theo giờ hẹn.
- Đề xuất: Kitchen lưu `ReleaseAtUtc` (nullable) = giờ hẹn − `Kitchen:PickupLeadMinutes` (mặc định 10, theo P4). Hàng chờ, batch và tạo sticker chỉ tính ticket có `ReleaseAtUtc` null hoặc đã qua. Một worker nhỏ đẩy thông báo ticket mới khi tới giờ.
- Trong khi chờ: dùng cấu hình sẵn có `AdvanceDays = 0` cho các chi nhánh bật đặt trước (đặt trong ngày), như P4 đã duyệt.

## 4. GAP-5 — Hết hạn giữ chỗ khi QR đang chờ, và thanh toán đến muộn (chính sách tiền)

**Cập nhật 2026-11-30: chọn hướng không cần liên lạc thêm giữa các dịch vụ — mã thanh toán của đơn đặt trước hết hạn không muộn hơn hạn giữ chỗ và không tạo mã sau hạn (Payment, `payment.order_hold_expired`). Tiền đến muộn dùng đối soát `PaidLate` sẵn có. Không còn trường hợp "QR còn sống mà đơn đã hủy".**

- P3 đã duyệt hướng: không hủy đơn ngay nếu giao dịch của đơn còn `Pending` chưa hết hạn ở nhà cung cấp; chờ thêm một khoảng ngắn cấu hình rồi mới hủy.
- Đề xuất kỹ thuật: Ordering hỏi Payment (nội bộ, theo orderId) trước khi hủy; hoặc Payment phát sự kiện "đang chờ" để Ordering gia hạn `PaymentDueAtUtc` một lần. Cần chọn một trong hai trước khi viết code.
- P6: tiền về sau khi đơn đã hủy/hết hạn hiện bị bỏ qua im lặng. Đề xuất đánh dấu giao dịch `PaidLate` (đã có cột `PaidLate` ở Payment) vào danh sách đối soát cho nhân viên; **không** tự hoàn tiền, **không** cộng điểm, **không** hồi sinh đơn. Cần xác nhận luồng đối soát hiện có trước khi code.

## 5. GAP-1/2 và khoảng trống mới phát hiện

- GAP-1 (khung giờ cần đăng nhập): giữ nguyên theo P1.
- GAP-2 (giờ mở cửa cấu hình chung): giữ nguyên cho MVP, ghi nhận.
- GAP-7 (mới): khách không có API liệt kê nhà cung cấp thanh toán đang bật ở chi nhánh; app hiện dùng mã nhà cung cấp cấu hình khi build (`AICOS_PICKUP_PROVIDER`, mặc định `PayOS`). Đề xuất endpoint đọc `GET /payments/methods?branchId` cho khách (additive, không schema).
- GAP-8 (mới): đơn đặt trước không có tra theo khóa; app khôi phục bằng gửi lại cùng yêu cầu (cùng khóa, cùng nội dung ⇒ cùng đơn).

## 6. Việc cần bạn duyệt

1. Giữ nhánh khóa slot (mục 1) để Codex commit/push và đưa vào Backend main không?
2. Cho phép viết migration mục 2 và 3 (chỉ tạo file migration + test, chưa áp dụng lên `aicos-main`)?
3. Chọn hướng cho mục 4 (hỏi Payment trước khi hủy, hay gia hạn bằng sự kiện).
