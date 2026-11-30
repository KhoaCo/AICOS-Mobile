# Customer đặt trước (Pickup) — Bảng ánh xạ API và khoảng trống

Ngày audit: 2026-11-30. Nguồn Backend: `main` @ 5cfea68 (worktree chỉ đọc). Nguồn Mobile: `main` @ 083b7f6.
Nguyên tắc: **tái dùng cái đã có; không coi API tồn tại là an toàn mặc định.** Mỗi dòng ghi REUSE (dùng nguyên), EXTEND (cần thêm nhỏ, additive) hoặc GAP (thiếu/rủi ro).

## 1. Bảng API

| # | Việc cần | API / thành phần có sẵn | Quyền | Đánh giá |
|---|---|---|---|---|
| 1 | Danh sách chi nhánh, menu | `GET /api/v1/branches`, menu public (R1) | Ẩn danh | REUSE (Mobile đã dùng) |
| 2 | Luật khung giờ của chi nhánh | `GET /api/v1/orders/pickup-slots/effective?branchId` | Đăng nhập | REUSE. Trả SlotMinutes, CapacityPerSlot, CutoffMinutes, AdvanceDays (chi nhánh → brand → mặc định nền tảng) |
| 3 | Khung giờ còn chỗ | `GET /api/v1/orders/pickup-slots/available?branchId&date` | Đăng nhập (không ẩn danh) | REUSE. Trả `slots[]` gồm start/end/capacity/booked/remaining/locked/available. **GAP-1**: khách chưa đăng nhập không xem được giờ → app phải bắt đăng nhập trước bước chọn giờ |
| 4 | Giờ mở/đóng cửa của slot | `Ordering:Pickup:OpenTime/CloseTime` (cấu hình toàn hệ thống, mặc định 07:00–22:00 giờ cửa hàng) | — | **GAP-2**: không theo giờ mở cửa từng chi nhánh. Chấp nhận cho MVP; ghi vào đề xuất |
| 5 | Tạo đơn đặt trước | `POST /api/v1/orders/pickup` (role Customer, header `Idempotency-Key` ≤ 80) | Customer | REUSE có điều kiện. Giá lấy từ Menu service, không tin client. Trả 201 đơn mới / 200 nếu cùng key |
| 6 | Idempotency | tra theo `TenantId + CustomerId + IdempotencyKey` | — | **GAP-3**: cùng key nhưng payload khác → âm thầm trả đơn cũ, không báo 409. App **luôn sinh key mới cho payload mới** và đóng băng giỏ khi chưa biết kết quả; Backend nên thêm vân tay payload (additive, cần duyệt) |
| 7 | Bảo vệ sức chứa slot | `pg_advisory_xact_lock(HashCode.Combine(branchId, slot))` + đếm đơn không bị hủy | — | **GAP-4 (rủi ro)**: `HashCode.Combine` ngẫu nhiên theo tiến trình ⇒ nhiều instance Ordering không loại trừ nhau, hai khách có thể cùng giành chỗ cuối. Sửa không cần migration: dùng khóa băm tất định. Cần duyệt vì đụng Backend |
| 8 | Hạn giữ chỗ chờ thanh toán | `Ordering:Pickup:HoldMinutes` (mặc định 15, tối đa 240); `PaymentDueAtUtc` trong đơn | — | REUSE |
| 9 | Tự hủy đơn quá hạn thanh toán | `PickupOrderExpiryWorker` (60 giây), `ReleaseIfPaymentOverdue`, trả slot/voucher | — | **GAP-5**: không xét giao dịch QR đang PENDING ở thời điểm hết hạn. Cần quyết định chính sách (xem Plan, mục 3) |
| 10 | Theo dõi đơn của tôi | `GET /api/v1/orders/mine`, `GET /api/v1/orders/{id}` (chỉ đơn của chính khách, 404 nếu của người khác) | Customer | REUSE. `/mine` trả cả đơn tại bàn: app lọc `type == Takeaway && pickupSlotStartUtc != null` |
| 11 | Thanh toán đơn đặt trước | `POST /api/v1/payments/transactions` (OrderId, Amount, ProviderCode ∈ Mock/VietQR/Momo/ZaloPay/PayOS) | Đăng nhập | REUSE có điều kiện. `EnsurePayableAsync` kiểm: đơn tồn tại với người gọi (Ordering áp luật khách), chưa Cancelled/NoShow/Unfulfillable, chưa Paid, đúng chi nhánh, **đúng số tiền**. Không dùng Session Bill/Table Session. Nhà cung cấp có sẵn tùy chi nhánh (MerchantResolver) — **chưa kiểm được trên môi trường thật** |
| 12 | Trạng thái thanh toán | `GET /api/v1/orders/{id}/payment`, giao dịch của chính mình | Customer | REUSE. Không bao giờ tự đánh dấu PAID sau redirect/timeout/"tôi đã trả" |
| 13 | Hủy đơn | `POST /orders/{id}/cancel` | Customer + nhân viên | Đơn chưa trả: hủy ngay, được trước khi slot khóa (BR-24). Đơn đã trả: cần lý do + tài khoản ngân hàng, sinh `RefundPending` ⇒ **ngoài MVP** (app không cho hủy đơn đã trả, hướng dẫn liên hệ chi nhánh) |
| 14 | Bếp nhận đơn | `OrderCreatedIntegrationEvent` → `KitchenAdmissionService`; ticket mang `ScheduledPickupTimeUtc` | — | REUSE nhận đơn. **GAP-6**: ticket đã trả hiện ở hàng chờ pha **ngay** và in sticker ngay, chỉ xếp ưu tiên theo giờ hẹn. Đơn hẹn xa (đến 14 ngày) sẽ lọt vào hàng "pha ngay". Giải pháp MVP không cần schema: đặt `AdvanceDays` nhỏ (0 = trong ngày). Giải pháp đúng: cổng "chỉ hiện cho bar từ giờ hẹn − N phút" (Kitchen, cần schema ⇒ đề xuất) |
| 15 | Thanh toán thành công → bếp/báo cáo/điểm | `PaymentSucceededEvent`, `OrderPaidIntegrationEvent` | — | REUSE. Điểm = floor(tiền / 10.000) mỗi đơn thành viên; đã dùng cho đơn tại bàn, không đếm đôi theo event id |
| 16 | Barista báo xong | Kitchen → Ordering `Ready` | Barista | REUSE. Ready ≠ khách đã nhận |
| 17 | Giao cho khách | `POST /api/v1/orders/{id}/deliver` (quản lý/thu ngân), cần `Status == Ready`, khóa advisory theo đơn, gọi lại trả cùng đơn | Counter roles | REUSE. Khách **không** tự đánh dấu đã nhận. App Staff đã có gọi này (`main_operations_repository`, thẻ đơn mang về) |
| 18 | Tìm đơn theo mã | `GET /orders/by-code/{code}/receipt` | Counter roles | REUSE để tìm; giao hàng theo id. Không có endpoint tìm kiếm tổng quát cho thu ngân ⇒ ghi nhận, không tự bịa |
| 19 | Không đến nhận | `POST /orders/{id}/no-show` (chờ theo chính sách brand), `/unfulfillable` | Nhân viên | REUSE. Không thêm phạt ngoài chính sách hiện có |
| 20 | Thông báo cho khách | `OrderStatusChangedIntegrationEvent` → `OrderStatusNotificationHandler` | — | REUSE (đã chạy cho đơn tại bàn). Cần kiểm thêm: nội dung cho đơn mang về |
| 21 | Đánh giá | `/orders/{id}/feedback` | Customer | REUSE sau khi hoàn tất, ngoài phạm vi lượt này |
| 22 | QR nhận hàng | không cần QR mới | — | Đề xuất **không dùng QR chứa dữ liệu**: chỉ hiện mã đơn (`OrderCode`) để thu ngân tìm theo mã. Không JWT/dữ liệu nhạy cảm trong mã |

## 2. Ánh xạ trạng thái (không thêm enum, không sửa OrderStatus)

`OrderStatus`: Pending, Confirmed, Preparing, Ready, Completed, Cancelled, NoShow, Unfulfillable. `PaymentStatus`: Unpaid, PartiallyPaid, Paid, Refunded.

| Điều kiện từ Backend | Hiển thị cho khách (hai dòng tách biệt) |
|---|---|
| Pending + Unpaid, chưa quá `PaymentDueAtUtc` | Thanh toán: **Chờ thanh toán** (đếm ngược). Chế biến: Chưa bắt đầu |
| Pending + Unpaid, quá hạn / Cancelled + Unpaid | **Hết hạn giữ chỗ — đã hủy** |
| Confirmed + Paid | Thanh toán: Đã thanh toán. Chế biến: **Quán đã xác nhận** (chưa pha) |
| Preparing | **Đang pha chế** |
| Ready | **Đã pha xong — đến chi nhánh nhận món** (đưa mã đơn) |
| Completed (có `deliveredAtUtc`) | **Đã nhận món** (do nhân viên xác nhận) |
| NoShow | **Quá giờ — chi nhánh đã đóng đơn** |
| Unfulfillable | **Quán không làm được đơn** (hoàn tiền theo chính sách — ngoài MVP) |
| Cancelled + Paid / RefundPending | **Đã hủy — đang xử lý hoàn tiền** (chỉ hiển thị, app không khởi tạo) |

Chưa trả tiền nhưng bị Cancelled do khách tự hủy ⇒ "Đã hủy". Mọi giá trị lạ ⇒ "Đang cập nhật", không đoán.

## 3. Việc cần làm ở Backend (đều **chưa làm**, đang chờ duyệt)

1. Khóa advisory tất định cho sức chứa slot (GAP-4) — không migration.
2. Vân tay payload cho Idempotency-Key, 409 khi khác (GAP-3) — thêm cột/hash ⇒ có migration additive.
3. Cổng "hiện cho bar từ giờ hẹn − N phút" (GAP-6) — Kitchen, có migration additive.
4. Xử lý giao dịch PENDING lúc hết hạn và thanh toán đến muộn (GAP-5) — chính sách tài chính.
5. Slot không cần đăng nhập (GAP-1) — tùy chọn, có thể giữ nguyên.

Không có migration/seed/triển khai nào được thực hiện trong lượt này.
