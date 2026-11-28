# Brief Backend — Guest đặt món tại bàn qua QR (Gate C)

Ngày: 25/11/2026. Người nhận: người/đội phụ trách `AICOS-BE` (Ordering, KitchenOperations, SessionBilling/Payments). Người gửi: phiên Mobile (Guest/Customer).

**Đây là yêu cầu, không phải thay đổi đã làm.** Phiên Mobile không sửa Backend, database, Gateway hay image. Mọi điểm dưới đây là **source audit** (đọc mã ở `D:\ki9\sep490\Sep490\AICOS-BE`, chưa chạy runtime); xác minh lại trước khi thiết kế. Ngữ cảnh đầy đủ: `GUEST_CUSTOMER_GATE_B_C_DECISION_PROPOSAL.md`, `CLAUDE_GUEST_CUSTOMER_BACKEND_SYNC_PLAN.md` mục 4.

## 1. Quyết định nghiệp vụ đã duyệt (Gate B, 25/11/2026)

| Mã | Quyết định |
| --- | --- |
| B1-a | Đơn Dine-in của khách tại bàn được **Bar tiếp nhận ngay** (không cần đã trả tiền); **thu ngân thu tiền theo Bill phiên** như POS Dine-in. App khách **không** thanh toán, không giả `CashierId` |
| B2-a | **Giỏ chung theo bàn** (Redis cart theo phiên, như hiện tại). UI ghi "Giỏ hàng của bàn" |
| B3-a | Bàn đang có **phiên nhân viên (unit-billing)** thì khách **không đặt được**; app hiện hướng dẫn gọi nhân viên, dựa trên **mã lỗi ổn định** của Backend |

Chưa duyệt (đừng giả định): quét QR trên thiết bị, lưu token, stack E2E, rollout (Gate D/E/F).

## 2. Hành vi hiện tại (đã đọc)

> **Đính chính (25/11/2026, sau khi đối chiếu `origin/main` = `514ef53`):** số dòng bên dưới lấy từ **cây làm việc** `be/cashier-dashboard-migration-review`, nơi có nhiều thay đổi **chưa commit** của người khác. Đối chiếu với `origin/main`: các mục 1, 2, 5, 6, 8 và 9 **đúng trên main** (riêng `Order.PayFirst` ở `Order.cs:94`, không phải 103). Các mục liên quan **unit-billing / `transfer.legacy_session` / `UnitFulfillmentSnapshot` / `UnitBilling.cs`** (mục 3 một phần, mục 4, và phần C1/C2 nhắc tới chúng) **chỉ tồn tại trong WIP chưa commit, KHÔNG có trong `origin/main`** (thư mục `Features/ItemTransfer/` đang untracked). Phần đó chỉ áp dụng nếu tính năng unit-billing được đưa vào main; xem như "ràng buộc cần xét khi merge", không phải hiện trạng của main.

| # | Hiện trạng | Nơi trong mã |
| --- | --- | --- |
| 1 | `Order.PayFirst => TableSessionId != null && CashierId == null` (thuộc tính tính toán, không lưu). Checkout QR tạo `Order(DineIn, customerId: memberId?, tableId, …)` + `AttachToTableSession`, **không có `CashierId`** ⇒ luôn `PayFirst` | `Ordering.Api/Domain/Entities/Order.cs:103`; `Features/Qr/QrOrderEndpoints.cs:270-272` |
| 2 | Bar/Kitchen chỉ lấy phiếu khi `IsPaid` **hoặc** (`OrderType=="DineIn"` và `!PayFirst`) ⇒ đơn QR của khách **không tới Bar** tới khi được trả tiền | `KitchenTicket.cs:126`; `BaristaEndpoints.cs:93,121,132`; `KitchenEndpoints.cs:57,78` |
| 3 | Cup admission bỏ qua `PayFirst`; unit-billing/transfer coi PayFirst nằm ngoài luồng phiên | `CupAdmissionWriter.cs:27`; `UnitFulfillmentSnapshot.cs:15`; `UnitBilling.cs:15,60` |
| 4 | PayFirst bị từ chối vào phiên đã bật unit-billing của nhân viên: 409 `transfer.legacy_session` (chỉ khi `PayFirst && hasUnits`) | `UnitBilling.cs:58-59` |
| 5 | Checkout: `cart.TakeAsync` (lấy + xóa giỏ **nguyên tử**) → dựng Order → `TableSessionLock` + `EnsureCanAddRoundAsync` → `SaveChanges`; khi lỗi `cart.RestoreAsync` (cộng lại bằng increment). **Không đọc `Idempotency-Key`**, không có revision. `events.CreatedAsync` chạy sau SaveChanges, ngoài `try` | `QrOrderEndpoints.cs:250-317`; `QrCart.cs:118-130` |
| 6 | Giỏ: một hash Redis theo phiên, field `m:{lineId}` + `q:{lineId}`; `POST /qr/cart/items` **tăng dồn** số lượng; `PUT …/items/{lineId}` đặt số lượng tuyệt đối (0 = xóa); `lineId` = SHA-256 của `(productId|note|options đã sắp xếp)`; TTL trượt 6 giờ; tối đa 50 dòng, 99/dòng | `QrCart.cs:50-115` |
| 7 | `EnsureCanAddRoundAsync` chỉ chặn khi **mọi** Order còn sống đều `Paid/Refunded` (`QrOrderEndpoints.cs:446-453`). **Đính chính (đối chiếu `origin/main`):** việc chặn thêm Order vào phiên đang đóng băng **đã có ở tầng `SaveChanges`**: `OrderingDbContext.SaveChangesAsync` gọi `SessionBillingWriteGuard.CheckAsync` khi `SessionBilling:Enabled` hoặc `OrderCancellation:GuardEnabled` bật; Order mới (`Added`) vào phiên có `SessionCheckout` fence ⇒ 409 `billing.session_frozen`, có huỷ đơn đang chờ ⇒ 409 `order.cancel_pending`, phiên đóng ⇒ 409 `qr.session_changed`; có khóa advisory theo bàn. **Hai cờ này mặc định tắt** (`docker-compose.dashboard-smoke.yml` đặt `SessionBilling__Enabled: "false"`) | `Persistence/OrderingDbContext.cs:16-18,44`; `Features/SessionBilling/SessionBillingWriteGuard.cs:37-73` |
| 8 | Cột `Order.IdempotencyKey` **đã có**; checkout quầy tra theo `(CashierId, key)`, pickup theo `(TenantId, CustomerId, key)`; header `Idempotency-Key` ≤ 80 ký tự; chuyển bàn bền vững yêu cầu 8–80 ký tự. Có sẵn `GET /staff/capabilities` để client dò tính năng | `Order.cs:97,170-184`; `OrderEndpoints.cs:34,65-94`; `PickupOrderEndpoints.cs:97-149`; `DurableTableTransferService.cs:17` |
| 9 | Token khách `GuestSessionTokens`: HMAC-SHA256 của `sessionId`, **không có claim hết hạn** (TTL giỏ 6 giờ không phải TTL token) | `QrCart.cs:20-43` |

## 3. Yêu cầu (đề xuất contract — Backend quyết định thiết kế cuối)

Nguyên tắc: **additive**, hành vi của POS/legacy/Takeaway/pickup **không đổi**, đặt sau cờ cấu hình (tên do Backend chọn). Ưu tiên cột đã có; chỉ đề xuất migration khi bắt buộc và chỉ ở dạng proposal để review, **không apply** lên database đang dùng.

### C0. Dò tính năng
`GET /api/v1/orders/qr/capabilities` (theo tiền lệ `/staff/capabilities`) trả các cờ ví dụ `GuestBillLater`, `IdempotentCheckout`, `CartRevision`, `OrderByKey`. Mobile **chỉ bật đặt món khi đủ cờ**, không đoán qua mã lỗi.

### C1. Admission cho đơn khách tại bàn (B1-a)
- Cần dấu hiệu **tường minh** cho nguồn đặt (ví dụ trường nguồn/cờ được lưu), thay vì suy ra từ `CashierId`. Khi cờ bật và nguồn là khách tại bàn: `PayFirst=false` trong `OrderEvents`/`KitchenAdmission` để Bar thấy ngay (tận dụng điều kiện `DineIn && !PayFirst`), đơn thuộc Bill phiên.
- **Phải rà trước khi chọn cách:** (a) `UnitBilling.cs:15,60` — nếu đơn khách thành `PayFirst=false` thì có bị `CaptureNewStaffCups` gom vào unit-billing không, và có muốn thế không; (b) Bill phiên của thu ngân có gồm đơn này và **không thu trùng** nếu có thanh toán lẻ trước đó; (c) Kitchen Recovery/Cup, event consumers, Reporting đối soát; (d) đơn khách đã đăng nhập (`customerId` có giá trị) và khách ẩn danh đều hoạt động.
- Không đổi hành vi đơn legacy QR đã tạo; xác định đơn cũ/mới phân biệt thế nào.

### C2. Guard phiên nhân viên (B3-a)
Khi phiên bàn là unit-billing của nhân viên: checkout/cart-write của khách trả **409 với `errorCode` ổn định** (ví dụ `qr.staff_session`), không tạo Order, không đụng giỏ. Lưu ý: nếu C1 làm đơn khách thành `PayFirst=false` thì guard ở `UnitBilling.cs:58-59` (chỉ chạy khi `PayFirst`) sẽ **không còn tự chặn** — cần guard tường minh. Nên có cả tín hiệu đọc được ở `scan`/`GET cart` (ví dụ cờ "khách được đặt hay không") để app báo sớm, trước khi khách điền giỏ.

### C3. Idempotency cho checkout QR
- Checkout nhận header `Idempotency-Key` (8–80 ký tự, theo chuẩn đã dùng), phạm vi `(TenantId, TableSessionId, key)`, lưu ở `Order.IdempotencyKey`. Kiểm tra chỉ mục/unique cho phạm vi mới (**chưa kiểm — Backend xác minh**).
- Tra key **trước** `TakeAsync`: key đã có ⇒ trả lại **cùng Order** (200 + dấu hiệu replay), không đụng giỏ.
- Cùng key khác nội dung giỏ (so revision/fingerprint) ⇒ 409 (ví dụ `qr.idempotency_key_reused`).
- **Cửa sổ crash:** hiện `TakeAsync` xóa giỏ trước khi Order được lưu; nếu process chết giữa chừng thì giỏ **mất mà không có Order**. Đề xuất một trong hai: (i) chỉ xóa đúng các dòng/revision đã dùng **sau** khi lưu Order (compare-and-delete); hoặc (ii) ghi bản ghi "đang checkout" gắn key (Redis, TTL) chứa các dòng để retry khôi phục. `RestoreAsync` đang cộng dồn nên không idempotent — cần kiểm.
- Lost ACK sau `SaveChanges`: retry cùng key phải ra đúng Order cũ.

### C4. Revision của giỏ (B2-a)
- `GET /qr/cart` trả `revision` (tăng ở **mọi** thay đổi giỏ). Checkout nhận `cartRevision`; lệch ⇒ 409 `qr.cart_changed` kèm giỏ hiện tại (hoặc để client GET lại). Mục đích: máy A xác nhận không vô tình đặt món máy B vừa thêm.
- Giỏ trống/đã được gửi: hiện `qr.cart_empty` dùng chung cho hai trường hợp ("trống hoặc đơn đã gửi") ⇒ khách không biết đơn có tạo chưa. Dùng C5 để phân biệt.

### C5. Tra cứu kết quả khi mất phản hồi
`GET /qr/orders/by-key/{key}` (phạm vi phiên của token): 200 + Order, hoặc 404 mã ổn định (ví dụ `qr.operation_not_found`). Thay cho việc client suy "đơn mới nhất", vốn sai khi nhiều máy cùng đặt.

### C6. Thao tác giỏ an toàn khi mất ACK
`POST /qr/cart/items` cộng dồn nên client **không được retry** khi timeout. Cần một trong hai: (i) `Idempotency-Key` cho thao tác giỏ (lưu vài key gần nhất với TTL trong hash), hoặc (ii) endpoint **upsert tuyệt đối** theo `(productId, note, optionIds)` — vì `lineId` do server tính nên client không dùng được `PUT …/{lineId}` cho dòng mới. Ưu tiên (ii).

### C7. Bill/khóa checkout cho khách (chỉ đọc) và chặn gọi thêm
- **Chặn phía server đã có sẵn** (xem mục 2, dòng 7) khi bật `SessionBilling:Enabled` / `OrderCancellation:GuardEnabled`: checkout QR của khách đi qua `SaveChanges` nên nhận 409 `billing.session_frozen` / `order.cancel_pending`. Yêu cầu còn lại: (a) **bật hai cờ này** ở môi trường có đặt món của khách (hiện mặc định tắt) và thêm test hồi quy cho đường QR; (b) đảm bảo checkout **khôi phục giỏ** khi gặp các 409 này (nhánh `catch` hiện đã gọi `RestoreAsync`); (c) Mobile map `billing.session_frozen`, `order.cancel_pending`, `qr.session_changed`, `qr.session_already_settled` sang thông báo tiếng Việt.
- `GET /qr/session/bill` đã có `CheckoutLocked` (fence `SessionCheckouts` hoặc huỷ đang chờ) và `CancellationPending` từng đơn, nhưng `CheckoutLocked` chỉ tính khi `db.BillEnabled`. Xác nhận bill khách là **tạm tính** (projection từ Order), đối soát với Payments (giảm giá, đơn hủy, QR đang chờ ở thu ngân, độ trễ outbox PAID); nếu chưa đủ cần bản đọc theo phiên, scope token khách, ghi rõ không phải "đã thanh toán".

### C8. Mã lỗi ổn định và đóng phiên
- Bảng `errorCode` cho: phiên không tương thích (C2), phiên đóng/đổi (`qr.session_changed` đã có), `qr.session_already_settled` (đã có), QR/token hết hạn, giỏ đổi (C4), key tái dùng (C3), bill khóa (C7). Mobile map đúng mã → thông điệp tiếng Việt, **không bao giờ hiển thị body thô**.
- Phiên đã PAID nhưng còn món chưa phục vụ: không đóng phiên. Audit mọi đường đóng phiên (`TableSessionExpiryWorker` chỉ chọn phiên nhàn rỗi theo `Ordering:Qr:SessionIdleHours`).
- Token khách không có hết hạn: xác nhận chính sách (thu hồi khi phiên đóng đã có chưa).

## 4. Nghiệm thu (đội Backend chạy trên stack/DB cô lập — Gate E)

1. Hai thiết bị cùng bàn thêm món đồng thời: không mất, không trùng.
2. Checkout bị mất phản hồi, gửi lại **cùng key**: đúng 1 Order, cùng id; giỏ không bị xóa hai lần.
3. Cùng key, giỏ khác: 409, không tạo Order.
4. Máy B thêm món giữa lúc máy A bấm xác nhận: A nhận 409 `qr.cart_changed`, không đặt nhầm.
5. Process chết giữa `TakeAsync` và `SaveChanges`: giỏ **còn** (hoặc khôi phục được) và không có Order mồ côi.
6. Đơn khách xuất hiện ở Bar khi chưa thanh toán; thu ngân thu theo Bill phiên; tổng khớp; không thu trùng.
7. Bàn có phiên nhân viên: khách nhận mã lỗi C2, không tạo Order, Bill nhân viên không đổi.
8. Gọi thêm lúc Bill đang khóa/đang thu: server từ chối (`qr.bill_locked`), kể cả khi gọi API trực tiếp bỏ qua UI.
9. Hồi quy: POS Dine-in, Takeaway, pickup, đơn QR legacy cũ, chuyển bàn, unit-billing **không đổi hành vi**.
10. Khách ẩn danh và khách đăng nhập đều đặt được; voucher cần đăng nhập vẫn giữ (`voucher.sign_in_required`).

## 5. Mobile sẽ làm gì khi các điều trên có thật

- Chỉ bật đặt món khi `capabilities` đủ cờ (C0). Sinh `Idempotency-Key` UUID ổn định cho mỗi lần "Đặt món", giữ cho tới khi biết kết quả.
- **Không retry POST** khi chưa rõ kết quả; dùng C5 tra cứu. GET (giỏ, đơn, bill) có backoff/hủy; SignalR chỉ là tín hiệu, luôn REST resync.
- Giỏ chung: hiển thị "Giỏ hàng của bàn", resync sau mỗi thay đổi, gửi `cartRevision` khi xác nhận; xử lý 409 `qr.cart_changed` bằng màn xem lại giỏ.
- Không tự gọi payment-access/tạo thanh toán/bill-request/hủy thanh toán; không gọi API Cashier bằng quyền giả; không tự cộng tiền "đã xác nhận".

## 6. Câu hỏi cho Backend

1. Chọn cách biểu diễn nguồn đặt ở C1 (cột mới hay quy tắc suy ra)? Có cần migration additive? Gửi proposal SQL để review trước, không apply.
2. Đơn khách `PayFirst=false` có bị unit-billing gom không (`UnitBilling.cs:60`)? Mong muốn là gì?
3. Cơ chế freeze/barrier hiện có của SessionBilling dùng được cho guard C7 chưa, hay cần bổ sung?
4. Chỉ mục/unique cho `IdempotencyKey` theo phạm vi phiên bàn?
5. Chính sách hết hạn/thu hồi token khách?
6. Thứ tự đề xuất: C0 + C3 + C5 trước (an toàn dữ liệu), rồi C1/C2, C4/C6, C7 — Backend có đồng ý?

## 6b. Bổ sung (27/11/2026, sau R4): thông báo khi thu tiền

Kiểm trên hub thật: `SessionClosed` đến app khách sau ~0,5 s, nhưng khi thu ngân thu tiền Bill phiên thì hub **không gửi `OrderChanged`** cho các đơn vừa chuyển `PaymentStatus` sang `Paid`, nên app khách (đọc lại Bill khi có gợi ý) chỉ thấy "đã thanh toán" ở lần đọc an toàn định kỳ (hiện 20 s). Đề xuất: khi Payments cập nhật trạng thái thanh toán của đơn (cùng đường đã đồng bộ `Order.PaymentStatus`), Ordering phát `OrderChanged` cho nhóm phiên QR như các đổi trạng thái khác. Không đổi contract tin nhắn.

## 7. Ngoài phạm vi

Thanh toán từ app khách; quét QR trên thiết bị (Gate D); stack E2E (Gate E); rollout/migration trên môi trường đang dùng (Gate F); đổi Staff/POS/Takeaway.
