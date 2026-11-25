# G9 — Guest/Customer: mapping Backend (chỉ lập tài liệu, chưa tích hợp)

Ngày: 25/11/2026. Phạm vi: đối chiếu **đọc source** giữa app Demo (G0–G8) và Backend `AICOS-BE`. **Không** gọi API, không chạm database/Docker, không sửa BE/schema, không bật runtime. Mọi kết luận dưới đây là *đọc code*, chưa kiểm chứng lúc chạy.

## R1 đã nối (client) — 25/11/2026

Main Guest đã đọc **chi nhánh công khai** và **menu công khai** qua `MainCustomerRepository` (browse-only); phần còn lại vẫn chưa nối. Xem `IMPLEMENTATION_LOG.md` và `GUEST_CUSTOMER_R0_BASELINE_AND_R1_SCOPE.md`. Phát hiện cho mapping: `imageUrl` có thể là data URL tới 400.000 ký tự; menu công khai không có món hết hàng; danh mục là động.

## Cập nhật đối chiếu main 25/11/2026 — ưu tiên hơn bảng audit cũ bên dưới

- Kế hoạch nối API và đồng bộ: [CLAUDE_GUEST_CUSTOMER_BACKEND_SYNC_PLAN.md](CLAUDE_GUEST_CUSTOMER_BACKEND_SYNC_PLAN.md). Đây là kế hoạch, chưa có Main Customer adapter hoặc E2E thật.
- BE GitHub `main` được xác minh bằng `git ls-remote`: `514ef53212191b67faf1e08094f57ac6117ae5af`; worktree có HEAD này là `aicos-payment-main-integration-20261119`, còn WIP. Sáu file QR/cart/hub/order/public branch/menu đã đối chiếu khớp committed main; không coi BE gốc `98c2783` là phiên bản triển khai hiện tại.
- Chi nhánh Guest đã có `GET /api/v1/identity/branches/active?tenantCode=...`, anonymous; DTO có địa chỉ, phone, giờ mở/đóng. Lịch sử Customer **đã có** `GET /api/v1/orders/mine`, role Customer, lọc tenant + user. Hai mục này không còn là GAP như audit giới hạn ban đầu.
- P0 mới cần duyệt: QR checkout tạo Order không CashierId → `PayFirst` theo model; khác UI khách hiện không có thanh toán trên app. Không nối thẳng checkout trước khi chốt admission/thu tại quầy theo Bill phiên; không giả CashierId.
- Shared Redis cart và checkout chưa có durable operation key/receipt vẫn là blocker. Atomic take không thay thế idempotency/recovery qua crash hoặc nhiều máy.
- `GuestSessionTokens` hiện chưa có expiry claim trong token format; TTL cart không phải TTL token. Bill QR là projection từ Orders, phải đối soát ledger/checkout lock. Idle expiry trong source main chọn phiên không có Order; ghi chú cũ “everything paid” chưa phải bằng chứng auto-close mọi phiên.
- UI mới **không có cả nút yêu cầu/hủy thanh toán**; chỉ nhắc báo nhân viên tại quán. Không tích hợp `bill-request`, `payment-access` hoặc tạo Cash/QR từ Guest trong đợt này. Những mục thanh toán trong bảng dưới là lịch sử audit, không phải yêu cầu bật lại UI.

## 1. Nguồn đã đọc và độ tin cậy

- `D:\ki9\sep490\Sep490\AICOS-BE` đang ở nhánh `be/cashier-dashboard-migration-review` (commit `98c2783`). Plan nhắc thêm worktree tạm `aicos-payment-main-integration-20261119`; **chưa xác định** nhánh/worktree nào là bản có thẩm quyền cho Guest/Customer. Phải chốt trước khi tích hợp (kế hoạch mục 2).
- File đã đọc: `Ordering/.../Features/Qr/QrOrderEndpoints.cs`, `Ordering/.../Orders/OrderTracking.cs` (SignalR), `Ordering/.../SessionBilling/SessionBillingEndpoints.cs`, `MenuCatalog/.../PublicMenu/PublicMenuEndpoints.cs`, `TableReservation/.../DiningTables/DiningTableEndpoints.cs`, `CustomerEngagement/.../{Customers,Notifications,Loyalty,Vouchers}`, `IdentityOrganization/.../Auth`, `Gateway/appsettings.json`.
- Đường dẫn đầy đủ qua Gateway (route theo `Gateway/appsettings.json`): `/api/v1/orders/**`, `/api/v1/menu/**`, `/api/v1/tables/**`, `/api/v1/payments/**`, `/api/v1/customers/**`, `/api/v1/identity/**`, `/api/v1/ai/**`, hub `/hubs/orders`. Tiền tố chính xác của từng nhóm route (đặc biệt `/me/...` của Customer service) **cần xác nhận lại trong `Program.cs` từng service** trước khi code client.

## 2. Bảng mapping theo capability

Trạng thái: **MAPPED** = có endpoint tương ứng; **PARTIAL** = có nhưng khác hành vi Demo; **GAP** = BE chưa có; **BLOCKED** = cần quyết định chính sách/contract.

| # | Capability (Demo hiện tại) | Backend đã thấy | Trạng thái | Khác biệt / rủi ro |
| --- | --- | --- | --- | --- |
| 1 | Chi nhánh cho Guest (Home, picker) | Staff login dùng `identity.branches(tenantCode)` (đã có ở `MainIdentityRepository`); chưa xác minh quyền ẩn danh/dữ liệu địa chỉ, giờ mở cửa, hotline | PARTIAL | Demo có `address/hours/phone`; BE chưa xác minh trả đủ trường |
| 2 | Menu công khai | `GET /api/v1/menu/public/branches/{branchId}/menu` (`AllowAnonymous`, cache theo branch, không gồm món hết hàng) | MAPPED | Demo hiển thị món "Tạm hết"; BE `includeSoldOut:false` ⇒ không trả món hết → cần đồng bộ (ẩn hay hiện). Tùy chọn/topping dùng `OptionIds` (Guid), khác `CartItem` Demo (size/đường/đá/topping local) — cần adapter như `MainProductOptionsSheet` của Staff |
| 3 | Quét QR → mở phiên | `POST /api/v1/orders/qr/scan {QrToken}` → `SessionToken, SessionId, TenantId, BranchId, TableId, TableCode, AreaName`; tra QR qua TableReservation `GET /public/qr/{token}` | MAPPED | **Scan có thể tạo phiên mới** (side effect) ⇒ không gọi thử trên DB đang dùng. BE không trả tầng (`floor`) mà chỉ `AreaName`; token QR thật khác fixture Demo |
| 4 | Xác thực khách ẩn danh | Header `X-Table-Session` (token ký, chỉ nhận từ scan), mọi route `/qr/*` là `AllowAnonymous` nhưng **kiểm tra session** (`qr.session_invalid`, `qr.session_closed`) | MAPPED | Đúng với quy tắc Mobile: không dùng JWT Staff/Cashier. Cần lưu session token an toàn + TTL; chưa có thiết kế lưu qua restart |
| 5 | Giỏ hàng | **Giỏ nằm trên server (Redis), dùng chung cả bàn**: `GET /qr/cart`, `POST /qr/cart/items {ProductId, Quantity, Note, OptionIds}`, `PUT/DELETE /qr/cart/items/{lineId}`, `DELETE /qr/cart` | PARTIAL/BLOCKED | Demo: giỏ cục bộ từng thiết bị. BE: một giỏ chung nhiều điện thoại ⇒ cần quyết định: dùng giỏ server làm nguồn thật (đổi UX: hai người sửa chung) hay ghép giỏ local rồi đẩy lên lúc đặt (race). Plan: không mặc định giỏ riêng từng thiết bị |
| 6 | Đặt món (idempotent) | `POST /qr/checkout {Note, PromotionCode}`: lấy giỏ **atomically** (`TakeAsync`) → một lần bấm đôi/hai máy chỉ ra một Order; lỗi thì `RestoreAsync` giỏ | PARTIAL | **Không có Idempotency-Key phía client.** Mất ACK ⇒ gọi lại sẽ gặp `qr.cart_empty` ("giỏ trống hoặc đơn đã gửi") ⇒ client phải **khôi phục bằng `GET /qr/orders`** thay vì gửi lại; khác cơ chế "cùng operation key" của Demo. Cần xác nhận có chấp nhận hay yêu cầu BE thêm key (BLOCKED: sửa BE) |
| 7 | Danh sách Order + trạng thái | `GET /qr/orders` → `QrOrderStatus{Id, OrderCode, Status, PaymentStatus, ItemCount, FinalAmount, CreatedAtUtc, ReadyAtUtc, DeliveredAtUtc}` | PARTIAL | Enum `OrderStatus` của BE chưa đối chiếu với RECEIVED→PREPARING→READY→SERVED của Demo; BE có `ReadyAtUtc/DeliveredAtUtc` nhưng không có mốc PREPARING. Cần bảng map trạng thái |
| 8 | Bill một phiên | `GET /qr/session/bill` → `QrBillResponse{SessionId, TableCode, Status, Orders[], Total, Paid, Due, CheckoutLocked}` (đơn hủy được liệt kê nhưng không tính) | MAPPED | Khớp "một Bill/phiên", có `CheckoutLocked` (chỉ khi `SessionBilling:Enabled` + có `SessionCheckouts`) |
| 9 | ~~Yêu cầu thanh toán Cash/QR~~ — **UI mới không có yêu cầu thanh toán**: khách báo nhân viên tại quán, thu ngân thu tại quầy; endpoint `bill-request` có thể dùng sau nếu muốn nút "gọi nhân viên" | `POST /qr/session/bill-request {Method: "Cash"\|"Transfer"}` → báo quầy (`BillRequestedAtUtc/Method`), gọi lại chỉ đổi phương thức (idempotent) | PARTIAL | Cash khớp ("chờ thu ngân"). "Transfer" chỉ **báo nhân viên**, chưa phải QR tự phục vụ. **Không thấy endpoint hủy yêu cầu** ⇒ nút "Hủy yêu cầu" của Demo chưa có đối ứng (GAP) |
| 10 | ~~Thanh toán online của khách~~ — **đã bỏ khỏi phạm vi khách** (khách không tự thanh toán; chỉ gọi nhân viên, mục 9) | `POST /qr/session/payment-access` → JWT vai trò `Guest` ngắn hạn, chỉ đọc đơn của bàn, để gọi **Payments service** | BLOCKED | Plan: xác minh QR legacy (PayFirst theo Order) vs SessionBilling. Chưa đọc đủ Payments để chốt có tạo được QR theo **Bill phiên**. Nếu chỉ theo Order ⇒ ghi BLOCKED, không đổi chính sách |
| 11 | Xác nhận đã trả / đóng phiên | Staff: `POST /qr/sessions/{id}/close` (CounterRoles); `SessionClosed` qua SignalR với lý do (đã trả hết / staff / hết hạn); worker tự đóng phiên rảnh | PARTIAL | Rule Mobile "PAID không tự CLOSED" **chưa chắc khớp** BE (có đường "everything paid → closed"). Cần xác minh `TableSessions`/Reporting; xin quyết định chính sách |
| 12 | Realtime đơn/phiên | SignalR `/hubs/orders`: khách bàn nối bằng `?sessionToken=`; member bằng `?access_token=`; server gửi `OrderChanged{OrderId, Status, PaymentStatus, TableSessionId, Title, Message, AtUtc}` và `SessionClosed{SessionId, Reason}`; client không gửi gì | MAPPED | Khớp ý event stream Demo (dedup theo OrderId+Status+AtUtc, out-of-order). Cần thiết kế reconnect/resync (gọi lại `/qr/orders` + `/qr/session/bill`), foreground/background. Chưa có FCM/push |
| 13 | Đăng nhập Customer | `POST /identity/auth/login` (AllowAnonymous), `register` + `register/verify` + `register/resend` | PARTIAL | Chưa xác minh role `Customer` trả từ `login` cùng endpoint Staff hay riêng; token/refresh/lưu trữ cần review. **Không dùng `MainIdentity.isSupportedStaff`** |
| 14 | Giữ giỏ/phiên khi đăng nhập | Checkout liên kết Order với member nếu có Customer token **cùng tenant** (`user.IsInRole(Customer)`) và tích điểm | MAPPED | Có thể gửi cả `X-Table-Session` lẫn `Authorization` ở checkout; chưa có API "merge session vào tài khoản" — chỉ liên kết lúc tạo Order. Đơn đã tạo trước khi đăng nhập **không** tự gắn tài khoản (GAP, cần nói rõ trên UI) |
| 15 | Hồ sơ / điểm | `GET/PUT /customers/me`, `GET /customers/me/loyalty`, `GET/PUT /customers/me/preferences` (RequireAuthorization) | MAPPED | Demo có `tier/points/birthday/phone`; BE trường chưa đối chiếu (đặc biệt `birthday`, `tier`) |
| 16 | Voucher/ưu đãi cá nhân | `/me/vouchers`, `/me/redemptions`, `/vouchers/hunt`, `/vouchers/{claim}`; checkout nhận `PromotionCode` **chỉ khi là member** (`voucher.sign_in_required`) | PARTIAL | Demo chỉ hiển thị mã, thu ngân áp dụng; BE cho áp mã ngay lúc checkout. Voucher sinh nhật/eligibility/consent **chưa thấy** (BLOCKED, cần policy PII) |
| 17 | Thông báo | Customer: `GET /me/notifications`, `unread-count`, `read-all`, `{id}/read` — **chỉ role Customer** | PARTIAL | **Guest không có thông báo REST** ⇒ thông báo đơn của Guest phải sinh từ SignalR `OrderChanged`. Phạm vi "ưu đãi chung cho khách" chưa có API công khai (GAP) |
| 18 | Lịch sử đơn của khách | Hub member theo dõi mọi đơn của member; endpoint danh sách đơn của member **chưa tìm thấy** trong các file đã đọc | GAP (cần xác minh) | Cần đọc `OrderEndpoints` phía Customer trước khi chốt |
| 19 | Bản đồ nội thất | Chỉ có `GET /tables/floor-plan` (Staff, `FloorPlanResponse{Areas[tables]}`); **không có** facility/tọa độ/phiên bản/WC/Bar… | GAP/BLOCKED | Đúng như plan: chưa tạo API/schema/editor; cần contract layout+version+table mapping do Manager cung cấp |
| 20 | Gợi ý sản phẩm | Có `Ai` service (`/api/v1/ai/**`), contract gợi ý chưa xác minh | BLOCKED | Demo ghi rõ fixture, không gọi là AI thật. Cần eligibility/consent/PII trước khi nối |
| 21 | Quét QR bằng camera | `QrToken` là chuỗi tra qua `GET /public/qr/{token}` | BLOCKED (client) | Cần duyệt plugin camera + quyền Android/iOS + lifecycle; chưa thêm dependency (đúng gate mục 10 plan) |

## 3. Auth và ownership — tóm tắt

| Chủ thể | Cơ chế | Quyền | Ghi chú |
| --- | --- | --- | --- |
| Guest tại bàn | `X-Table-Session` từ `/qr/scan` | Giỏ, đặt món, xem Order/Bill của **đúng phiên**; yêu cầu thanh toán; xin `payment-access` | Mọi thao tác ghi phải `mustBeOpen`; PAID/khóa checkout ⇒ chặn gọi thêm (đã đúng phía Demo) |
| Customer | JWT role `Customer` (cùng tenant) | `/customers/me/**`, thông báo, voucher, hub member | Order tạo khi có token ⇒ gắn member + điểm |
| Guest-payment | JWT `Guest` ngắn hạn do `payment-access` | Chỉ đọc đơn của bàn, gọi Payments | Không phải Cashier; **không dùng** API thu tiền Staff |
| Staff/Cashier | JWT Staff | Hoàn toàn tách khỏi Guest/Customer | Không được dùng làm danh tính khách (đã giữ ở Mobile) |

## 4. Khoảng cách chính giữa Demo và Backend (cần quyết định trước khi tích hợp)

1. **Giỏ chung theo bàn (server) vs giỏ riêng thiết bị (Demo).** Ảnh hưởng UX nhiều người cùng bàn và toàn bộ test giỏ.
2. **Idempotency đặt món:** BE chỉ chống đôi bằng "lấy giỏ nguyên tử", không có key. Khôi phục UNKNOWN phải dựa `GET /qr/orders`. Nếu cần key tường minh ⇒ sửa BE (ngoài phạm vi, cần duyệt).
3. **Thanh toán Bill phiên bằng QR tự phục vụ:** chưa thấy; `Transfer` chỉ báo nhân viên. Cần xác minh Payments/SessionBilling (PayFirst theo Order hay theo Bill).
4. **Hủy yêu cầu thanh toán, "PAID không tự CLOSED":** chưa có/khác BE.
5. **Thông báo cho Guest, ưu đãi chung, lịch sử đơn, hồ sơ sinh nhật:** chưa có API tương ứng (GAP).
6. **Bản đồ trong nhà:** hoàn toàn chưa có contract.
7. **Nhánh/worktree BE có thẩm quyền** chưa chốt.

## 5. Thứ tự tích hợp đề xuất (chỉ đọc/ghi sau khi được duyệt)

1. Chốt nhánh BE có thẩm quyền và bảng map trạng thái Order/Payment.
2. Read-only trước: menu công khai, branches, `/qr/orders`, `/qr/session/bill` (cần session token hợp lệ — lấy bằng scan trên **môi trường thử riêng**, không phải DB đang dùng).
3. Customer: login + `/me`, `/me/loyalty`, `/me/vouchers`, thông báo (sau khi chốt token/lưu trữ).
4. SignalR `/hubs/orders` + resync.
5. Ghi dữ liệu (scan/cart/checkout/bill-request): chỉ sau khi duyệt giỏ chung, idempotency, thanh toán; viết adapter `MainCustomerRepository` thay `UnavailableCustomerRepository` — Main mode không bao giờ fallback sang Demo.
6. Camera QR, map, voucher sinh nhật, gợi ý: gate riêng theo mục 10 của plan.

## 6. Cần duyệt/quyết định

- Giỏ chung hay giỏ riêng; chấp nhận khôi phục theo `GET /qr/orders` hay yêu cầu BE thêm idempotency key.
- Chính sách PayFirst vs thanh toán Bill phiên, và "PAID không tự đóng phiên".
- Plugin camera/quyền; nơi lưu session/token an toàn và TTL.
- Contract bản đồ (Manager), voucher sinh nhật/PII, gợi ý AI.
- Môi trường thử riêng cho scan/ghi (không dùng DB vận hành).
