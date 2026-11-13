> Cập nhật source Bill mới: [SESSION_BILL_INTEGRATION.md](SESSION_BILL_INTEGRATION.md). Các kết luận BLOCKED/API chưa có bên dưới thuộc checkpoint trước. Source Cash và QR test đã có; schema vận hành, QR ngân hàng thật và E2E toàn stack chưa được triển khai.

# Audit Backend và tích hợp Hóa đơn phiên bàn

## Checkpoint triển khai sau audit — 2026-11-13

Prompt mới đã cho phép sửa source Backend. Đã triển khai protection P0, GET
`/orders/qr/sessions/{id}/close-eligibility` và Mobile đọc lý do; bản HTML tạm tính
có thể xuất clipboard. Backend full 511 PASS/44 SKIP; PostgreSQL scratch 13 PASS;
Flutter 283 PASS, analyzer 0. Không deploy/migration/DB vận hành/commit/push.

Chính sách được chọn: **sau Bill PAID, chặn gọi thêm; phục vụ xong, đóng phiên
rồi mở mới**. Guard theo legacy round đã có nhưng chưa thay thế durable Bill fence.
Used session hiện fail-closed, không phải đã hoàn thiện API close. Cash/QR theo
Bill và invoice PAID vẫn chưa có; không mở khóa các nút bằng advisory settlement.
HTML export không phải in máy thật. SQL Payments proposal chỉ là draft, chưa EF
migration; Ordering checkout/inbox còn thiếu. Xem báo cáo Backend
`AICOS-BE/docs/SESSION_BILL_P0_IMPLEMENTATION.md` để biết file, test và blocker.

Các mục bên dưới là bằng chứng **trước** thay đổi P0, không phải mô tả source mới
còn tự đóng phiên hoặc tự thay QR PENDING.

Ngày: 2026-11-13. Backend `AICOS-BE`, nhánh main, HEAD `6ee0e70`, working tree sạch
khi audit. Mobile main đã có UI Bill/preview/khung món; baseline gần nhất thực tế
là **266 tests**, không phải baseline 252 cũ. Không viết lại phần đã hoàn thành.

## 1. Bảng API thực tế

| API / chủ sở hữu | Đã có | Phù hợp Bill nhiều Order | Phần Mobile |
| --- | --- | --- | --- |
| GET `/orders/qr/sessions` — Ordering | Có, Staff JWT/branch/tenant | Liệt kê phiên; không phải Payments Bill | Đã dùng để xác minh phiên đang hoạt động |
| GET `/orders/qr/sessions/{id}/bill` — Ordering | Có, Staff | Aggregate `SessionId,Status,Orders,Total,Paid,Due`; tính từ Order, chưa có BillId/version/thuế/phí | Giữ đọc, không dùng để thu tiền hoặc xác nhận PAID |
| GET `/orders/{id}` — Ordering | Có | Đọc snapshot giá/actor/fulfillment; không tạo Bill | Đã dùng cho chi tiết đơn |
| GET `/payments/bills?sessionId=...` — Payments | **Thiếu** | Cần persisted Bill duy nhất theo phiên | BLOCKED; không gọi endpoint giả hoặc coi 404 là Bill chưa tạo |
| POST `/payments/transactions/cash` — Payments | Có, CounterRoles | Bắt buộc OrderId; khóa và idempotency theo Order/cashier/key | Chỉ giữ Takeaway; không chạy vòng lặp Cash cho Dine-in |
| POST `/payments/transactions` — Payments | Có | OrderId + provider; chưa có Bill/session scope | Không nối vào nút Cash/QR Bill |
| POST `/payments/bills/{billId}/payments/cash` và `/qr` | **Thiếu** | Cần Bill scope, snapshot version và idempotency | BLOCKED |
| GET `/payments/orders/{orderId}/settlement` | Có; Staff, tenant/branch, advisory | SELECT Payments/refunds và HTTP Ordering; **không SaveChanges/provider query/event** | Bổ sung kiểm tra giao dịch chỉ đọc cho các lượt trong phiên |
| GET `/payments/transactions` | Có, phân quyền branch/customer | Lịch sử theo Order, không phải Bill | Không dùng để xây một Bill giả |
| GET `/payments/transactions/{id}` | Có nhưng gọi `ExpireIfDueAsync` | Có thể thay trạng thái/lưu/phát sự kiện | Không coi là GET an toàn cho audit/polling read-only mới |
| POST `/payments/transactions/{id}/query` | Có; hỏi provider, có thể apply success/fail/expiry | Chưa có mapping và recovery gắn Bill | Không tự gọi hoặc thay bằng GET settlement |
| POST `/payments/webhooks/{provider}` | Có; HMAC, amount checks, event dedup | Xử lý payment Order hiện tại | Source audit, chưa kiểm thử provider thật; Mobile không tự xác nhận QR |
| POST `/orders/qr/sessions/{id}/close` | Có, CounterRoles | Thiếu guard phục vụ + Payments settlement/đồng thời | Giữ disable trong Mobile |
| Table `/tables/dining-tables/...` | CRUD/status có sẵn | Chưa có close-eligibility contract được xác minh với Payments/Kitchen | Không PATCH bàn trống thay cho đóng phiên |
| Print preview/job/ACK theo Bill | Chưa có adapter thiết bị hoặc Bill print contract | Chưa in được invoice PAID đáng tin cậy | Giữ preview tạm tính, không phát print job |

Các đường dẫn trên có prefix `/api/v1`. Gateway hiện dùng **YARP**, có wildcard
route `payments`, `orders`, `tables` và hub Orders/Kitchen. Route tồn tại không làm
endpoint Bill tự xuất hiện. Compose override main dùng tên service nội bộ;
`Database__MigrateOnStartup=false` trong overlay, còn base Compose có giá trị true.
Không khởi động lại stack hoặc chạy Compose/migration trong task này.

## 2. Blocker nghiệp vụ cần duyệt Backend

### P0 — Payment có thể tự đóng phiên trong source hiện tại

- `Ordering/Features/Orders/OrderEventHandlers.cs`, `PaymentSucceededHandler.HandleAsync`
  gọi `TableSessions.CloseIfSettledAsync` sau khi MarkAsPaid/SaveChanges.
- `Ordering/Features/Qr/QrOrderEndpoints.cs`, `CloseIfSettledAsync`: chỉ xét các
  Order không void đã Paid/Refunded, rồi đóng phiên với reason Paid. Không kiểm tra
  Delivered/cup custody/Serving chưa hoàn tất. Các nhánh cancel/exception trong
  OrderEndpoints cũng gọi helper này.
- `CloseSessionAsync` chỉ kiểm tra `HasUnsettledOrdersAsync`, chưa hỏi Payments
  settlement và chưa cùng cơ chế khóa với add Order. `CloseIdleAsync` cũng dựa trên
  thời gian hoạt động và trạng thái payment, chưa có guard phục vụ đầy đủ.
- `OrderEventPublisher.SessionClosedAsync` gọi notifier SignalR; đường close đã
  đọc chưa có contract trả trạng thái bàn với Table Service. Không dùng notifier
  hoặc refresh UI làm bằng chứng Table Service đã xác nhận bàn trống.

**Đề xuất, chưa thực hiện:** tách payment khỏi close, close có eligibility từ
fulfillment và Payments, serialize close/add theo session, explicit idempotency/
version/audit và reliable notification đến chủ sở hữu trạng thái bàn. Quy tắc
idle close phải được xem cùng các trường hợp khách trả trước nhưng chưa nhận món.
Không bật thanh toán Dine-in chỉ bằng cách gỡ guard phía Flutter.

### P0 — Thay pending online attempt khi chưa đối soát

`Payments/Features/Payments/PaymentEndpoints.cs`, `CreateAsync`:

- Cùng Order/provider/amount/branch/CreatedBy có thể trả pending attempt cũ.
- Với pending khác, code gọi Cancel rồi tạo attempt mới. Chưa đủ an toàn cho yêu
  cầu Bill: tiền có thể đang chuyển và người thao tác khác có thể tạo attempt mới.

Bill API mới phải từ chối tạo thêm khi payment trước chưa được xác minh an toàn,
không tự hủy pending chỉ để đổi phương thức/người thu. Query timeout không được
coi là thất bại; callback muộn vẫn cần đối soát/reconciliation.

### P0 — Chưa có domain Bill theo phiên

`Payments/Domain/Payments.cs` có Payment với OrderId không nullable.
`PaymentsDbContext` có Payments/Refunds/WebhookEvents, chưa có Bill/session domain.
CashCollection có lock per Order và replay key, không phải lock/session Bill.
Không thể chỉ đổi URL Mobile hoặc gom nhiều cash POST để đạt một phiên/một Bill.

**Phương án cần review:** Bill do Payments sở hữu, unique `(TenantId,SessionId)`,
stable BillId/version và monetary snapshot liên kết các Order qua service contract.
Bill payment attempts/audit/idempotency là dữ liệu Payments; không FK hoặc truy cập
DB service khác. Ưu tiên cấu trúc additive giữ API/OrderId legacy cho Web; lựa chọn
mapping Bill attempt phải được đánh giá trước, không tự nullable OrderId hoặc tạo
migration mới trong task audit này.

## 3. Quyền một tài khoản phục vụ và thu ngân

- `Identity/.../Domain/User.cs` ghi BR-01: một role; `JwtTokenService.CreateAccessToken`
  nhận một string role và phát một role claim. Mã thực tế là Cashier, Barista,
  BranchManager, BrandAdmin; chưa có SERVER/CASHIER uppercase hoặc multi-role issuer.
- Cashier hiện đã nằm trong CounterRoles cho tạo đơn/phục vụ/cash, nên tài khoản
  Cashier làm được phần vận hành phục vụ đã có mà không cần đổi role thủ công.
- Mobile giữ đọc union optional roles theo mã canonical, không tự thêm Manager.
  Đó không phải bằng chứng Identity đã hỗ trợ phát JWT nhiều role.
- Muốn gán SERVER+CASHIER thật cần duyệt lại BR-01/claim/DTO/policy; không thay
  Identity hay schema trong lượt này. Quyền của API vẫn do Backend xác minh.

## 4. Phần Mobile bổ sung không bị chặn

Thêm **Kiểm tra giao dịch** tại màn Bill cho Cashier/role counter:

1. Đọc lại phiên/bill aggregate, yêu cầu đúng sessionId đã xác minh.
2. Gọi GET settlement hiện có theo các Order với tối đa 3 request đồng thời;
   bao gồm Order void để không bỏ qua refund cần đối soát.
3. Hiển thị Pending, ReconciliationRequired, AwaitingOrderSync… theo response.
   403/404/503/response sai branch hoặc thiếu dữ liệu là Unknown, không phải unpaid.
   JWT hết hạn được đưa về luồng đăng nhập, không ẩn thành optional success.
4. Đọc lại để đối chiếu session và các Order/amount/cancel state. Thay đổi trong
   lúc đọc thì bỏ kết quả; thay đổi sau đó làm snapshot cũ hết hiệu lực trên UI.
5. Chặn bấm trùng trong thời gian kiểm tra; không chạy provider query/POST/cancel,
   không cộng netReceived làm total Bill, không đặt PAID hoặc cho phép close/paid print.

Settlement là advisory/non-atomic snapshot. Dù mọi lượt Settled, đó vẫn không phải
một Payments Bill được phát hành hoặc quyền đóng phiên. Panel nói rõ giới hạn này.
Cash/QR theo Bill và snapshot version vẫn phải chờ hợp đồng chính thức.

Các phần UI Bill/khung món/price snapshot/print preview từ baseline được giữ nguyên.
Preview khách không có Còn phải thu; phần Cashier được đọc số dư. Preview không
được tính là in thành công; chưa thêm printer plugin khi thiết bị chưa được chốt.

## 5. Contract đề xuất cần phê duyệt, chưa triển khai

- GET Bill theo session: billId/sessionId/tenant/branch, lines và Order references,
  subtotal/discount/tax/fee/total/paid/due/currency, official status và version.
  API not-found phải tách khỏi unavailable/forbidden; xem Bill không tạo Bill.
- Cash Bill: required Idempotency-Key + requestId, expectedVersion, amountReceived;
  replay trả đúng attempt trước; fingerprint mismatch 409. Không dùng total client
  để quyết định amount phải thu. Transaction lock/unique constraints ở Payments.
- QR Bill: một unresolved attempt, persisted provider reference/status/expiry,
  query/recovery contract không làm mất định danh khi app restart; callback HMAC,
  amount validation và duplicate delivery. Không có nút client xác nhận thành công.
- Close: fulfillment + settlement authoritative, compare/lock session với add,
  idempotent safe retry; close thất bại không yêu cầu thanh toán lại. Table Service
  phải xác nhận thay đổi trạng thái, không để Flutter tự PATCH thành trống.
- Print: bill snapshot version/print job/reprint audit và thiết bị/transport/ACK;
  paid invoice chỉ khi Payments xác nhận PAID. Không có dư nợ trên bản khách.

Chờ duyệt riêng các thay đổi này trong AICOS-BE trước khi code/migration/deploy.

## 6. Bằng chứng và giới hạn kiểm thử

- Runtime chỉ đọc: Gateway health **200**, Payments health **200**, GET Bill route
  không JWT **404**; OpenAPI Payments không có Bills route. GET settlement không
  JWT **401**. Không tạo tài khoản/JWT hoặc gọi endpoint ghi dữ liệu thật.
- Source audit không thay cho E2E provider: webhook/cash concurrency/late ACK/paid
  receipt/close chưa được chạy live; các phần Bill thiếu contract là **BLOCKED**.
- Widget/MockClient mới kiểm tra bounded concurrency, pending/unknown, quyền,
  401, branch mismatch, session/order thay đổi, stale snapshot và double click.
  Full cuối **277 PASS / 0 FAIL**, nhóm liên quan 32 PASS (nằm trong full), analyzer
  **0 issues**. Chi tiết tại [IMPLEMENTATION_LOG.md](IMPLEMENTATION_LOG.md).
- Không chạy .NET regression trong lượt này vì Backend không thay đổi; không gọi
  GET transaction detail có side effects, migration, seed hoặc thay đổi database.
