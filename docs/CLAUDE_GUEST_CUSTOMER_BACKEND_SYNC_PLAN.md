# AICOS — Claude: kế hoạch nối Backend và đồng bộ Guest/Customer

Ngày: 25/11/2026. **PLAN — chưa triển khai adapter, gọi API hoặc thay đổi Backend/database.**

## 1. Mục tiêu và phạm vi đã chốt

Nối UI Guest/Customer đã hoàn thành với Backend qua API Gateway, đồng bộ với Staff → Kitchen → Serving → Cashier theo dữ liệu thật. Giữ responsive và toàn bộ Demo Mode; không thiết kế lại UI.

**Yêu cầu mới nhất thay thế kế hoạch UI ban đầu:** khách không thanh toán trên app, không có nút gọi/hủy yêu cầu thanh toán. Chỉ xem món, tạm tính/trạng thái phiên và hướng dẫn báo nhân viên tại quán. Cash/QR do Cashier xử lý ở module Staff hiện có. Không nối các method `requestPayment`/`cancelPayment` còn thừa trong interface chỉ vì chúng tồn tại.

- Guest xem chi nhánh/menu không cần đăng nhập. QR hợp lệ mới được thêm/đặt món.
- Một session có nhiều Order, một Bill gốc; không thu riêng Order tại bàn.
- PAID không tự đồng nghĩa SERVED/CLOSED; đóng chỉ từ Backend sau đủ điều kiện.
- Main API không fallback fixture, không sinh Order/PAID/notification giả.
- Không thay đổi WIP payOS/K80/T5/chuyển khoản, không trộn chúng vào nhánh tích hợp.
- Lượt lập kế hoạch này không sửa Dart, BE, secrets, Docker, schema hoặc dữ liệu; không commit/push.

## 2. Nguồn và phiên bản đã kiểm tra

| Nguồn | Bằng chứng đọc ngày 25/11 | Cách sử dụng |
| --- | --- | --- |
| Mobile `main` và remote | `43eda421ea7984ec206191bba4e113b7487c1d15`, gồm commit code `88146d0a0719a7d9fcbf38afbeb26489ddafba24` | Baseline Guest/Customer đã push; còn WIP ngoài phạm vi |
| Backend GitHub `main` | `git ls-remote` trả `514ef53212191b67faf1e08094f57ac6117ae5af` | Baseline contract để lập kế hoạch, cần kiểm lại khi bắt đầu code |
| BE worktree `aicos-payment-main-integration-20261119` | Branch `be/line-cancel-20261124`, HEAD `514ef53` + WIP | Sáu file QR/cart/hub/order/public branch/menu đã so sánh và khớp `origin/main` sau chuẩn hóa CRLF; không coi mọi WIP là main |
| BE worktree publish T7 | `be/line-cancel-publish-20261124`, HEAD `c20a77e34665a5cd451c92f7abe0a64e98655422` | T7 ở nhánh riêng; không tự merge hoặc phụ thuộc khi chưa được duyệt |
| `D:\ki9\sep490\Sep490\AICOS-BE` | Branch `be/cashier-dashboard-migration-review`, HEAD `98c2783` | Source cũ mà mapping G9 đã dùng; không chọn làm baseline chỉ vì tên thư mục |

Đã đọc Mobile `customer_repository.dart`, `customer_context_controller.dart`, hub/controller hiện có và báo cáo G0–G9. Backend đã đối chiếu `QrOrderEndpoints.cs`, `QrCart.cs`, `OrderTracking.cs`, `OrderEndpoints.cs`, public branch/menu, enum Order và các route customer/auth. Đây là **source audit**, chưa là runtime/API/database PASS.

Kết quả trước task này: analyzer 0 issues; full Demo **1056 PASS / 10 SKIP**, Main isolation **3 PASS**. Không dùng các số này làm bằng chứng tích hợp mới.

## 3. Mapping cập nhật và khả năng tái sử dụng

URL dưới đây theo route service `/api/v1/{RoutePrefix}`; phải kiểm tra Gateway và phiên bản image thực tế trong R0 trước khi gọi.

| Nhóm | Contract hiện có | Đánh giá / việc tiếp theo |
| --- | --- | --- |
| Chi nhánh | `GET /api/v1/identity/branches/active?tenantCode=...`, anonymous | Có tên, địa chỉ, phone, opening/closing time; map null đúng, không tự đặt hotline/giờ mở cửa |
| Menu/options | `GET /api/v1/menu/public/branches/{branchId}/menu`, anonymous | Tái sử dụng parser/model thuần của Staff nếu phù hợp; ProductId/OptionIds thật; không dùng client authenticated Staff. Chưa trả món sold-out thì không tạo món giả để lấp UI |
| Scan | `POST /api/v1/orders/qr/scan { qrToken }` | Trả token/session/tenant/branch/table/area; **có thể mở phiên thật**, không phải read-only. Không trả floor/map coordinates |
| Guest scope | `X-Table-Session` | Bắt buộc cho các route QR; không thay bằng JWT Cashier. `GuestSessionTokens` hiện ký từ sessionId/secret, chưa có claim expiry trong format token; TTL giỏ 6 giờ không phải TTL token |
| Cart | `GET /qr/cart`; `POST /qr/cart/items`; `PUT/DELETE /qr/cart/items/{lineId}`; `DELETE /qr/cart` dưới `/api/v1/orders` | Server Redis cart **chung cả bàn**. Add là tăng số lượng, không được tự retry như GET khi mất ACK |
| Checkout | `POST /api/v1/orders/qr/checkout { note, promotionCode? }` | `TakeAsync` lấy cart nguyên tử, restore khi lỗi; chưa có key/receipt chống trùng phía client. Không đáp ứng `findOrderByKey` của Demo |
| Order/session | `GET /api/v1/orders/qr/orders`, `GET /api/v1/orders/qr/session/bill` | Danh sách trạng thái và projection món theo phiên; Bill projection có items snapshot, totals, cancellation pending, checkout lock; chưa mặc định tương đương Payments ledger |
| Customer history | **Có** `GET /api/v1/orders/mine`, role Customer, lọc tenant + user; `limit` có giới hạn | Sửa kết luận GAP cũ của G9. Chi tiết `GET /orders/{id}` phải kiểm tra ownership và fields trước khi tái sử dụng |
| Auth | `POST /api/v1/identity/auth/login`, `/refresh`, `/logout`; `GET /auth/me` | Dùng flow Customer riêng, không qua `MainIdentity.isSupportedStaff`; review body/response, active tenant và multi-role |
| Customer data | `/api/v1/customers/me`, `/me/loyalty`, `/me/preferences`, `/me/vouchers` | Có endpoint; map fields thực tế, field thiếu thì ẩn/hiện không khả dụng, không lấy fixture sinh nhật/tier/AI |
| Notifications | `/api/v1/customers/me/notifications`, `/unread-count`, POST `/read-all`, POST `/{id}/read` | Chỉ Customer; phân trang, scope và dedup. Guest chưa có REST inbox bền vững |
| Realtime | SignalR `/hubs/orders`, Guest `sessionToken`, Customer JWT; `OrderChanged`, `SessionClosed` | Chỉ là tín hiệu thay đổi, phải REST resync. Payload chưa có durable event cursor/entity revision để bảo đảm thứ tự |
| Indoor Map | Staff floor-plan chưa phải public layout có WC/Bar/tọa độ/version | BLOCKED Main; không dùng quyền Staff hoặc fixture bản đồ mà bỏ nhãn Demo |
| Banner/ưu đãi chung/sinh nhật/AI | Chưa xác minh contract công khai đầy đủ | Không tự tạo endpoint. Home có menu/branch thật vẫn chạy, section thiếu capability phải ẩn hoặc ghi rõ chưa khả dụng |
| Thanh toán khách | UI đã bỏ | **Ngoài phạm vi tích hợp.** Không gọi payment-access, tạo payment, bill-request hay cancel-payment từ Guest |

## 4. P0 và quyết định cần duyệt trước phần đặt món

### P0-A — QR PayFirst mâu thuẫn luồng hiện tại

- `Order.PayFirst => TableSessionId != null && CashierId == null`. Checkout QR tạo Order không có CashierId, vì vậy thuộc nhánh trả trước theo model hiện có.
- UI Guest mới không thu tiền trên app; yêu cầu vận hành mong muốn gọi món → Bar pha → phục vụ → thu ngân thu theo phiên. Nối thẳng checkout legacy có thể tạo đơn nhưng không vào luồng pha phù hợp.
- **Đề xuất cần duyệt:** Guest Dine-in dùng luồng Bill phiên, được tiếp nhận pha chế trước khi Cashier thu tiền, cùng chính sách với POS Dine-in; identity người đặt vẫn là Guest/Customer, tuyệt đối không giả CashierId để lách PayFirst.
- BE cần thiết kế cách biểu diễn nguồn đặt/điều kiện admission rõ ràng; ưu tiên contract/cột hiện có nếu đủ, chỉ đề xuất migration additive khi cần lưu dữ liệu mới. Kiểm tra Order, SessionBilling, Kitchen Recovery/Cup và event consumers trước khi chọn cách sửa.
- Không tự mở cờ hoặc thay PayFirst cho đơn legacy/Takeaway. Chặn trộn luồng cũ theo chính sách đã chốt; xác định cách nhận biết phiên không tương thích bằng response rõ ràng.

### P0-B — Giỏ chung hay riêng thiết bị

- **Khuyến nghị MVP cần duyệt:** dùng server cart chung theo bàn để tái sử dụng contract, UI ghi rõ “Giỏ hàng của bàn”; mọi thay đổi được resync. Đăng nhập không clone hoặc đẩy lại toàn giỏ local.
- Nếu muốn giỏ riêng từng máy, phải thiết kế owner/draft/checkout riêng phía Backend; không mô phỏng bằng clear-cart + thêm lại vì có thể xóa món người khác.
- Checkout phải kiểm tra revision/snapshot giỏ đã xác nhận để không âm thầm đặt cả món người khác vừa thêm. Nếu contract chưa đủ revision, ghi BLOCKED cho bảo đảm này và trình additive API/schema proposal; không coi nút disabled ở một máy là đủ chống race.

### P0-C — Idempotency và crash recovery

- Atomic take chống tiêu thụ cùng một cart snapshot, nhưng không phải durable idempotency toàn luồng. Sau crash/lost ACK hoặc có món mới thêm vào cart, retry có thể không xác định được Order của thao tác cũ.
- **Đề xuất kỹ thuật:** checkout nhận operation key ổn định + payload/cart fingerprint hoặc revision; transaction lưu Order và receipt/outbox cùng key/scope. Cùng key/cùng payload trả lại cùng Order; cùng key/khác payload trả 409. Có truy vấn receipt/result khi response bị mất.
- Với add-item (increment), cần idempotency/revision hoặc contract set-state an toàn; trước khi có, không tự retry POST sau timeout. Không thể suy ra chính xác Order từ “đơn mới nhất” khi nhiều điện thoại đặt đồng thời.
- Thiết kế schema/index/TTL/audit/rollback nếu thiếu durable storage; chỉ tạo proposal/migration sau review, không apply database đang dùng. Không giữ transaction PostgreSQL trong lúc gọi HTTP/Redis; kiểm tra recovery cho ranh giới Redis cart ↔ PostgreSQL Order.

### P0-D — Bill, khóa checkout và đóng phiên

- `GET /qr/session/bill` hiện là projection từ Order, không phải mặc định một bản đọc authoritative của Payments Bill. Phải đối soát giảm giá/đơn hủy, PAID outbox lag, QR pending ở Cashier, cancellation/transfer và checkout lock.
- QR checkout hiện dùng `TableSessions.EnsureCanAddRoundAsync` (guard legacy kiểm tất cả Order đã paid/refunded), chưa chứng minh tham gia đầy đủ freeze/barrier của SessionBilling khi gọi thêm đồng thời với Cashier thanh toán.
- Guest chỉ đọc. Nếu projection chưa đủ để chặn gọi thêm/hiển thị tạm tính đúng, cần contract read-only scoped theo session và server mutation guard; không gọi Cashier Bill API bằng quyền giả và không tự cộng lại thành số tiền đã xác nhận.
- PAID còn món chưa phục vụ: không đóng phiên. Idle expiry hiện chỉ chọn phiên không có Order trong source đã đọc; không kết luận worker đóng mọi phiên đã trả tiền chỉ từ comment cũ. Audit các close path khi làm R4.

## 5. Kiến trúc client và đồng bộ

### Adapter theo khả năng, không bật toàn bộ một lượt

- Bổ sung Main Customer repository/client riêng, reusing transport/parser thuần của Mobile; không tái sử dụng singleton Staff đang mang credentials.
- Repository Demo giữ nguyên. Main client chỉ lấy dữ liệu thật; capability chưa có hiển thị unavailable tại đúng section, không làm Home/Menu lỗi toàn bộ do notifications/map chưa hỗ trợ.
- `CustomerHub.forApp()` và `CustomerShell` hiện chặn cả khu khách bằng `UnavailableCustomerRepository`; cần mở dần nhánh Main browse-only khi R1 đã đạt, không xóa guard toàn bộ trước khi đủ contract.
- Không giữ giả định `CustomerRepository.submitOrder/findOrderByKey` đã có Backend tương đương. Dùng mapping/contract đã duyệt, không viết adapter trả success giả để khớp interface Demo.
- Lưu session/Customer tokens tách Staff; review secure storage hiện có trước khi thêm dependency. Memory-only chỉ phục hồi qua điều hướng trong một process; không báo là app-restart recovery. Không log token/header/query secret hoặc đưa chúng vào screenshot/Git.

### Nguồn sự thật

| Dữ liệu | Authority | Hành vi Mobile |
| --- | --- | --- |
| Menu, option, giá hiện hành | Menu API | Cache read-only theo tenant/branch/version; reprice trước khi đặt |
| Cart | Ordering/Redis theo contract đã duyệt | Response snapshot cập nhật UI, không cộng optimistic rồi cộng lại khi ACK; lỗi giữ ý định để reconcile |
| Order và món đã đặt | Ordering snapshot | Giữ snapshot giá/options, không lấy Menu mới để tính lại |
| Pha chế/Cup/Serving | Kitchen → Ordering contract hiện có | Guest chỉ xem; không dùng timer để tự chuyển READY/SERVED |
| Bill/PAID/checkout lock | Payments ledger + Ordering projection đã đối soát | Tạm tính phải ghi đúng; chỉ nhận PAID từ trạng thái Backend có thẩm quyền |
| Session open/closed/table transfer | Ordering/Table owner theo contract | SessionId bất biến qua chuyển bàn; cập nhật TableId/area từ snapshot mới |
| Member profile/voucher/inbox | Customer/Identity API | Scope đúng user/tenant, logout xóa dữ liệu cá nhân |

### Event, reconnect và lỗi mạng

1. Tải snapshot ban đầu → kết nối SignalR → resync lại sau khi kết nối để khép khoảng trống subscribe. Event tới trong lúc tải thì đánh dấu cần refresh, tránh ghi đè snapshot mới bằng request cũ.
2. `OrderChanged`/`SessionClosed` là tín hiệu invalidate: debounce/coalesce và GET Order/Bill/context; event trùng không sinh thêm Order, cart line hoặc thông báo.
3. Không chỉ dựa `AtUtc` để bỏ mọi event cũ: remake có thể chuyển trạng thái hợp lệ. Khi chưa có version/cursor, REST resync là authority; map enum lạ sang trạng thái an toàn và refresh.
4. Reconnect, trở lại foreground, đổi token hoặc mạng hoạt động lại: resync snapshot đầy đủ. Disconnect cũ khi logout/đổi session; hủy response thuộc context cũ bằng request generation/scope check.
5. Polling có giới hạn khi tab đang xem và hub không khả dụng; dừng khi background/dispose. Không gọi nhiều bộ polling cho từng card hoặc mở connection mỗi lần build.
6. Retry GET có backoff/cancel. POST cart/scan/checkout không tự retry khi kết quả chưa rõ cho tới khi contract bảo đảm idempotency/reconciliation. Không tự tạo lại session sau token lỗi nếu còn hoạt động cần xác minh.
7. Guest transactional notifications dùng sự kiện phiên + state client được gắn nhãn đúng khả năng lưu trữ. Sau reconnect có thể phục hồi trạng thái hiện tại từ Orders, không tuyên bố phục hồi đầy đủ lịch sử inbox nếu không có API bền vững.

### Map trạng thái

`Pending` = đã ghi nhận/chờ tiếp nhận, `Confirmed` = đã tiếp nhận, `Preparing` = đang pha, `Ready` = đã pha xong/chờ giao, `Completed` = đã phục vụ theo meaning của backend; `Cancelled/NoShow/Unfulfillable` có trạng thái riêng. Xác minh `DeliveredAtUtc`/Cup completion trước khi dùng Completed cho toàn Order. Không dựng timestamp cho bước Backend không trả, không gộp paid vào served.

## 6. Các bước triển khai đề xuất

| Task | Việc làm | Đầu ra / điều kiện PASS |
| --- | --- | --- |
| R0 — Chốt baseline/test target | Xác định branch/commit/image, Gateway, DB từng service, flags; đọc AGENTS; kiểm WIP; chuẩn bị plan test riêng | Ghi fingerprint và contract inventory; không tự sửa runtime đang dùng. Mọi mutation/E2E chỉ trên stack/database cô lập được duyệt |
| R1 — Public browse | Branch API → Home/picker; Menu/options → danh sách/chi tiết thật; adapter trạng thái section | Browse không cần QR; branch/null fields/sold-out/ảnh lỗi xử lý đúng; Main không lẫn fixture; responsive giữ nguyên |
| R2 — QR/context/auth scope | Sau gate scanner/storage: parse QR an toàn, preview/confirm, scan qua Gateway trên test stack; token/context validation | Không biến URL QR bất kỳ thành API base URL; hủy scan không phá phiên; token sai/cross-scope bị từ chối; scan side effect được kiểm soát |
| R3 — Cart/checkout bền vững | Chỉ sau duyệt P0-A/B/C; proposal BE đúng service, adapter/client và concurrency/recovery | Hai máy không mất/đặt trùng món; lost ACK tìm được đúng kết quả; Kitchen tiếp nhận đúng policy, không cần Guest thanh toán trên app |
| R4 — Orders/Bill/Serving sync | Snapshot, realtime/resync, checkout lock; kiểm cashier payment → guest view → serve → close | Cùng session/Order/Cup giữa các vai trò; Bill nhiều lượt đúng tiền, PAID chưa giao đủ không CLOSED; không gọi thêm sau khóa/PAID |
| R5 — Customer | Login/refresh/logout riêng, profile, `/orders/mine`, loyalty/voucher, giữ session/cart | Không phát lại cart/order lúc login; lịch sử trước login không tự gán vào member; user/tenant isolation; field thiếu không fake |
| R6 — Notifications | Customer inbox/read/unread + realtime; Guest transactional events; refresh lúc reconnect | Badge đúng, read-all scoped, dedup REST+hub, không lộ giao dịch/ưu đãi cá nhân của người khác |
| R7 — Map/benefit gaps | Contract public branch/floor/layout/version, chung ưu đãi/AI nếu cần | Chỉ thiết kế proposal nếu chưa đủ. Có thể tiếp tục vận hành Menu/Order trong khi map Main chưa khả dụng |
| R8 — Full-stack acceptance | Cô lập PostgreSQL/Redis/Gateway + các service thật, Flutter live client và thao tác thiết bị | Bằng chứng HTTP/DB/event và UI riêng; đối soát Order/Bill/Kitchen/Reporting; không dùng mock để tuyên bố E2E |
| R9 — Rollout review | Checklist schema/ACL/secrets/features/backup/monitoring/rollback | Chỉ readiness report; chờ duyệt riêng trước migration, deploy hoặc bật feature thật |

R1 là phần nên code đầu tiên. R2–R4 không được nối mutation thật chỉ vì có route. R5 đọc profile/history có thể làm độc lập sau khi auth/test fixture được duyệt, không phải chờ Map/AI.

## 7. Test plan và điều kiện nghiệm thu

### API/client contract tests

- Branch/menu 200/empty, image lỗi, null phone/hours, 401/403, 404 capability thiếu, 422 validation, 409 stale, 429, timeout/5xx. Không chuyển mọi lỗi thành “không kết nối được BE”.
- Map GUID/options/min-max/topping/price; tiền VND không double/round sai; unknown enum không crash.
- Guest không có Customer JWT vẫn browse; session token chỉ gửi endpoint/hub được phép; refresh Customer không ghi đè Staff credentials.
- Main isolation, module unavailable, lifecycle/cancel; Demo regression giữ nguyên.

### PostgreSQL/Redis/Gateway E2E cô lập — sau gate

1. Guest browse → scan một bàn → chọn option → submit → Staff/Kitchen thấy cùng Order/session → Bar pha → Staff giao → Guest cập nhật đúng.
2. Hai lượt cùng session, một Bill; giá Menu đổi sau Order không làm đổi snapshot.
3. Hai điện thoại thêm/sửa/xóa/checkout; cart revision stale 409, tổng lượng đúng, không vô tình đặt món ngoài snapshot đã xác nhận.
4. Duplicate add/checkout, timeout trước/sau commit, mất ACK, client/service crash và Redis restart: đúng một Order/operation, có đường phục hồi kết quả chắc chắn; không lấy “đơn gần nhất” làm bằng chứng.
5. Kitchen offline rồi trở lại: admission recovery tạo đúng một ticket/Cup, không pha lại món đã hoàn thành.
6. Cashier bắt đầu checkout/PAID đồng thời Guest gọi thêm: một kết quả hợp lệ, không bỏ sót món hoặc sai Bill; Guest không có API quyền thu tiền.
7. PAID nhưng đang pha/đang mang → phiên còn mở; sau đủ serving và Backend close thành công → Guest CLOSED, không tự mở phiên mới khi reconnect.
8. Table transfer: giữ session/Order/Cup, Guest thấy bàn đích; không tự chuyển nghĩa vụ tiền hoặc implement Item Transfer V2.
9. Login giữa cart/pending submit; token hết hạn/logout/đổi tài khoản; không clone Order, gắn nhầm khách hoặc lộ history/voucher.
10. Hub event trùng/đảo thứ tự/lost event, reconnect/foreground, response cũ về muộn; REST snapshot nhất quán. Customer notification REST và hub không đếm đôi.
11. Session/tenant/branch/token cross-scope bị từ chối; QR hết hiệu lực hoặc bị thay dữ liệu; link QR độc hại không đổi server hoặc lộ token.
12. Đối soát với Cashier/Reporting khi module hiện có hỗ trợ; tổng tiền không đếm lại khi reconnect/replay. Không thực hiện giao dịch ngân hàng thật trong E2E này.

### Flutter UI và responsive

Giữ ma trận **320×568, 360×640, 390×844, 430×932, 600×960, 800×1280, 1280×800, 844×390**, text scale **1.0/1.3/2.0**; test với response thật hoặc fixture HTTP đúng contract, tên dài/ảnh lỗi/option dài/keyboard/offline. Không đổi theme/nav 6 tab để né overflow.

Chạy formatter đúng file sửa, `flutter analyze`, full Demo tests, Main-mode tests và Backend test phù hợp phần được sửa. Ghi PASS/FAIL/SKIP/NOT RUN/BLOCKED; snapshot UI/mock HTTP không thay PostgreSQL/Redis E2E hoặc kiểm thử camera thật.

## 8. Môi trường test, an toàn và rollback

- Trước mọi mutation test: xác minh container/project/network/volume/database/cluster id/role/host/port; secrets và JWT riêng, không dùng credentials vận hành. Không chọn database chỉ bằng tên `aicos_payment_test` vì có thể trùng tên trên Windows.
- Test fixture tối thiểu: tenant/subscription hợp lệ, branch, Customer, Cashier/Barista/Staff, bàn/QR, Menu/options và ca nếu policy yêu cầu. Chỉ tạo trong stack test sau approval, không sao chép PII/payment thật.
- Không chạy stack test chung network với DB vận hành, không bind cổng/volume trùng; MigrateOnStartup/seed mặc định tắt. Nếu schema test cần bootstrap/migration, trình target + SQL + preflight riêng trước khi chạy.
- Mobile rollback: tắt riêng capability Main Guest, trả về unavailable chứ không chuyển sang Demo; Staff giữ cấu hình và credentials hiện có.
- BE rollback: additive, public/Web FE contract cũ giữ nguyên; stop new mutations rồi reconcile các operation pending. Không drop receipts/outbox hoặc chạy Down/delete dữ liệu tự động.
- Không bù trừ bằng sửa Ledger, tạo Order mới hoặc tự release custody/reservation. Pending transfer/payment/checkout phải có hướng reconciliation trước khi retry.

## 9. Approval checklist cho giai đoạn tiếp theo

| Gate | Nội dung cần duyệt | Độc lập với |
| --- | --- | --- |
| A — R0/R1 | Mobile Main browse-only, đọc API chi nhánh/menu, adapter + tests; giữ Demo/Staff | Không bao gồm QR scan tạo phiên, sửa BE/DB hoặc runtime deployment |
| B — Nghiệp vụ | Giỏ chung theo bàn; Guest Dine-in được pha trước thu ngân thanh toán theo Bill phiên; không trộn legacy | Không tự duyệt implementation/schema |
| C — Contract/BE | Idempotency cart/checkout, revision, operation receipt, admission và Bill locks/read model; contract additive và SQL proposal nếu cần | Không bao gồm apply schema/vận hành |
| D — Scanner/storage | Dependency/native permission, secure token persistence và QR parsing | Không được tự sửa Gradle hoặc bật camera trên thiết bị |
| E — E2E | Stack/DB cô lập cụ thể, bootstrap schema/fixture, test mutations và cleanup | Không chạm DB hiện dùng, secrets hoặc dữ liệu thật |
| F — Rollout | Migration/ACL/backup/restore, image và feature flags, canary/rollback/monitoring | Chưa được phê duyệt trong task lập kế hoạch này |

Không coi một Gate là duyệt toàn bộ các Gate khác. Hạng mục độc lập tiếp tục làm, nhưng không lách P0 bằng client-only guard.

## 10. Prompt giao Claude

> Đọc `AGENTS.md`, `docs/GUEST_CUSTOMER_BACKEND_MAPPING.md` (kèm cập nhật 25/11) và toàn bộ `docs/CLAUDE_GUEST_CUSTOMER_BACKEND_SYNC_PLAN.md`. Bắt đầu R0: xác định đúng Backend main/worktree/image, bảo toàn WIP, lập API/DTO/auth inventory và báo cáo readiness cho R1 browse-only. Chỉ triển khai các gate đã được người dùng duyệt. Giữ UI responsive, Demo Mode và Staff; Main không dùng fixture/success giả. Không nối QR checkout legacy vào luồng khách mới trước khi giải quyết PayFirst, shared cart, idempotency và Bill freeze. Khách không có thanh toán trên app. Backend sửa trong AICOS-BE có thẩm quyền, chưa sửa ở bước audit; không tạo/áp API/schema/migration mới khi chưa được duyệt. Mọi mutation/E2E chỉ trên test stack được xác minh và phê duyệt riêng. Không deploy, commit/push hay bật runtime. Cập nhật tiến độ, test thực tế, API giữ/mở rộng/thêm mới và blocker sau từng task.
