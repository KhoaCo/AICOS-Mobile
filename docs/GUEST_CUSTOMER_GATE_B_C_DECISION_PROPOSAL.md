# Guest/Customer — đề xuất quyết định Gate B (nghiệp vụ) và Gate C (Backend)

Ngày: 25/11/2026. Trạng thái: **Gate B ĐÃ DUYỆT (25/11/2026): B1-a, B2-a, B3-a (theo khuyến nghị); Gate C chờ Backend**. Tài liệu này không sửa Backend, database, Gateway hay mã Mobile. Mọi điểm về Backend dưới đây là **source audit** (đọc mã `AICOS-BE`, chưa chạy runtime/DB).

Bối cảnh: R1 (xem chi nhánh + menu thật, chỉ đọc) đã xong và đã kiểm trên Gateway + điện thoại thật. Bước tiếp theo là R2–R4 (quét QR, giỏ, checkout, theo dõi đơn). Các bước đó **bị chặn** bởi 4 điểm P0 trong `CLAUDE_GUEST_CUSTOMER_BACKEND_SYNC_PLAN.md`. Tài liệu này biến các P0 thành câu hỏi có đáp án chọn được.

## 1. Bằng chứng trong mã Backend (đã đọc lại hôm nay)

> **Đính chính 2:** dòng C6 (Bill/khóa) bên dưới cần đọc kèm brief Backend: trên `origin/main` `SessionBillingWriteGuard` đã từ chối thêm Order vào phiên đóng băng (409 `billing.session_frozen`) khi bật `SessionBilling:Enabled`/`OrderCancellation:GuardEnabled` (mặc định tắt) — vấn đề còn lại là bật cờ + test đường QR, không phải viết guard mới.
>
> **Đính chính:** các dòng về unit-billing/`UnitBilling.cs`/`transfer.legacy_session` trong bảng dưới chỉ có trong **WIP chưa commit** của cây `AICOS-BE`, **không có trong `origin/main` (514ef53)**. Các dòng còn lại (PayFirst, Bar eligibility, checkout/giỏ, `Order.IdempotencyKey`, capabilities) đã đối chiếu **đúng trên `origin/main`**. Chi tiết: brief Backend, mục 2.

| Phát hiện | Nơi trong mã |
| --- | --- |
| `Order.PayFirst` được **tính**, không lưu: `TableSessionId != null && CashierId == null`. Đơn QR của khách không có `CashierId` nên luôn là PayFirst | `Ordering.Api/Domain/Entities/Order.cs:103` |
| Bar chỉ thấy phiếu khi `IsPaid` **hoặc** (`DineIn` và **không** PayFirst). Vậy đơn QR của khách **chưa trả tiền thì Bar không thấy** | `KitchenTicket.cs:126`, `BaristaEndpoints.cs:93/121/132`, `KitchenEndpoints.cs:57/78` |
| Cup admission bỏ qua đơn PayFirst; item-transfer và unit-billing coi PayFirst nằm ngoài luồng phiên | `CupAdmissionWriter.cs:27`, `UnitFulfillmentSnapshot.cs:15`, `UnitBilling.cs:15/60` |
| Đơn PayFirst **không được vào** phiên đã bật unit-billing của nhân viên: lỗi `transfer.legacy_session` (409) | `UnitBilling.cs:58-59` |
| Checkout QR lấy giỏ Redis bằng `TakeAsync`, lỗi thì `RestoreAsync`; **không đọc `Idempotency-Key`** | `QrOrderEndpoints.cs:251, 307`, `QrCart.cs:118-122` |
| Cột `Order.IdempotencyKey` **đã tồn tại** và đang được dùng cho checkout quầy (phạm vi theo `CashierId`) và đơn pickup (theo `CustomerId`), header `Idempotency-Key` tối đa 80 ký tự; chuyển bàn bền vững yêu cầu 8–80 ký tự | `Order.cs:97, 170-184`, `OrderEndpoints.cs:65-94`, `PickupOrderEndpoints.cs:97-149`, `DurableTableTransferService.cs:17` |

Ý nghĩa: với luồng QR hiện tại, **một đơn gọi từ app khách sẽ không bao giờ tới Bar cho đến khi ai đó thanh toán**. Vì app khách đã bỏ thanh toán (thu ngân thu tiền), nối thẳng checkout QR hiện tại sẽ tạo ra đơn "kẹt" ở trạng thái chờ trả tiền. Đây là lý do chưa nối checkout.

## 2. Gate B — quyết định nghiệp vụ (cần bạn chọn)

### B1. Đơn của khách có được pha trước khi thu ngân thu tiền không?

| Lựa chọn | Ý nghĩa | Hệ quả |
| --- | --- | --- |
| **B1-a (khuyến nghị)**: **Có** — đơn Dine-in của khách vào Bar ngay, thu tiền theo Bill phiên như POS Dine-in | Khớp thiết kế UI hiện tại ("khách chỉ xem trạng thái, gọi nhân viên để thanh toán") | Backend phải đổi điều kiện admission cho nguồn "khách tại bàn"; **không** được giả `CashierId` |
| B1-b: **Không** — giữ PayFirst, khách phải trả trước khi pha | Giữ nguyên Backend | Phải **thêm lại thanh toán vào app khách** hoặc thu ngân tạo thanh toán cho từng đơn; trái với yêu cầu đã chốt "không thanh toán trong app" |
| B1-c: tạm thời **không bật đặt món** cho khách, chỉ xem menu/trạng thái | Không đổi gì | R1 là sản phẩm cuối của Guest cho đến khi chọn B1-a/b |

### B2. Giỏ hàng chung cả bàn hay riêng từng điện thoại?

| Lựa chọn | Hệ quả |
| --- | --- |
| **B2-a (khuyến nghị MVP)**: **Giỏ chung theo bàn** (đúng như Backend đang làm: Redis cart theo phiên) | Tái dùng contract. UI ghi rõ "Giỏ hàng của bàn"; mọi máy cùng thấy, cùng sửa |
| B2-b: giỏ riêng từng máy | Cần Backend thiết kế owner/draft riêng; không giả lập bằng xóa giỏ rồi thêm lại vì có thể xóa món của người khác |

### B3. Bàn đang có phiên của nhân viên (unit-billing) thì khách quét QR sao?

Hiện Backend từ chối đơn PayFirst của khách vào phiên unit-billing của nhân viên (409 `transfer.legacy_session`). Cần chọn:
- **B3-a (khuyến nghị)**: khách **không đặt được** khi phiên là của nhân viên; app hiện "Bàn đang được nhân viên phục vụ, vui lòng gọi nhân viên" (dựa trên mã lỗi rõ ràng, không đoán).
- B3-b: cho khách đặt vào cùng phiên → cần Backend xác định đơn khách trong unit-billing (phạm vi Gate C lớn hơn).

**Tôi cần từ bạn:** chọn B1, B2, B3 (hoặc nói "theo khuyến nghị"). Đây là quyết định nghiệp vụ, tôi không tự duyệt.

## 3. Gate C — yêu cầu cho Backend (nếu chọn B1-a, B2-a)

Nguyên tắc: **additive**, ưu tiên cột/contract đã có; chỉ đề xuất migration khi bắt buộc; chưa apply database nào. Việc này thuộc người/đội phụ trách Backend; phiên Mobile **không tự sửa Backend**.

| # | Yêu cầu | Gợi ý theo mã hiện có |
| --- | --- | --- |
| C1 | **Admission cho đơn khách tại bàn**: đơn từ QR phải được Bar thấy mà không cần `IsPaid`, vẫn thuộc Bill phiên | `PayFirst` hiện là thuộc tính tính toán từ `CashierId`. Cần một dấu hiệu **tường minh** cho nguồn đặt (ví dụ trường nguồn/cờ được lưu, hoặc đổi điều kiện tính) và đồng bộ qua `OrderEvents`/`KitchenAdmission` (`PayFirst` đang đi theo message). Phải rà `Order`, SessionBilling, `CupAdmissionWriter`, unit-billing, Kitchen recovery trước khi chọn cách. Không đổi hành vi cho đơn legacy/Takeaway |
| C2 | **Idempotency cho checkout QR** | `Order.IdempotencyKey` đã có. Checkout QR đọc `Idempotency-Key` (8–80 ký tự), phạm vi `(TenantId, TableSessionId)`; cùng key + cùng giỏ → trả lại cùng Order; cùng key + khác nội dung → 409. Cần kiểm tra chỉ mục/unique cho phạm vi mới (chưa kiểm — BE xác minh) |
| C3 | **Revision/fingerprint giỏ** | Checkout gửi revision/fingerprint giỏ đã xác nhận; server từ chối (409) nếu giỏ đã đổi, để không đặt nhầm món người khác vừa thêm |
| C4 | **Thao tác giỏ an toàn khi mất ACK** | `POST /qr/cart/items` là cộng dồn nên không retry được. Cần key/revision hoặc API set-state (đặt số lượng tuyệt đối) |
| C5 | **Tra cứu kết quả khi mất phản hồi** | GET theo key trả Order (hoặc "chưa có"), thay cho suy ra "đơn mới nhất" |
| C6 | **Bill/khóa checkout chỉ đọc cho khách** | `GET /qr/session/bill` hiện là projection từ Order; cần xác nhận đối soát với Payments (giảm giá, đơn hủy, QR đang chờ ở thu ngân, checkout lock) và server **từ chối gọi thêm khi đang khóa** (không chỉ vô hiệu nút) |
| C7 | **Mã lỗi rõ ràng** | Phiên không tương thích (B3), phiên đóng/khóa, QR hết hạn, giỏ đã đổi — mỗi trường hợp một `errorCode` ổn định để app hiện đúng thông báo |
| C8 | **Đóng phiên** | PAID còn món chưa phục vụ thì không đóng phiên; audit mọi đường đóng phiên trước R4 |

## 4. Bằng chứng nghiệm thu cho Gate C (do đội Backend chạy, trên stack cô lập — Gate E)

1. Hai điện thoại cùng bàn thêm món cùng lúc: không mất, không trùng.
2. Mất phản hồi checkout rồi gửi lại cùng key: đúng 1 Order, cùng id.
3. Cùng key nhưng giỏ khác: 409, không tạo Order.
4. Một máy thêm món giữa lúc máy kia xác nhận: máy xác nhận nhận 409 revision, không đặt nhầm món.
5. Đơn khách tới Bar khi chưa có thanh toán; thu ngân thanh toán theo Bill phiên và tổng khớp.
6. Bàn có phiên nhân viên: khách nhận mã lỗi rõ ràng, không tạo Order, không lẫn Bill.
7. Gọi thêm lúc đang khóa checkout: server từ chối.
8. Đơn legacy/POS/Takeaway/pickup **không đổi hành vi** (hồi quy).

## 5. Việc Mobile làm sau khi được duyệt (không làm trước)

| Bước | Điều kiện |
| --- | --- |
| R2 quét QR | Gate D (thư viện camera + lưu token an toàn) và Gate B; quét QR có thể mở phiên thật nên cần stack cô lập (Gate E) |
| R3 giỏ + checkout | Gate B + Gate C đã triển khai và nghiệm thu; client sinh `Idempotency-Key` ổn định, **không retry POST khi kết quả chưa rõ**, tra cứu theo key |
| R4 theo dõi đơn/bill | C6 + SignalR chỉ là tín hiệu, luôn REST resync |

## 6. Không làm (kể cả khi chờ)

- Không nối checkout QR legacy; không giả `CashierId`; không "retry thông minh" bằng client để lách P0.
- Không gọi payment-access, tạo thanh toán, bill-request hay hủy thanh toán từ app khách.
- Không đổi Backend/DB/Gateway từ phiên Mobile này.
