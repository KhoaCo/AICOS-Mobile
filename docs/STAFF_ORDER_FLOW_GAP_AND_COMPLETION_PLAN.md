# Tiến độ và GAP: Staff Order → Barista → Serving → Bill → Payment

**Phạm vi hiện hành:** Payment/Bill/Refund/Settlement tạm dừng theo yêu cầu mới.
Tiến độ thực thi phi thanh toán mới nhất và BLOCKED theo Phase A–F:
[STAFF_ORDER_OPERATIONS_PROGRESS.md](STAFF_ORDER_OPERATIONS_PROGRESS.md).
Kế hoạch T1 Payment dưới đây giữ để tham khảo, chưa được thực thi.

Thiết kế tiếp theo (chờ duyệt code):
[State machines P0](STAFF_ORDER_P0_STATE_MACHINES.md) và
[Task/API/test/ảnh hưởng Web và DB](STAFF_ORDER_P0_IMPLEMENTATION_PLAN.md).

Ngày kiểm tra: 2026-11-05 (Asia/Saigon). Phạm vi: working tree hiện tại của
`AICOS-Mobile` và Backend **main mới** trong `../AICOS-BE`.

Lượt này chỉ đọc source/tài liệu, chạy kiểm tra tĩnh và unit/widget tests Mobile,
viết báo cáo. Không sửa code ứng dụng/Backend, deploy, gọi API vận hành, truy cập
database, migration/seed, tạo JWT/tài khoản, commit hoặc push. Những thay đổi code
đang có từ lượt trước được giữ nguyên, không được coi là phần đã hoàn tất.

## Cách đọc tiến độ

Phase 1 đã có: sử dụng lại `MAIN_API_FUNCTION_REVIEW.md`,
`MAIN_BACKEND_SYNC_STATUS.md`, Backend `BACKEND_ARCHITECTURE_AUDIT.md`,
`BACKEND_API_CATALOG.md`, `MOBILE_MAIN_API_MAPPING.md`, `STAFF_MOBILE_SYNC.md`.
Chỉ kiểm tra lại các contract đang dùng và phần mới phát sinh; không kiểm kê lại
toàn bộ API hoặc thực hiện lại Phase 1.

Các tài liệu chứa nhiều mốc lịch sử trái nhau: ban đầu API tắt mặc định/chưa có
tài khoản/chưa nối Cash, nhưng source và log ngày 04/11 đã thay đổi. Báo cáo này
ưu tiên source hiện tại; dùng log cũ làm bằng chứng kiểm thử có ngày, không làm
bằng chứng container hoặc database đang giữ nguyên trạng thái vào hôm nay.

Không thấy tài liệu trong hai repo định nghĩa thống nhất tên Phase 2–8 của **luồng
main mới**. Các nhãn 2–8 dưới đây là nhóm đối chiếu để duyệt kế hoạch này, không
lấy số phase triển khai DB của Backend cũ làm tiến độ tính năng Mobile:

| Phase | Nhóm đối chiếu | Tổng tiến độ |
| --- | --- | --- |
| 1 | Audit/API mapping đã có | Giữ kết quả; bổ sung delta ở báo cáo này |
| 2 | Identity, Branch, Area, Table, Session | PARTIAL: đọc dữ liệu/login thật; lifecycle phiên chưa an toàn đầy đủ |
| 3 | Menu, customization, cart, create/add rounds, counter/takeaway | PARTIAL: luồng chính đã nối; metadata/khôi phục nháp và race chưa đủ |
| 4 | Barista/Kitchen | PARTIAL: bắt đầu/xong có API; delivery/event recovery và actor metadata chưa khép kín |
| 5 | Serving | PARTIAL: giao cả order; chưa có claim/release/phục vụ từng dòng |
| 6 | Bill và thao tác bàn/order | PARTIAL: xem tổng hợp có; chuyển bàn đang dở; in/ghép/tách/điều chỉnh còn thiếu |
| 7 | Payment/Refund | PARTIAL: Cash v1 có bằng chứng PG; QR thật/refund Mobile/thanh toán cả phiên chưa hoàn thiện |
| 8 | Hoàn tất phiên, đồng bộ, RBAC và E2E | PARTIAL, có BUG P0: đóng phiên/event consistency; chưa chứng nhận E2E toàn luồng |

DONE chỉ áp dụng cho phạm vi hẹp có bằng chứng được ghi rõ bên dưới; không có
Phase 2–8 nào được chứng nhận DONE toàn bộ. Không gán phần trăm hoàn thành tùy ý.

## Bằng chứng và giới hạn kiểm thử

| Bằng chứng | Kết quả và ý nghĩa |
| --- | --- |
| Chạy mới: `flutter analyze --no-pub` | Exit 1, 5 info lint `curly_braces_in_flow_control_structures`; không có lỗi type/compile được analyzer báo |
| Chạy mới: `flutter test --no-pub --reporter expanded --dart-define=AICOS_MAIN_API=false` | **139 PASS, 0 FAIL**, không có skip được báo; unit/widget và HTTP MockClient, không gọi Backend thật |
| `CASH_PAYMENT_MAIN_INTEGRATION.md`, BE `CASH_COLLECTION_MAIN.md` (04/11) | Lần trước 448 BE PASS/11 SKIP, sau đó riêng 11 PostgreSQL facts PASS/0 SKIP. PG thật + Payment HTTP handlers, nhưng Ordering/Identity/event bus và JWT là test doubles; không phải E2E toàn hệ thống |
| `BARISTA_LIVE_FLOW.md` (04/11) | Đã từng chạy Gateway → PG/Redis: tạo order tại bàn → Brewing → Ready → deliver, giữ Unpaid; sau đó hủy riêng fixture và đóng phiên. Không kiểm thử Cash/QR trong luồng này |
| Tests mới có trong BE working tree | `MobileCounterTests` có 2 test transfer và `StaffDisplayTests` có test scope tên nhân viên. Chưa chạy lại Backend trong lượt audit; không suy diễn test HTTP InMemory thành PG concurrency/E2E |
| Runtime hôm nay | NOT TESTED: không health/deploy/mutation smoke hoặc fingerprint DB mới; thông tin deploy Cash trước đây là bằng chứng lịch sử |

5 lint hiện tại: `main_order_actor_repository.dart:68` và
`main_table_action_handler.dart:87,97,107,110`. Chưa sửa trong lượt chỉ audit.
139 tests PASS không chứng minh các widget/contract mới chưa có test chuyên biệt
đều đúng, hoặc không có overflow ở mọi trạng thái menu mới.

## Bảng GAP

P0: tính đúng tiền, an toàn phiên/trạng thái; P1: hoàn thiện luồng vận hành chính;
P2: cải thiện trải nghiệm/metadata. API_ONLY không đồng nghĩa đã sẵn sàng production.

| Phase | Chức năng | Trạng thái | Vấn đề | Cần sửa Mobile/BE | Ưu tiên |
| ----- | --------- | ---------- | ------ | ----------------- | ------- |
| 2 | Login/me/refresh/logout, scope branch | DONE | Adapter, kiểm tra branch, refresh dùng chung, xóa phiên khi 401; có tests và log login thật. DONE cho contract cơ bản, chưa gồm phục hồi app | Giữ; regression khi sửa flow | P1 |
| 2 | Lưu phiên/đổi mật khẩu bắt buộc | PARTIAL | Token RAM; chưa nối đổi mật khẩu; chỉ có cảnh báo/chặn một số mutation | Mobile; kiểm tra server policy trên mọi mutation | P1 |
| 2 | Branch/Area/Table/floor plan | DONE | Có API thật, khu vực động, 3 branch/90 bàn theo log; không phải dữ liệu Demo khi bật main | Giữ; không seed lại | P1 |
| 2/8 | Session mở, tổng hợp nhiều lượt | PARTIAL | POS và QR cùng session có code; close/checkout/create/transfer chưa cùng protocol đồng thời | BE + Mobile hiển thị phiên đổi | P0 |
| 2 | Guest count/người phụ trách phiên | PARTIAL | Số khách chỉ ghi order note, không có field khách toàn phiên; không được lấy seatCount làm số khách | Mobile/BE contract, xin duyệt nếu cần schema | P2 |
| 3 | Menu thật, giá branch, món hết, options | DONE | ID/required/single/multiple/max/dependency có adapter và tests; log 28 món. Topping mỗi loại 1 phần; combo là product giá bộ | Giữ contract; mở rộng combo thành phần chỉ khi có yêu cầu | P1 |
| 3 | UI đường/đá/topping mới | PARTIAL | Header/chips mới trong working tree; còn thiếu kiểm thử chuyên biệt mới và kiểm tra trên thiết bị | Mobile | P2 |
| 3 | Cart/sửa món trước khi gửi | DONE | Tùy chỉnh/giá/quantity/xóa và request key có tests; server tính lại giá | Giữ; không nhầm sửa cart với sửa order đã gửi | P1 |
| 3 | Tạo order tại bàn/gọi thêm | PARTIAL | API/idempotency đã nối, có smoke thật; chưa đủ race PG nhiều thiết bị, đóng phiên và QR checkout | BE tests + Mobile stale session | P0 |
| 3 | Nháp và request chưa rõ kết quả | PARTIAL | Khóa user/branch/table trong RAM; app restart mất key, chưa có phục hồi bền vững; giá mới cần xác nhận rõ khi checkout | Mobile; tái dùng Order APIs để tra cứu | P1 |
| 3 | Counter/Takeaway | PARTIAL | Create/order filter có thật; Takeaway chưa trả tiền không hiện Bar theo rule BE. Chưa chứng nhận chuỗi trả tiền → Bar → nhận tại quầy qua Mobile | Mobile + BE integration tests | P1 |
| 4 | Barista bắt đầu/hoàn thành cả ticket | DONE | PUT status đã nối, RBAC và luồng API thật có bằng chứng; DONE cho Brewing/Ready, không phải mọi chức năng Kitchen | Giữ; regression | P1 |
| 4 | Tên người gọi/thời gian trên phiếu | PARTIAL | Có batch actors/display-names + UI mới; chưa deploy/kiểm chứng runtime; tên hiện tại, không phải snapshot lịch sử | Mobile + Identity/Ordering tests/rollout | P1 |
| 4 | Batch/remake/stickers | API_ONLY | Có BE; Mobile chỉ gọi queue/status, chưa có nghiệp vụ nhận món theo batch hoặc remake. Stickers GET có write | Mobile + kiểm tra consistency BE trước mở | P1 |
| 4/5 | Giao order chưa trả tiền → Kitchen | BUG | Order ghi Delivered nhưng chưa Completed nên không phát OrderCompleted; Kitchen vẫn ReadyForPickup | BE contract/event + UI queue | P0 |
| 5 | Xác nhận khách nhận cả order | PARTIAL | POST deliver thật, server chặn giao lại; chưa idempotent replay trả cùng kết quả và chưa khép kín Kitchen | BE + Mobile recovery | P1 |
| 5 | Claim/release/phục vụ theo món | UI_ONLY | Demo có task/assignee/expectedStatus; main không có API/persistence tương đương. Main chỉ Counter giao cả order | Mobile + BE sau duyệt role và model | P1 |
| 6 | Xem một bill tổng hợp nhiều order | PARTIAL | GET session bill có Total/Paid/Due; đây là DTO tính từ order, không phải Bill aggregate có vòng đời/audit riêng | BE + Mobile; giữ một bill logic/phiên | P0 |
| 6/7 | Thu tiền toàn bộ bill phiên | MISSING | Cash hiện theo orderId, chưa có session settlement/payment coordinator; không được giả atomic bằng vòng lặp cash POST | BE contract + Mobile confirmation | P0 |
| 6 | In/reprint/trạng thái máy in | UI_ONLY | Demo có state; main receipt API theo order tăng counters ngay GET, không xác nhận in thành công, chưa nối printer | Mobile + BE print contract | P1 |
| 6 | Hủy toàn order | API_ONLY | BE cancel/exception/no-show/unfulfillable có thật; menu main đang disabled. Cancel Counter chưa phân biệt cần Bar duyệt theo trạng thái | Mobile + BE policy/approval | P0 |
| 6 | Sửa/hủy từng món đã gửi Bar | UI_ONLY | Demo có request/approve flow; main chưa có endpoint tương đương. Không dùng AddItem domain thay API sửa món | BE + Mobile, cần audit/version design | P1 |
| 6 | Chuyển nguyên phiên sang bàn trống | PARTIAL | Source API/handler/menu có; khóa cùng key POS và giữ session/order IDs. Chưa chứng nhận PG race với QR/close/payment, Redis recovery; chưa deploy | BE + Mobile tests/rollout | P1 |
| 6 | Ghép bàn/phiên | UI_ONLY | Menu/Demo có, main disabled; chưa có merge contract/quy tắc cart/token/bill | BE design + Mobile sau duyệt | P1 |
| 6 | Tách bill/điều chỉnh bill/lịch sử | UI_ONLY | Main disabled; chưa có allocation/audit/rounding/partial payment contract; không tự tạo bill thứ hai | BE design + Mobile sau duyệt | P1 |
| 7 | Cash theo order, idempotency/concurrency | DONE | Cash v1 nối thật, 11 PG tests lịch sử PASS; receipt khớp order/actor/amount, không tự retry. DONE cho phạm vi thu một order, chưa E2E Redis/phiên | Giữ; tích hợp session coordinator, recovery | P0 |
| 7 | Settlement GET theo order | PARTIAL | Có API và Mobile, trạng thái advisoryOnly; không phải quyền thu tiền/đóng phiên nguyên tử | BE settlement protocol + Mobile | P0 |
| 7 | QR/Bank transfer xác nhận nhận tiền | BLOCKED | BE registry vẫn SimulatedGateway kể cả VietQR; Mobile khóa QR; chưa có evidence manual-confirm/provider thật | BE + Mobile sau duyệt provider/audit/schema | P0 |
| 7 | Refund | API_ONLY | API policy/approve/reject đã có; Mobile chưa nối; refund provider giả trả success, chưa xác nhận trả tiền mặt thực tế và chưa bảo vệ đồng thời đầy đủ | Payments + Mobile; tests PG | P0 |
| 8 | Trả tiền trước rồi gọi thêm cùng phiên | BUG | PaymentSucceeded gọi CloseIfSettled chỉ dựa paid, có thể đóng khi còn pha/chưa giao. Gọi thêm tạo phiên khác | BE lifecycle; Mobile phản ánh kết quả thật | P0 |
| 8 | Close khi còn pending/refund/void | BUG | Close/expiry chỉ đọc projection Ordering, loại order void; không hỏi Payments về tiền nhận muộn/pending/refund | BE settlement giữa services | P0 |
| 8 | Đóng phiên và phục hồi trạng thái bàn | PARTIAL | Nút close có xác nhận/fresh bill; Table service chưa subscribe session lifecycle, không có Cleaning thật | BE + Mobile, không map OutOfService thành Cleaning nghiệp vụ | P1 |
| 8 | Realtime và phục hồi event | MISSING | Main controller tải lại thủ công; chưa SignalR/reconnect/polling. Redis Pub/Sub không retry handler/outbox/inbox | BE reliability + Mobile sync | P0 |
| 8 | Tenant/branch/RBAC/error/validation | PARTIAL | Guards hiện có tốt; main không có Waiter, không tương đương permission Demo; cần thống nhất role phục vụ và approval từng trạng thái | Mobile + BE | P1 |
| 8 | E2E đa service và lỗi mạng/concurrency | MISSING | Test mock/PG đơn service và smoke Bar riêng chưa bao phủ toàn chuỗi tài chính/phiên | Môi trường test cô lập + test runner | P0 |

## Các sai lệch nghiệp vụ quan trọng và nguồn chứng minh

Các BUG dưới đây được xác định bằng đường đi trong source. Lượt này không tái hiện
bằng mutation trên database vận hành; các race được ghi là nguy cơ cần test PG,
không khẳng định đã quan sát hỏng dữ liệu thực tế.

1. **Thanh toán chưa tách khỏi kết thúc phục vụ.**
   `Ordering/Features/Orders/OrderEventHandlers.cs::PaymentSucceededHandler` gọi
   `Qr/TableSessions.CloseIfSettledAsync`. Hàm này chỉ xét các order không void
   đã Paid/Refunded, không xét Delivered/Ready hoặc ý định tiếp tục ngồi bàn.
   Ví dụ trả trước order A lúc Pending → phiên có thể Closed khi món chưa làm;
   gọi thêm B qua POS mở phiên mới. Cần duyệt giữ phiên tới explicit checkout,
   thay vì coi “đã trả tất cả order hiện có” là “đã kết thúc phiên”.

2. **Close/create/QR checkout/transfer chưa đồng bộ một đơn vị phiên.**
   `QrOrderEndpoints.CloseSessionAsync`, `TableSessionExpiryWorker`,
   `TableSessions.CloseIfSettledAsync` không dùng khóa phiên/bàn của POS.
   `CheckoutAsync` kiểm tra IsOpen trước khi save nhưng không khóa chung.
   Có cửa sổ đóng giữa lần kiểm tra và ghi order mới. Ngoài ra close dựa trên
   Paid/Refunded của Ordering, bỏ qua void dù Payments có thể còn tiền/refund
   cần xử lý. Snapshot `/payments/orders/{id}/settlement` ghi rõ AdvisoryOnly;
   gọi GET rồi đóng ngay vẫn không giải quyết race xuyên service.

3. **Giao món trước trả tiền không dọn trạng thái Kitchen.**
   `Order.Deliver` ghi DeliveredAtUtc, giữ Ready khi Unpaid.
   `OrderEndpoints.DeliverAsync` chỉ phát Completed khi order Completed;
   nhánh còn lại chỉ Changed("Delivered"). Kitchen chỉ có
   `KitchenOrderCompletedHandler` để complete ticket. Vì vậy ticket có thể còn
   trong queue ReadyForPickup dù khách đã nhận. API remake vẫn chỉ kiểm tra
   ticket ReadyForPickup, có thể pha lại sau giao trong khi Ordering bỏ qua
   ApplyRemake khi DeliveredAtUtc đã có. Cần event giao món riêng/contract phù hợp,
   giữ nguyên việc order chưa thanh toán vẫn Unpaid.

4. **Đổi service-type hiện có có thể làm lệch session.**
   `OrderEndpoints.SwitchServiceTypeAsync` chỉ đổi Order rồi SaveChanges;
   không cập nhật TableSession hoặc Kitchen. `Order.SwitchServiceType` không
   được sử dụng như chuyển nguyên phiên. Phải khảo sát Web caller và thêm guard
   tương thích cho order đã gắn session; không xóa/đổi endpoint ngầm.

5. **Cancel và payment chưa phối hợp nguyên tử; trạng thái Bar chưa khóa quyền hủy.**
   `Order.CancelOrder` chặn paid/completed/void nhưng không bắt buộc Bar/Manager
   duyệt khi Preparing/Ready; Counter cancel có thể hủy order chưa trả tiền đã
   giao. `CancelAsync` không dùng khóa Payments; success đến muộn chuyển refund
   Needed nhưng session/queue có thể đã thay đổi. Chưa được mở menu Cancel trên
   main chỉ bằng cách nối nút tới endpoint này.

6. **Bill tính từ projection không phải ledger settlement.**
   `QrBillResponse.From` dùng Order.IsPaid (bao gồm Refunded) để cộng Paid toàn
   FinalAmount; không trừ hoàn tiền hoặc biết pending/failed/refund đang chờ ở
   Payments. UI không được dùng Due=0 làm bằng chứng hết mọi nghĩa vụ tài chính.
   `PaymentsDbContext` hiện có Payments/Refunds/WebhookEvents/config, không có
   Bill aggregate độc lập. Giữ một bill logic cho session; không tự thêm bảng
   hoặc giả định trạng thái Bill UNPAID→PAID→CLOSED đã persist trên main.

7. **Thiếu bảo đảm giao event và thứ tự.**
   `BuildingBlocks/Messaging/RedisEventBusSubscriber` ghi rõ failed handler chỉ
   log, không retry; Redis Pub/Sub không giữ sự kiện cho consumer offline.
   `OrderCreatedHandler` và `KitchenPaymentSucceededHandler`: payment đến trước
   khi ticket tồn tại sẽ bị bỏ qua; takeaway có thể không hiện Bar nếu không
   có replay/reconciliation sau đó. POS create replay trả order ngay, không
   phát lại Created. Cash replay có sửa PaymentSucceeded nhưng chưa thay được
   durable recovery toàn flow. Transfer cũng publish sau commit; bus lỗi có
   thể trả lỗi dù bàn đã chuyển, hoặc event cũ ghi đè tên bàn mới.

8. **Refund chưa đủ an toàn để mở trên Mobile.**
   `RefundEndpoints.RequestAsync/ApproveAsync/RefundProcessor` chưa dùng chung
   `PaymentOrderLock` hoặc idempotency như Cash; tổng đã hoàn/pending được kiểm
   tra trước save nên cần test approve/request đồng thời. `SimulatedGateway`
   trả refund success giả; Cash refund đánh dấu success theo processor, chưa
   có bước thu ngân xác nhận đã giao tiền lại. Không coi API success là tiền
   ngoài ngân hàng đã hoàn thực tế.

9. **Khả năng lệch giá tại xác nhận.**
   Cart dùng menu đã tải; server chốt lại giá/availability tại POST. Server không
   tin giá Mobile là đúng, nhưng cần kiểm tra thêm trải nghiệm khi giá đổi giữa
   confirmation và submit, tránh thu ngân tưởng tổng cũ là số tiền đã chốt.

## Delta đang làm dở trước lượt audit

- Mobile: header/chips đường/đá/topping; menu ba chấm bàn và order; coordinator
  `MainTableActionHandler`; actor batch repository; tên và thời điểm gọi món
  trên ticket/order. Các mục ghép/tách/điều chỉnh/sửa/hủy trong main vẫn disabled.
- BE: `StaffDisplayEndpoints`, `OrderCreatorEndpoints`, `TableTransferEndpoints`,
  `TableTransferredIntegrationEvent`, Kitchen transfer handler, đăng ký routes
  và tests. Source có trong working tree không đồng nghĩa image đang chạy đã có.
- Transfer mới chỉ nhận bàn trống cùng branch, chuyển nguyên session và các round
  active chưa thanh toán; không đổi giá, không tạo lại order/ticket. Có replay
  đơn giản theo expected source/current target. Còn thiếu PG race với QR/close,
  chuẩn hóa conflict từ unique index và cơ chế thứ tự/recovery event.
- Tên nhân viên chỉ tra ID trong tenant/branch với endpoint staff tối thiểu,
  không mở Management directory. Là tên hiện tại; nhân viên đổi tên/đổi branch
  hoặc bị xóa có thể không resolve. Cần fallback trung thực, không lấy tên Demo.

## API tái sử dụng, mở rộng và đề xuất

| Nhóm | Giữ/tái sử dụng | Mở rộng hoặc tạo khi thiếu | Tác động Web/Mobile |
| --- | --- | --- | --- |
| Identity/Tables/Menu | auth/me/branches, floor-plan/table detail, branch menu | Hoàn thiện staff display-names đang code | Endpoint thêm riêng; không mở quyền /users; giữ DTO cũ |
| Create/rounds | POST orders + Idempotency-Key, GET sessions/bill | Chung session concurrency cho POS/QR/close/transfer | Giữ URL/body cũ; test legacy Web không gửi tableQrToken |
| Kitchen/Serving | queue/status, POST orders/{id}/deliver | Delivery event/contract + recovery; claim/release chỉ sau duyệt role/model | Không đổi nghĩa Ready/Paid hoặc lấy Bar hoàn thành làm đã giao |
| Bill | GET sessions/{id}/bill | Session checkout/settlement coordinator và eventual bill lifecycle cần thiết | Additive DTO/endpoint; giữ một bill/phiên |
| Move | API transfer đang code | Hoàn thiện concurrency/event reconciliation trước rollout | Tái dùng API mới; không dùng service-type thay thế |
| Merge | Chưa có API tương đương | Đề xuất orchestration merge session sau duyệt source/target/cart/token | Không nối menu vào Table CRUD; không tạo order mới để giả ghép |
| Split | Chưa có API tương đương | Đề xuất phân bổ thanh toán theo dòng/quantity hoặc người trả, giữ bill gốc | Nếu cần nhiều bill thực sự phải xin duyệt mô hình riêng |
| Sửa/hủy/điều chỉnh | cancel/exception/refund có sẵn | Trước tiên sửa guard/review caller; thêm change-request/approval khi thật sự thiếu | Không biến cancel toàn order thành hủy từng món |
| Payment | Cash v1, transactions list, settlement, refund API | Session orchestration; QR evidence/provider và audit thực tế | Giữ Cash theo order cho Web cũ; không vòng lặp thu cả bill rồi báo atomic |
| Print | Có receipt/stickers nhưng GET ghi counters | Read-only bill view + print job/ack/failure/idempotency | Không phá endpoint GET hiện tại; thêm API đúng semantics sau review caller |

Các tên coordinator/merge/split/change-request là **phương án**, chưa phải endpoint
đã có. Mọi field/endpoint mới phải additive; rà Web trong phạm vi source khả dụng,
contract regression và release notes trước thay đổi hành vi. Chưa audit source Web
riêng vì không có repo Web trong phạm vi lượt này.

## Kế hoạch hoàn thiện để duyệt

1. **Chốt invariants (P0), chưa cần schema:** một session có một bill logic;
   trả trước không tự giải phóng bàn; xác định điều kiện kết thúc phục vụ và
   refund/pending nào chặn đóng; phân biệt Cashier giao cả order với Staff nhận
   theo món. Viết scenario/contract trước sửa, giữ Web/Demo regression.
2. **Sửa consistency đang có (P0):** phối hợp session locks cho create/add/QR/
   close/expiry/transfer; delivery event và Kitchen guard; kiểm soát service-type
   trên session order; cancel/payment/refund concurrency và tiền nhận muộn.
   Không gọi một advisory GET là distributed lock. Nếu cần checkout intent,
   version/outbox/lease persist thì trình thiết kế SQL trước, không tự migration.
3. **Hoàn thiện phần đang dở (P1/P2):** chuyển bàn an toàn, batch tên người tạo,
   menu ba chấm, UI options, sửa 5 lint. Test 360/393/430px cho nội dung dài/menu
   disabled/loading/stale session; chứng minh main không đi vào Demo mutation.
4. **Bill và Cash toàn phiên (P0):** giữ GET bill hiện có, bổ sung coordinator
   idempotent cho session sau review invariant; thể hiện từng round đã thu/chờ
   đồng bộ, tổng phải thu, phí/discount/refund đúng ledger. Không hứa all-or-none
   khi gọi nhiều payment order độc lập. Trình schema nếu bắt buộc persistence mới.
5. **CRUD nghiệp vụ (P1):** hủy toàn order theo trạng thái/quyền trước; tiếp theo
   yêu cầu sửa/hủy từng món, lịch sử audit; ghép bàn và phân bổ tách thanh toán
   theo phương án được duyệt. Không bật nút bằng state giả.
6. **QR/refund/print (P0/P1):** chọn evidence manual-confirm hoặc provider thực;
   bằng chứng/reference/actor/idempotency; QR Pending không thành công tự động.
   Refund có xác nhận trả tiền thật + concurrency; print có job/ack/failure,
   không tăng counters khi chỉ xem. Mọi tích hợp/provider/schema cần duyệt riêng.
7. **Đồng bộ và nghiệm thu (P0):** SignalR hoặc polling có reconnect/resync;
   durable event recovery được duyệt; E2E PG/Redis/services cô lập, tài khoản đăng
   nhập thật và fixtures riêng. Chạy cả trả trước/trả sau/mang về/nhiều lượt,
   hai thu ngân, webhook trễ/trùng, consumer offline, app timeout/restart,
   hủy/refund/chuyển/đóng đồng thời. Chỉ sau đó kiểm thử thiết bị và rollout.

Không cần viết lại các adapter/catalog/cart/Cash v1 đã đúng. Tách repository,
workflow/coordinator, DTO và widget theo trách nhiệm; screen chỉ phối hợp state
và điều hướng. Giữ cờ Demo và request/response Web hiện có.

## Điểm cần duyệt và tiêu chí nghiệm thu

- Duyệt thứ tự trên và quy tắc giữ phiên sau trả trước, điều kiện served/paid/
  refund được đóng. Không sửa mô hình một session/một bill ngoài phê duyệt.
- Duyệt ai được phục vụ: main hiện Counter roles, Demo có Waiter khác nghĩa;
  chưa tự tạo role mới hoặc mở quyền JWT.
- Duyệt policy move session có round đã trả, merge session/cart/guest token và
  split chỉ là phân bổ tiền hay nhiều bill pháp lý. Mặc định chưa hỗ trợ move
  round paid và chưa tạo bill thứ hai.
- Duyệt thiết kế DB riêng nếu cần version/audit/outbox/allocation/print job;
  review SQL/migration/rollback trước thực thi. Không dùng migration Payment
  từ BE public cũ áp vào database-per-service của main.
- Duyệt môi trường E2E, fixtures/account và mutation test riêng trước chạy;
  không dùng đơn người dùng thật làm dữ liệu thanh toán test.
- DONE cuối: đúng tổng tiền và phiên, không thu/giao/hủy/hoàn trùng, không đóng
  khi chưa hợp lệ, mất event/request có phương án phục hồi, RBAC/tenant/branch
  đúng, test mock/PG/E2E/skip phân biệt, Demo và Web contract regression PASS,
  formatter/analyzer PASS, responsive và thiết bị được ghi bằng chứng.

**Dừng tại báo cáo. Chưa tiếp tục code hoặc triển khai kế hoạch khi chưa được duyệt.**
