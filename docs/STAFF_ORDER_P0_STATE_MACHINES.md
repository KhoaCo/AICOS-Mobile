# Thiết kế P0: trạng thái phục vụ, bill và thanh toán

Ngày: 2026-11-05. **Đề xuất chờ duyệt**, chưa phải contract đã triển khai.
Đối chiếu Backend main mới trong `../AICOS-BE`; không áp dụng kiến trúc DB public
của BE backup. Chỉ đọc source và sửa Markdown; không sửa code, SQL hay database.
Kế hoạch/file/test cụ thể: [STAFF_ORDER_P0_IMPLEMENTATION_PLAN.md](STAFF_ORDER_P0_IMPLEMENTATION_PLAN.md).

## 1. Quyền sở hữu và invariants

| Chủ sở hữu | Dữ liệu/quyết định có thẩm quyền |
| --- | --- |
| Table | Bàn, khu vực, Available/Occupied/OutOfService; không quyết định đã nhận tiền |
| Ordering | Session, order/lines, giao món, bill composition và số tiền phải thu theo nghiệp vụ |
| Kitchen | Ticket, quá trình pha; không quyết định bill Paid hoặc phiên Closed |
| Payments | Tiền đã nhận, pending, refund và đối soát; không tự kết thúc phục vụ |
| Identity | Người dùng, tenant/branch/role; nơi nhận audit hiện tại |

Một session có nhiều order, **một bill logic có cùng định danh suốt phiên**.
Hiện main chưa có Bill entity: dùng sessionId làm tham chiếu bill logic trong thiết
kế, không giả định đã có bảng bills/bill_items. Bill composition do Ordering cung
cấp qua HTTP; Payments không truy cập DbContext/bảng của Ordering và ngược lại.

Các invariant bắt buộc:

1. Delivered/Served, Paid, Printed và Closed là các trục riêng.
2. Paid không đóng phiên; Served không đánh dấu đã nhận tiền.
3. Không thêm order/đổi giá/phân bổ tiền vào session Closed hoặc đang freeze.
4. Không chuyển order đã chốt tiền sang bàn/phiên khác bằng sửa một field.
5. POST lặp phải trả kết quả đã lưu hoặc conflict rõ ràng, không thu/giao hai lần.
6. Bằng chứng tiền đến muộn vẫn được ghi nhận và đối soát, kể cả phiên đã đóng;
   không mở lại phiên cũ hoặc phủ nhận tiền đã nhận để làm đẹp trạng thái.
7. Không có đường tắt đóng phiên bỏ qua pending/refund/exception chưa giải quyết.
8. Phiên Closed bất biến về membership; lượt khách mới phải mở session mới có chủ ý.

## 2. Table Session

**Source hiện tại:** `Ordering/.../Domain/TableSession.cs`: Open/Closed; reason
Paid/Staff/Expired. `QrOrderEndpoints.cs` có explicit close, auto close khi tất cả
round Paid/Refunded và idle worker. Unique index chỉ bao phủ `status = 'Open'`.

**Mục tiêu nghiệp vụ:**

```mermaid
stateDiagram-v2
    [*] --> Open
    Open --> CheckoutPending: Thu ngân yêu cầu kết thúc, freeze thành phần bill
    CheckoutPending --> Open: Hủy checkout an toàn, chưa finalize
    CheckoutPending --> Closed: Đã phục vụ + settlement xác thực + finalize
    Closed --> [*]
```

CheckoutPending là **trạng thái mục tiêu chưa triển khai**. Trong bản sửa không
schema, chỉ giữ Open/Closed và không ghi enum mới xuống DB. Không được tự thêm
Closing/CheckoutPending chỉ vì cột là varchar: index Open hiện tại sẽ không bảo vệ
bàn đang Closing, và các reader cũ có thể mở session khác. Nếu thêm phải review
constraint/index, unique active session, reader/worker/replica và migration riêng.

Đề xuất điều kiện close (tất cả cùng đúng):

- Caller Counter roles đúng tenant/branch, có xác nhận chủ động và request identity.
- Session đúng phiên dự kiến; không bị thay bàn, thêm round hoặc thay revision.
- Mọi order không void đã giao đủ; order void có lý do/quyền/approval hợp lệ.
- Không còn món đang pha, món chưa giao, request sửa/hủy hoặc serving task treo.
- Bill balance bằng 0 theo nghĩa vụ thu đã duyệt; Payments xác thực snapshot
  membership/amount/revision, không chỉ tin projection PaymentStatus của Ordering.
- Không pending payment, receipt chưa áp dụng, khoản nhận thừa/trùng, refund cần
  duyệt/đang trả/thất bại hoặc chênh lệch chưa được xử lý theo policy.
- Checkout/finalization được lưu đủ để retry/recover sau crash; dependency lỗi
  hoặc bằng chứng không đủ thì fail closed, không phỏng đoán settlement.

Phiên rỗng chưa từng có order/payment có thể hết hạn sau idle dưới cùng khóa và
kiểm tra lại; không tự đóng phiên đã có order chỉ vì Paid hoặc không hoạt động.
Phiên có toàn order hủy vẫn cần kiểm tra tiền/refund, không được coi là phiên rỗng.

Table physical status được cập nhật bằng contract/event sau close, có reconcile;
không suy từ một payment. Cleaning hiện chưa có trên main; chưa thêm enum hay gửi
OutOfService thay Cleaning. Trước khi có lifecycle dọn bàn, hiển thị đúng giới hạn.

## 3. Order và Order Item

**Source hiện tại:** `Ordering/.../Domain/Enums.cs`, `Entities/Order.cs`,
`Entities/OrderItem.cs`. OrderStatus gồm Pending/Confirmed/Preparing/Ready/
Completed/Cancelled/NoShow/Unfulfillable. PaymentStatus riêng gồm Unpaid/
PartiallyPaid/Paid/Refunded. OrderItem **chưa có preparation/serving state**.
Order.Deliver ghi DeliveredAtUtc/DeliveredBy nhưng chỉ Completed khi đã Paid.

Đề xuất giữ enum/semantics legacy trong bản sửa đầu, thêm projection độc lập
`fulfillmentStatus` vào DTO nếu cần; không đổi Ready/Completed ngầm cho Web:

| Trục fulfillment | Transition hợp lệ | Bằng chứng |
| --- | --- | --- |
| Chờ xử lý | Pending → Preparing | Kitchen bắt đầu; có thể đi thẳng Ready theo API hiện tại |
| Pha chế | Preparing → Ready | Kitchen xác nhận đủ ticket |
| Giao món | Ready → Served | Ordering ghi DeliveredAtUtc/DeliveredBy, bất kể Paid |
| Void | Pending/Preparing/Ready → Cancelled/NoShow/Unfulfillable | Policy, lý do và approval phù hợp; đã giao chỉ qua exception |

Served là fulfillment terminal, **không bắt buộc OrderStatus legacy phải chuyển
Completed ngay**. Giữ Completed legacy = đã giao và đã trả, để loyalty/reporting/
Web không thay nghĩa đột ngột; kiểm tra close bằng fulfillment + settlement riêng.
Về sau đổi Completed thành phục vụ thuần túy phải có version/impact review riêng.

Ở mức item mục tiêu: Pending → Preparing → Ready → Serving → Served; Serving có
thể release về Ready; Cancelled qua approval. **Chưa persist** các state này:
giai đoạn P0 giao toàn order, không gán trạng thái item độc lập mà không có dữ liệu.
Partial-ready, partial-cancel, claim theo line cần thiết kế storage/version/quantity
và migration được duyệt. Không thêm cột mapped chỉ để làm DTO trông đầy đủ.

Cart chưa submit được sửa trực tiếp. Order đã submit: không sửa unit price/quantity
hoặc xóa dòng im lặng; request sửa/hủy lưu before/after, lý do, người duyệt và tác
động Kitchen/tiền. Order paid đi qua adjustment/refund; served không direct cancel.

## 4. Kitchen Ticket

**Source:** `KitchenOperations/.../Domain/Enums.cs`, `Entities/KitchenTicket.cs`,
`Features/KitchenEndpoints.cs`, `Features/KitchenEventHandlers.cs`.

```mermaid
stateDiagram-v2
    [*] --> Pending
    Pending --> Brewing: Barista nhận pha
    Pending --> ReadyForPickup: API hiện tại cho phép hoàn thành trực tiếp
    Brewing --> ReadyForPickup: Pha xong
    ReadyForPickup --> Completed: Ordering xác nhận Served
    ReadyForPickup --> Brewing: Remake được duyệt, chưa Served
    Pending --> Cancelled: Hủy hợp lệ
    Brewing --> Cancelled: Hủy có phê duyệt
    ReadyForPickup --> Cancelled: Ngoại lệ có phê duyệt
```

- Completed của ticket chỉ nói hoàn thành giao/nhận, không nói Paid.
- Thêm event riêng `OrderDeliveredIntegrationEvent` từ Ordering; không tái sử dụng
  OrderCompleted bằng cách phát sớm, vì consumer Reporting/Workforce có thể khác nghĩa.
- Consumer idempotent: Completed/Cancelled không bị event cũ chuyển lùi; event
  Delivered tới trước Ready phải đối chiếu nguồn và hội tụ, không chỉ bỏ event.
- DineIn được pha/giao khi Unpaid. Giữ policy Takeaway hiện tại: phải nhận tiền
  mới cho vào Bar; đây là điều kiện nhận làm của loại đơn, không phải định nghĩa
  “pha xong/giao xong = đã trả tiền”. Không tự mở trả sau Takeaway.
- Remake/deliver đồng thời cần cùng quyết định có thẩm quyền ở Ordering hoặc
  command/version protocol. GET trước PUT chỉ giảm rủi ro, không phải atomic guard.
  UI Mobile chưa mở remake; không mở thêm cho tới khi rule được bảo vệ server-side.
- Bar tự PUT Completed hiện tại không được ghi nhận thay khách đã nhận ở Ordering.
  Giữ route để tránh breaking, review Web caller trước siết rule; trạng thái khách
  đã nhận vẫn do deliver của Ordering. Nếu Web đang dùng Completed khác nghĩa,
  đó là blocker rollout cần giải quyết, không tự sửa enum cho qua.

## 5. Serving

P0: Ready → Served toàn order qua `POST /api/v1/orders/{id}/deliver`, Counter roles
hiện tại (Cashier/BranchManager/BrandAdmin). Không tự tạo role Waiter từ Demo.
Giao lại cùng xác nhận trả kết quả đã lưu, không đổi DeliveredBy/thời điểm ban đầu;
request nội dung/phiên khác hoặc order void trả conflict. Nếu nhiều người cùng giao,
chỉ một transition thắng; người sau nhận “đã giao bởi ai/lúc nào”, không ghi lần hai.

P1 có approval riêng: Ready → Claimed → Served, release về Ready; assignee/lease/
lineId/quantity/version ở server. Không dùng RAM/Redis lock hết hạn làm bằng chứng
ai đã nhận/giao món bền vững. Chưa có table/task tương đương trong main.

## 6. Bill: giữ một bill, tách vòng đời và số dư

**Source:** `QrBillResponse.From` trong Ordering tính Total/Paid/Due từ orders.
Payments chưa có Bill entity hoặc session allocation. Không triển khai “một bill
trên mỗi order” chỉ vì API Cash hiện nhận orderId.

Đề xuất hai trục:

| Trục | State và quy tắc |
| --- | --- |
| Lifecycle | Open → CheckoutPending → Closed; có thể hủy checkout về Open khi an toàn |
| Balance | Unpaid / PartiallyPaid / Paid / ReconciliationRequired; suy từ obligation và ledger, độc lập phục vụ |
| Print | NotRequested / Queued / Printing / Succeeded / Failed; chỉ Succeeded khi có ACK máy in |

Bill Paid ở revision r vẫn Open. Gọi thêm order tạo revision r+1 **trên cùng bill**,
giữ nguyên các payment đã thu và lịch sử Paid r; balance thành PartiallyPaid hoặc
Unpaid theo số tiền. Không sửa payment thành Unpaid hoặc tạo lại bill/số biên nhận.
Closed không được thêm món; khiếu nại/refund sau close là chứng từ/exception tham
chiếu bill cũ, không mở lại phiên hay backdate sửa bill.

Ví dụ: A=60.000đ đã thu trước, session Open; gọi B=40.000đ cùng session → bill
100.000đ, đã thu ròng 60.000đ, cần thu thêm 40.000đ. B giao xong vẫn chưa Paid;
chỉ sau thu B và kiểm tra đầy đủ mới close bằng hành động riêng.

Số dư mục tiêu (VND nguyên): `netReceived = sum(successful receipts) - successful
refunds`; `balance = authorizedCharge - netReceived`. Balance âm là tiền thừa/cần
đối soát, không ép thành 0 để close. Pending không cộng tiền; refund Pending không
trừ tiền nhưng chặn finalization. Refunded không đồng nghĩa bill Paid.

authorizedCharge lấy composition + điều chỉnh đã duyệt từ Ordering. Không suy
“void = charge 0” cho mọi trường hợp: policy NoShow có thể giữ một phần tiền.
Phải có adjustment/phí giữ lại được duyệt; nếu model hiện tại không thể chứng minh
thì trạng thái ReconciliationRequired và chưa cho final close, không tự thu lại.

## 7. Payment và Refund

**Source:** `Payments/.../Domain/Payments.cs`, `Infrastructure/PaymentOrderLock.cs`,
`Features/Payments/CashCollection.cs`, `RefundEndpoints.cs`, `Infrastructure/Gateways.cs`.

- Cash: xác nhận rõ đã cầm tiền → Succeeded; amountTendered/change là tiền đưa/thừa,
  số phân bổ vào bill chỉ là Amount. Giữ Cash v1/idempotency đã chạy đúng.
- QR: tạo Pending; Pending → Succeeded chỉ có evidence xác thực hoặc callback
  provider được kiểm tra. Pending → Failed/Expired/Cancelled không có nghĩa không
  bao giờ nhận tiền nữa: bằng chứng đến muộn vẫn ghi Succeeded + PaidLate và đối soát.
- Succeeded → PartiallyRefunded → Refunded; refund request riêng đi PendingApproval
  → Succeeded/Rejected/Failed. “Approve” chưa phải bằng chứng đã giao tiền hoàn.
- Mọi mutation cash/online/webhook/refund dùng chung khóa Payments theo tenant/order
  hoặc bill allocation protocol sau này; refund không được chạy ngoài guard này.
- Payment expiry chỉ hết hạn **payment attempt**. Với DineIn đã làm/giao, không tự
  hủy order/xóa nợ chỉ vì QR hết hạn. Pickup online giữ policy deadline riêng sau
  kiểm tra fulfillment/payment mới nhất và regression Web.
- Hiện tất cả provider registry là SimulatedGateway. Tắt simulate API không biến
  VietQR/Momo/ZaloPay thành provider thật. Chưa mở QR/refund online trên Mobile.

P0 chuyển tiếp: Cash order A/B là các khoản phân bổ vào cùng bill session, UI phải
nói rõ đang thu round nào; không báo “bill Paid” chỉ dựa một order. Thu cả bill
phải là command coordinator có request, snapshot revision và allocation persist.
Không loop POST Cash từng order rồi hứa atomic; không đổi Payment.OrderId legacy
thành SessionId. QR một lần cho nhiều order cũng cần batch/allocation model này.

## 8. Đồng thời, idempotency và settlement xuyên service

### 8.1 Bản không schema: bảo vệ nội bộ Ordering

Mọi writer session dùng một transaction trên **Ordering DB**, bao toàn bộ thao tác
trong Npgsql execution strategy; reload state sau khi lấy khóa:

1. Nếu cần request-key lock, lấy trước các khóa dữ liệu; không code path nào lấy
   request key sau khi giữ khóa dữ liệu.
2. Khóa các tableId liên quan theo thứ tự ổn định (cùng namespace POS hiện tại).
3. Khóa sessionId liên quan theo thứ tự ổn định, rồi orderId nếu cần. Không đảo
   thứ tự trong close/transfer/QR/handler/recovery.
4. Lookup ban đầu chỉ để tìm tập khóa. Nếu table/session đã đổi khi reload, rollback
   và resolve lại; không lấy thêm khóa thấp hơn khi đang giữ khóa cao hơn.
5. Recheck Open/expected session/membership/quyền/serving; SaveChanges và commit.
   Publish/notifier sau commit, không giữ transaction chờ client/provider.

Writer bắt buộc: POS (kể cả thiếu Idempotency-Key), QR scan/checkout, explicit
close, idle expiry, transfer, service-type/cancel và handler thay đổi nghĩa vụ
phiên. Khóa không phụ thuộc request key có gửi hay không; unique active index
vẫn là hàng rào cuối và conflict phải được map, không trả raw PostgreSQL 500.

Close thắng → add trên session cũ 409; add thắng → close reload thấy round mới
và không close theo snapshot cũ. Replay create đã commit trước close được trả
order cũ, không phải một lần thêm mới. Request phiên đã Closed không tự tạo phiên
mới, kể cả bàn hiện đang Available.

Đề xuất thêm optional expectedSessionId vào POS request để Mobile gửi khi gọi
thêm; Web cũ không gửi vẫn giữ contract tạo lượt khách mới hiện có, nhưng chưa
được tuyên bố chống stale-intent đầy đủ. Muốn bảo đảm mọi client, cần nâng Web
cùng capability/session contract; không âm thầm siết required field. QR session
token luôn chỉ phiên cụ thể; scan mới có thể mở lượt khách mới theo hành động rõ.

### 8.2 Phần không giải được chỉ bằng khóa Ordering

`PaymentOrderLock` ở Payments DB và lock session ở Ordering DB không chung lock
space. GET settlement → close có TOCTOU; Redis lock hoặc khóa trong process không
đủ sau crash/partition. Không giữ transaction hai service rồi gọi HTTP hai chiều
để tạo distributed deadlock, và không dùng truy cập chéo DB để lách kiến trúc.

Mục tiêu bền vững cần review storage riêng:

1. Ordering lưu checkout intent + membership/charge revision, freeze add/change/
   transfer; phát/gửi snapshot authoritative cho Payments sau commit.
2. Payments lưu attempt/fence theo session/revision và tạo allocation; mọi API
   legacy theo order cũng kiểm tra fence khi order thuộc session, tránh bypass.
3. Payments settle dưới khóa của mình, lưu kết quả/finalization token tham chiếu
   revision/ledger revision. Pending/evidence/refund không rõ → chưa cấp token.
4. Ordering finalize bằng token và intent khớp revision/serving, CAS/idempotent
   dưới khóa session; ghi Closed + outbox. Payments lưu acknowledgment sau đó.
5. Crash/timeout: query cùng checkoutId/request key, recover trạng thái đã commit;
   không thu lại, không tự bỏ fence vì timeout, không tự mở lại session.
6. Hủy checkout chỉ khi hai bên xác nhận abort, không receipt chưa phân bổ/attempt
   đang in-flight; tiền đến muộn sau finalize ghi exception/refund đối soát,
   không che giấu bằng token cũ hoặc xóa payment.

Freeze ngắn trong một lần thu trước phải phân biệt final checkout: thu trước
không close; sau hoàn tất allocation thì bỏ freeze và cho gọi thêm cùng bill.
Đã gửi QR mà khách chưa trả: hủy chỉ ở provider/local attempt không bảo đảm tiền
không đến; thay bill snapshot phải có xử lý stale QR/late receipt.

Chưa có các intent/fence/allocation/outbox này trong schema hiện tại. **Cần duyệt
thiết kế migration**, chưa tạo/chạy SQL trong lượt này. Cho tới đó, T1–T3 chỉ là
sửa an toàn cục bộ; không chứng nhận close tài chính xuyên service. Đề xuất chưa
rollout final close có order ra vận hành như “fully safe”; nếu muốn triển khai
sớm cần duyệt chế độ bảo thủ chặn close không chứng minh được, không gọi advisory
snapshot là quyền đóng phiên. Không thay runtime trong bước tài liệu này.

## 9. Audit và recovery

Audit tối thiểu: tenant/branch/session/billRef/order/operation/request identity,
actor/role/reason, before/after/revision, thời điểm UTC và kết quả. Không token,
password hoặc PII không cần thiết; giữ actor/thời điểm lần đầu khi replay.

Source `AuditTrail.PublishAsync` hiện best effort sau SaveChanges qua Redis;
AuditableEntity timestamps không phải append-only business audit. Không hứa audit
đầy đủ cho tiền/sửa món chỉ nhờ log. Outbox cùng transaction local + inbox/event
dedupe + operation audit cần storage review/migration riêng; Identity vẫn sở hữu
audit đọc tập trung, service sở hữu business event/outbox của mình.

Recovery không schema có thể thêm reconcile có giới hạn qua HTTP authoritative
và trạng thái/timestamps đang có; không tự suy luận từ queue thiếu hoặc một trang
orders. Cần pagination/cursor và tenant/branch scope. Consumer missing ticket phải
hydrate từ order đã commit; token caller/user không dùng thay service identity.
Service-to-service auth dùng cơ chế tin cậy đã review, không anonymous hoặc tự
mint JWT giả trong production. Replay projection không tạo lại payment/refund,
không phát loyalty/cash-closing hai lần. Exactly-once effects chỉ khi dedupe đã
persist và test; outbox không tạo distributed transaction cho tiền ngoài hệ thống.

## 10. Quyết định đề nghị phê duyệt

1. DineIn giữ Open sau thu trước; gọi thêm cùng bill, không direct edit round paid.
2. Close chủ động, chỉ sau served/void hợp lệ + settlement/fence; idle chỉ đóng
   session thật sự chưa có order/payment. Không auto close trên PaymentSucceeded.
3. Giữ legacy Completed và Counter roles; thêm fulfillment projection/event riêng;
   chưa mở claim/item-level/role mới hoặc thay policy Takeaway.
4. Cho phép triển khai T1–T3 **source/tests cô lập** không schema sau duyệt kế hoạch;
   production rollout là bước riêng, không suy từ duyệt code thành duyệt deploy.
5. Duyệt tiếp thiết kế storage cho T4/T5 trước mọi Entity mapped/SQL/migration;
   giữ một bill/phiên, không mô hình nhiều bill và không giả lập QR nhận tiền.

Không sửa code, database, container, credentials hoặc commit/push trong lượt này.
