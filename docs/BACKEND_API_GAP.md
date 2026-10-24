# Backend API Gap cho AICOS Staff Mobile

## Cập nhật đối chiếu source ngày 2026-10-24

Phần trạng thái cũ bên dưới được giữ làm lịch sử. Source Backend hiện đã có và
Mobile đã tích hợp Identity, Table Map, Catalog, tạo/đọc Ordering cùng Kitchen
Queue. Các gap đang chặn những luồng kế tiếp:

- **Mang về:** `CreateOrderRequest` chưa có `customerName`; response chưa có
  `pickupCode`; `GET /api/v1/orders/` bắt buộc `sessionId`, nên không thể tải
  lại danh sách order `TAKEAWAY` sau khi mở lại ứng dụng.
- **Liên kết Bar với bàn:** Kitchen Queue chưa trả `sessionId`/mã bàn. Mobile
  chỉ có thể ghi đúng loại phục vụ, không thể xác định bàn của order `DINE_IN`.
- **Món đã xong/phục vụ:** Kitchen Queue loại item `READY`; chưa có API danh
  sách món chờ nhận, claim và xác nhận đã phục vụ dành cho Staff.
- **Billing:** đã có `POST /api/v1/payments/bills` và
  `GET /api/v1/payments/bills/{billId}`, nhưng thiếu query bill theo
  `sessionId`/`orderId`, API in bill, ghi nhận thanh toán, xác nhận QR và đóng
  bill. Mobile chưa bật mutation Billing để tránh trạng thái không thể khôi phục.
- **QR order, hỗ trợ, thông báo và realtime:** chưa có endpoint/hub hoàn chỉnh
  cho Staff Mobile.

API Mode không dùng dữ liệu demo để lấp các gap trên.

Ngày đối chiếu source: 2026-10-22.

## Trạng thái đã xác minh

- Gateway YARP, JWT validation, health check, correlation ID và route theo service đã có.
- Mỗi .NET service chỉ map endpoint `_info`.
- Các service Identity, Menu, Table, Ordering, Payments và Kitchen chưa có entity, migration hoặc feature endpoint.
- Chưa có SignalR Hub cho Staff workflow.
- Toàn bộ màn hình Mobile hiện là **Mock Only**; chưa có API nghiệp vụ Ready to Integrate.

## Gap theo ưu tiên

| Feature | Capability/route cần chốt | Method | Auth | Status |
| --- | --- | --- | --- | --- |
| Login/refresh/me/logout | Identity auth endpoints | GET/POST | Public/Staff | Missing API |
| Areas/tables/detail | Table query endpoints | GET | Staff | Missing API |
| Menu/availability | Menu query endpoint | GET | Staff | Missing API |
| Dine-in/takeaway order | Ordering create endpoint | POST | Staff | Missing API |
| Order detail/change | Ordering query/mutation endpoints | GET/PATCH/POST | Staff | Missing API |
| Kitchen queue/status | Kitchen task endpoints | GET/PATCH | Staff/Bar | Missing API |
| Serving claim/complete | Atomic serving task commands | POST | Staff | Missing API |
| Issue/print bill | Payment/Billing commands | POST | Cashier | Missing API |
| Record payment/close | Payment and close commands | POST | Cashier | Missing API |
| Notifications | Staff query/read endpoints | GET/POST | Staff | Missing API |
| Realtime | Kitchen/table/payment notification hub | WebSocket | Staff | Missing API |

Tên route cuối cùng phải theo prefix Gateway và do Backend chốt. Bảng trên là capability Mobile cần, không phải tuyên bố endpoint đã tồn tại. Payload đề xuất chi tiết nằm tại [BACKEND_API_REQUIREMENTS.md](BACKEND_API_REQUIREMENTS.md).

## Quy tắc bắt buộc trước tích hợp

- Login trả token/expiry, staff, branch, active shift và permissions.
- Query/mutation phải scope tenant/branch từ token.
- Tạo order/payment dùng `Idempotency-Key`.
- Table session, order, bill và serving task cần version để trả `409 Conflict`.
- Backend tự tính giá, kiểm tra availability và state transition.
- Payment chỉ thành công sau xác nhận Backend/provider.
- Claim serving task phải atomic.
- Lỗi dùng RFC 7807, business code và correlation ID.
- Realtime chỉ bổ sung sau REST; reconnect phải query snapshot.

## Backend có thể làm trước

1. Identity login/refresh/me/logout.
2. Table/Menu read-only APIs.
3. Order create/detail với transaction, idempotency và optimistic concurrency.
4. Kitchen status/serving task APIs.
5. Bill/payment APIs.
6. Notification/realtime.

Mobile chỉ chuyển từ Mock Mode sang API Mode khi endpoint, DTO, enum, lỗi và quyền đã được Backend xác nhận.
