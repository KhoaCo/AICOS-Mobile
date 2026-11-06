# Kế hoạch sửa consistency P0 — chờ duyệt triển khai

Ngày: 2026-11-05. Kèm [thiết kế state machine](STAFF_ORDER_P0_STATE_MACHINES.md).
Đối chiếu source hiện tại, không làm lại Phase 1. Không sửa code/DB/migration.

## 1. Danh mục file và nguyên nhân theo source

Các path trong bảng tính từ `AICOS-BE/src`; F = file; C/M = class/method.
Không phải danh sách file đã sửa trong lượt này.

| ID | Source cụ thể và nguyên nhân | Thay đổi tối thiểu đề xuất | API/ảnh hưởng Web | Migration |
| --- | --- | --- | --- | --- |
| P0-01 | F `Services/Ordering/AICOS.Ordering.Api/Features/Orders/OrderEventHandlers.cs`, C/M `PaymentSucceededHandler.HandleAsync`; F `Features/Qr/QrOrderEndpoints.cs`, C/M `TableSessions.CloseIfSettledAsync`. Thanh toán gọi close theo payment projection; Cancel/NoShow/Unfulfillable cũng gọi helper | Bỏ auto close trên tất cả caller; thay bằng cập nhật payment/bill và thông báo trạng thái. Close/idle không được tự kế thừa đường tắt cũ | Giữ auth/URL/response Payment/Order. Web cần đọc session còn Open sau trả tiền, explicit close thay kỳ vọng tự mất bàn; đây là đổi behavior phải regression/release notes | Không cho bản sửa này |
| P0-02 | F `Features/Orders/CounterOrderRequests.cs`, M `LockAsync/ResolveSessionAsync`: transaction chỉ tạo khi có key; F `Features/Qr/QrOrderEndpoints.cs`, M `ScanAsync/CheckoutAsync/CloseSessionAsync`, C `TableSessionExpiryWorker`, M `TableSessions.CloseIfSettledAsync`: không chung khóa | Tách request idempotency lock khỏi transaction/session lock; tất cả writers dùng cùng hierarchy table/session và reload. Thêm expectedSessionId optional cho POS round; không mở phiên khác khi known session đóng | Giữ POST orders/qr checkout/close; capability mới cho expected session. 409 stale/closed; thiếu key vẫn được bảo vệ đồng thời. Legacy Web chưa nâng contract không được coi là chống stale intent hoàn chỉnh | Không cho lock/DTO; CheckoutPending persist cần review riêng |
| P0-03 | F `Domain/Entities/Order.cs`, M `Deliver/MarkAsPaid`; F `Features/Orders/OrderEndpoints.cs`, M `DeliverAsync`; F `Services/KitchenOperations/AICOS.KitchenOperations.Api/Features/KitchenEventHandlers.cs`, C `KitchenOrderCompletedHandler`: Delivered+Unpaid không phát Completed | Thêm event Delivered độc lập, idempotent deliver và handler hoàn tất ticket không cần Paid; giữ OrderStatus legacy và bổ sung fulfillment DTO nếu cần | Giữ POST deliver; replay có thể thành 200 cùng receipt thay conflict cũ, Web cần test. Event mới additive; không phát sớm Completed cho Reporting/Workforce | Không cho event/derived DTO/guard; item tasks cần schema riêng |
| P0-04 | F `Features/Qr/QrOrderEndpoints.cs`, M `QrBillResponse.From/ListSessionsAsync`; F `Services/Payments/AICOS.Payments.Api/Features/Payments/OrderSettlementEndpoints.cs`, M `GetAsync`; F `Persistence/PaymentsDbContext.cs`: bill chỉ tính từ IsPaid/Refunded của order, ledger theo orderId | Giữ DTO cũ; thêm balance/fulfillment/consistency fields tách khỏi legacy Total/Paid/Due. Tái dùng GET order settlement cho advisory; thiết kế session coordinator/charge revision/allocation/finalization | Giữ Cash/order routes cho Web. Thêm API session mới, không đổi nghĩa legacy field. Mobile không loop cash để giả thu atomic cả bill | Có khả năng bắt buộc cho session intent/allocation/fence/revision; chưa tạo/chạy |
| P0-05 | F `BuildingBlocks/AICOS.BuildingBlocks/Messaging/RedisEventBus.cs`, M `PublishAsync`; F `RedisEventBusSubscriber.cs`, M `HandleAsync`; F Ordering `Features/Orders/OrderSupport.cs`, C `OrderEventPublisher`: publish best effort; F Kitchen `KitchenEventHandlers.cs`, C `OrderCreatedHandler/KitchenPaymentSucceededHandler`: bỏ qua payment nếu ticket chưa tồn tại | Trước mắt hydrate/reconcile authoritative và replay idempotent; tiếp theo durable outbox/inbox + audit để retry/restart | Giữ routes/event cũ; event mới versioned/additive. Không dùng anonymous/internal endpoint public để worker đọc mọi tenant | Reconcile dựa state hiện có có thể không; outbox/inbox/audit đáng tin cậy cần schema |
| P0-06 | F Ordering `Features/Orders/OrderEndpoints.cs`, M `SwitchServiceTypeAsync`; F `Domain/Entities/Order.cs`, M `SwitchServiceType`; F `Features/Qr/TableTransferEndpoints.cs`, M `TransferAsync`: đổi một order không cập nhật session/Kitchen; transfer mới chưa chung close/QR protocol | Session order không đổi bàn/type đơn lẻ; chuyển nguyên session qua API transfer đã có code, guard same branch/unpaid và cùng lock/recovery. Chuẩn hóa unique conflict | Giữ PUT service-type cho order không session; session-bound trả 409 hướng dẫn transfer sau Web impact review. Không xóa endpoint hoặc âm thầm chuyển semantics | Không cho guard/lock; audit durable/merge allocation chưa có |
| P0-07 | F Ordering `Features/Orders/OrderEndpoints.cs`, M `CancelAsync/ExceptionAsync/NoShowAsync/UnfulfillableAsync`; F `Domain/Entities/Order.cs`, M `CancelOrder`; F Payments `Features/Payments/RefundEndpoints.cs`, C `RefundProcessor`: cancel/thu tiền và approve/refund chưa chung protocol | Chặn direct cancel sau served/đang pha cần approval; refund dùng common Payments lock, re-read và idempotency. Ngoại lệ trả trước cần reserve/confirm xuyên service, không lock chéo DB | Cancel/Refund request cũ giữ; behavior có thể siết 409/422 nên review Web. Chưa bật nút main đang disabled; không giả approval | Guard/transaction không cần; approval/evidence/idempotency refund durable cần storage review |
| P0-08 | F Ordering `Features/Orders/OrderEventHandlers.cs`, C/M `PaymentFailedHandler.HandleAsync`; F `Domain/Entities/Order.cs`, M `CancelBecausePaymentTimedOut`: timeout payment tự hủy order chưa paid dù DineIn đã giao | Tách attempt expiry khỏi order cancellation; DineIn giữ charge/serving/session. Pickup timeout kiểm tra policy/slot/paid/fulfillment dưới lock và không hủy đã giao | Event contract giữ TimedOut; thay đổi behavior DineIn có chủ ý, test Web checkout/retry/pickup | Không cho guard/policy code; evidence/recovery như P0-05 |
| P0-09 | F Kitchen `Features/KitchenEndpoints.cs`, M `RemakeAsync/UpdateStatusAsync`; F `Domain/Entities/KitchenTicket.cs`, M `Remake/Complete`; F Ordering `OrderEventHandlers.cs`, C `KitchenOrderRemakeHandler`: ticket Ready có thể remake sau delivered unpaid | Delivered event + authoritative reconciliation; ngăn regression/duplicate; đề xuất command authorization tại Ordering serialize remake và deliver nếu cần cam kết race mạnh. Không coi GET order trước PUT là atomic | Không mở remake Mobile. Web Bar Completed/remake cần đánh giá caller trước siết; không rename Completed ngầm | Derived guard/event có thể không; command lease/version mới phải review schema nếu không thể biểu diễn an toàn bằng state hiện có |

## 2. API contract dự kiến

Tất cả phần sau là đề xuất, không phải endpoint đã deploy.

### A. Tái sử dụng endpoint, không thêm chức năng trùng

- POST `/api/v1/orders`: optional `expectedSessionId` cho gọi thêm; token QR bàn
  vẫn được xác minh Table service. Replay cùng key trả order đã commit kể cả
  phiên vừa đóng; request mới nhằm phiên đóng trả 409 `qr.session_closed`.
- POST `/api/v1/orders/qr/checkout`: check lại session dưới khóa trước take/save;
  cần checkout request identity bền vững, **không tuyên bố Redis TakeAsync đã là
  idempotency qua crash**. Nếu lấy cart rồi fail, restore không ghi đè giỏ mới;
  nếu đã commit mà response/publish lỗi, không restore để tạo đơn lần hai.
- POST `/api/v1/orders/qr/sessions/{id}/close`: giữ route/Counter role. 204 sau
  close hoặc replay đã close đúng phiên; 409 còn món/nợ/pending/refund/stale;
  503 khi không xác minh dependency. Không phát lại close audit/event nghiệp vụ
  như thao tác mới khi replay. An toàn tài chính đầy đủ phụ thuộc phần C.
- POST `/api/v1/orders/{id}/deliver`: trước hết idempotency theo business effect
  tenant/order + DeliveredAtUtc/DeliveredBy đã có, re-read+lock chặn hai người ghi;
  replay trả actor/time đã lưu và nói rõ đã giao trước đó, không ghi công người
  gửi lại. Giữ body/response cũ. Nếu bổ sung Idempotency-Key với bảo đảm replay
  theo payload hoặc chống dùng một key cho hai order, cần operation record/hash
  được duyệt lưu trữ; không nhận header rồi giả định đã persist key khi chưa có.
- GET session bill: giữ Total/Paid/Due legacy; thêm optional fulfillmentStatus,
  settlementState và dấu `advisoryOnly`/revision cho field mới. Không đổi Paid
  legacy thành netReceived dưới cùng tên field mà chưa review Web.
- POST Payments cash/online, webhook/query/cancel: giữ API và khóa Cash v1;
  bổ sung session fence check khi T4 được triển khai, không cho route cũ bypass.

### B. Contract additive không cần persistence mới ngay

- Event `OrderDeliveredIntegrationEvent`: tenantId/branchId/sessionId/orderId,
  deliveredAtUtc/deliveredBy; operation identity ổn định theo lần giao đã lưu.
  EventId transport có thể khác khi resend; consumer dedupe theo effect key,
  không chỉ EventId. Giữ OrderCompleted event cũ cho legacy consumers.
- Read-only GET `/api/v1/payments/sessions/{sessionId}/settlement`: Payments lấy
  membership/charge từ Ordering HTTP, batch ledger của chính mình; Staff có
  tenant/branch scope. Response gợi ý `sessionId,billRef,compositionRevision,
  chargedAmount,netReceived,balance,pendingCount,unresolvedRefunds,state,
  advisoryOnly=true`. Chưa có revision persist thì dùng fingerprint và ghi
  rõ đây chỉ là snapshot; GET không SaveChanges/query provider/expire.
- Authoritative read contract cho recovery: phiên/order/ticket, paginated theo
  phạm vi worker. Tái sử dụng GET sẵn có nếu đủ; chỉ thêm service-auth endpoint
  nếu endpoint hiện tại không đáp ứng. Không gọi receipt/stickers/payment detail
  có write để reconcile đọc.

### C. Contract cần thiết kế lưu trữ được duyệt trước

- Session checkout intent (Ordering) và session collection attempt (Payments),
  phân biệt `purpose=CollectBalance` với `purpose=CloseSession`.
- API gợi ý: tạo intent, query intent, abort, finalize; Payments prepare/confirm
  collection và query kết quả bằng cùng request identity. Không hardcode URL
  cho tới khi DTO/auth/idempotency/fence/recovery design được duyệt.
- Collection request gồm sessionId/billRef/revision/method/amount, tendered cho
  Cash; server tự chốt membership/charge, không tin tổng do client gửi.
- QR manual-confirm có reference/evidence/actor/time và validation chống dùng
  một giao dịch ngân hàng xác nhận hai lần. Không dùng simulate như xác nhận.
- Return workflow state + per-allocation results; chỉ báo thành công toàn bill
  khi đã commit đủ ledger allocation. External QR không có rollback tiền tự động;
  failure sau nhận tiền là trạng thái cần recovery/refund, không “thất bại = chưa thu”.

## 3. Task nhỏ, thứ tự và điểm dừng

| Task | Nội dung/deliverable | Không schema? | Điểm dừng/tiêu chí chính |
| --- | --- | --- | --- |
| T0 | Duyệt state machines, tiền trả trước, close conditions và scope Web | Có, chỉ tài liệu | Chưa bắt đầu code khi chưa duyệt |
| T1.1 | Bỏ PaymentSucceeded/void paths auto close; giữ Paid/loyalty/completion behavior đúng | Có | Unit/HTTP: Paid không Close; phục vụ chưa paid vẫn hợp lệ |
| T1.2 | Idle chỉ bỏ phiên thật sự rỗng; deadline payment không tự void DineIn; explicit close kiểm tra fulfillment | Có | Hủy/paid/idle không giải phóng phiên có order; pickup regression |
| T2.1 | Session transaction/lock abstraction theo hierarchy, tất cả POS/QR/close/transfer paths dùng | Có | PostgreSQL race test nhiều request, không chỉ InMemory |
| T2.2 | Expected-session contract/capability, conflict mapping, legacy callers | Có | Known closed session không tạo session mới; replay vẫn trả order cũ |
| T2.3 | Test QR cart take/commit/restore/crash; trình persistence nếu cần checkout identity | Chưa chắc | Không hứa idempotency QR qua restart nếu chưa có operation record |
| T3.1 | Idempotent deliver + Delivered event + Kitchen terminal projection | Có cho event/field đã có | Delivered Unpaid rời active queue, paid flag không bị đổi |
| T3.2 | Out-of-order/duplicate guards, remake/deliver và service-type session guard | Có một phần | Đưa Web impact/blocker ra trước rollout, không tuyên bố cross-service atomic khi chỉ GET guard |
| T4.1 | Session settlement advisory, bill DTO độc lập balance/fulfillment | Có cho read-only | Không dùng snapshot cấp quyền close/thu tiền |
| T4.2 | Thiết kế durable intent/fence/allocation/revision, QR evidence/refund atomic guards | **Chưa được duyệt DB** | Trình schema/SQL/rollback riêng; chưa thêm mapped entities hoặc chạy migration |
| T4.3 | Code session collect/finalize sau duyệt persistence; giữ Cash v1 legacy | Phụ thuộc T4.2 | Bill nhiều round đúng tiền; không double collect/close, recovery sau crash |
| T5.1 | Reconcile qua contract, bounded replay, operational reconciliation report | Có thể không | Không bỏ sót pagination/tenant, không tạo lại payment/loyalty |
| T5.2 | Durable business audit + outbox/inbox/effect dedupe/retry/version | **Chưa được duyệt DB** | Trình migration; test crash/restart, duplicate/out-of-order |
| T5.3 | E2E cô lập PG/Redis/Identity login thật; kiểm thử Mobile/Web contract | Phải duyệt fixtures/môi trường riêng | Report mock/PG/E2E/skip riêng; chưa dùng dữ liệu vận hành |

T1–T3 có thể code/test riêng sau duyệt, nhưng chưa phải phê duyệt deploy production.
Không rollout helper close mới như “đã an toàn tài chính” trước T4/T5 hoặc một
chế độ bảo thủ được duyệt riêng. Không tự tắt chức năng đang chạy trong lượt này.

## 4. Test cases và nghiệm thu cho từng P0

Các test dưới đây **chưa chạy**; chưa tạo fixtures/database/credentials trong lượt này.

| ID | Test bắt buộc | Điều kiện PASS |
| --- | --- | --- |
| P0-01 | Paid trước pha; paid sau served; hai round chỉ một round paid; all paid rồi gọi thêm; tất cả round hủy; idle paid nhưng khách còn ngồi | Session chỉ đóng explicit đúng điều kiện; payment/loyalty không mất, cùng bill/session khi gọi thêm |
| P0-02 | PostgreSQL barrier test close↔POS, close↔QR, expiry↔checkout, transfer↔create; request thiếu key; retry transaction/commit acknowledgment; known stale session | Một thứ tự commit hợp lệ: add thắng thì close thấy round mới; close thắng thì add cũ 409. Không order mới gắn session Closed, không session active trùng, không deadlock |
| P0-03 | Deliver Ready+Unpaid/Paid; hai Cashier đồng thời; timeout sau commit/replay; event Delivered trùng/đến trước Ready; void/remake conflict | Một actor/time giao; Unpaid vẫn Unpaid; Kitchen terminal đúng, không pha lại/ngược state; Completed legacy không đổi nghĩa |
| P0-04 | A paid 60k+B unpaid 40k; trả 40k; giá/discount thay snapshot; refund pending/failed/partial; void/no-show có phí giữ lại; thêm round khi đang collect/close | Một bill, net/charge/allocation chính xác, chặn revision cũ; không charge trùng, không close khi unresolved; legacy field giữ contract |
| P0-05 | Consumer offline lúc Created/Paid/Delivered; Paid tới trước Created; handler crash sau DB commit; publisher crash trước/sau publish; hai reconcile worker, hơn một trang orders | Hội tụ theo source có thẩm quyền; không duplicate ticket/effect/thu tiền/điểm/cash closing; durable guarantees chỉ PASS khi có outbox/inbox thực |
| P0-06 | PUT service-type cho session order và non-session; transfer target vừa được QR scan; paid/mixed/closed/cross branch; event transfer đảo thứ tự | Guard rõ, nguyên phiên đúng IDs/giá, không order/table/session lệch; route cũ không bị xóa |
| P0-07 | Cancel↔cash/webhook; approval sau served; hai refund request/approve đồng thời; refund retry sau nhận tiền; payment late khi session đóng | Không direct cancel served/paid; tiền luôn được ghi nhận; tổng refund không vượt available; không hai lần trả tiền; session chưa resolve không close |
| P0-08 | QR timeout trên DineIn Pending/Preparing/Delivered; provider success↔timeout; Takeaway pickup chưa trả/quá hạn/đã giao | DineIn vẫn nợ/giữ session và fulfillment; paid không bị ghi đè; pickup policy chỉ áp dụng đúng loại đơn |
| P0-09 | Remake↔deliver hai thứ tự; stale Ready event sau Delivered; Bar PUT Completed trước khách nhận; event generation cũ | Không giao đang remake, không remake sau giao, không suy Bar Completed thành khách nhận; Web expectations được review |

Mỗi nhóm còn có 401/403, tenant khác/branch khác, malformed ID/amount, dependency
timeout, idempotency same/different payload và audit không secret. Kiểm tra GET
read-only không phát sinh SaveChanges/side effects. Test race dùng PostgreSQL thật
và barriers, không dùng sleep rồi đoán; InMemory không chứng minh advisory lock.

## 5. Audit, rollback và Web compatibility

- Trước sửa: giữ test baseline, diff hiện có và contract JSON; không reset/xóa
  phần chuyển bàn/actor/UI đang dở. Code sửa BE chỉ trong AICOS-BE, Mobile adapter
  chỉ khi contract đã duyệt; UI/theme/Demo không bị đổi nghiệp vụ main ngầm.
- Review source Web chưa nằm trong phạm vi hai repo. Vì vậy không kết luận
  “không ảnh hưởng Web”. Cần owner Web xác nhận auto-close, Completed, cancel,
  remake, PUT service-type, error status và field parsing trước rollout.
- Code không schema: rollback bằng image/version trước đã review, nhưng version
  cũ có thể tái auto-close; không rollback mù khi có session/operation đang xử lý.
  Ngừng nhận mutation có liên quan, đối soát session/payment trước; không xóa
  payment, mở lại Closed hoặc sửa timestamp để khớp phiên.
- Migration sau này: expand → code tương thích hai version → backfill được duyệt
  → constraints; rollback ưu tiên forward fix, không drop allocation/audit/payment
  đã có dữ liệu. SQL/checksum/preflight/backup/test restore cần phê duyệt riêng.
- Không mix replicas writer cũ/mới khi cần cùng lock/fence/consumer semantics.
  Build/test/deploy là các bước tách biệt, không tự restart services sau duyệt code.
- Tách định danh operation để audit/replay; row CreatedAt/UpdatedAt không đủ audit.
  Audit best effort hiện tại phải được ghi rõ giới hạn, không tuyên bố bền vững.

## 6. Kết quả lượt thiết kế và đề nghị duyệt

Đã đọc lại enums/entities/mapping, POS/QR/session close/expiry/transfer, delivery/
Kitchen handlers, Payment/Refund/settlement và audit/Redis. Không thay đổi nghiệp vụ.
Không chạy test lại vì chỉ sửa tài liệu; 139 Flutter PASS và 5 lint là kết quả audit
trước đó, không phải kết quả mới của lượt thiết kế. Không test/deploy/đọc DB hôm nay.

Đề nghị duyệt: policy tại mục 10 của thiết kế và **T1.1 → T1.2 → T2.1 → T2.2 →
T3.1**, triển khai source/test cô lập theo từng bước, báo cáo sau mỗi bước. T2.3,
T3.2 phải báo rõ blocker nếu cần persistence/compatibility mới. T4/T5 storage,
migration, fixtures, QR/provider và rollout giữ approval riêng.

Chờ duyệt trước khi code. Không migration, thay đổi dữ liệu chính hoặc commit/push.
