# Hủy đơn an toàn trước khi Bar tiếp nhận

Runtime local mới nhất: **API hủy cả đơn đã bật, smoke chỉ đọc PASS**, guard Kitchen trước Ordering, key riêng DPAPI; không thử hủy đơn thật. [Biên bản runtime](TABLE_CRUD_LOCAL_RUNTIME.md). Checkpoint SQL bên dưới là lịch sử trước activation. Hủy từng ly/CupV1 vẫn chưa mở.

Checkpoint 23/11/2026: đã giữ POST key/body sau GET mất ACK, giữ operation ID sau ACK nhưng GET lỗi, dùng lại lệnh khi mở màn và kiểm tra actor/branch. Thoát có cảnh báo khi đang nhập hoặc chưa rõ kết quả. **Schema/ACL local đã áp dụng theo Gate SQL được duyệt; API vẫn chưa bật, ứng dụng vẫn dừng.** CRUD E2E cô lập 26 nhóm PASS/1 nhóm chính sách BLOCKED, gồm hủy đơn thật qua Gateway sau mất ACK. Xem [kết quả Gate SQL](TABLE_CRUD_LOCAL_SQL_GATE.md) và [tiến độ](TABLE_CRUD_COMPLETION.md).

Ngày cập nhật: 19/11/2026. Người dùng duyệt hủy cả đơn trước-Bar; chưa duyệt hủy riêng món/CupV1 hoặc override sau pha/giao.

## Mobile

Chi tiết bàn → ba chấm ở lượt gọi món → **Hủy / kiểm tra hủy đơn**. Dùng `MainOrderCancellationRepository` và `MainOrderCancellationScreen`, không gọi mutation Demo hay endpoint hủy legacy.

- GET điều kiện/fingerprint mới. Thu ngân/quản lý nhập lý do 5–250 ký tự và xác nhận trong hộp thoại trước POST.
- Nút mở quy trình xác minh; Backend/Kitchen quyết định có được hủy hay không.
- Giữ request key/body khi timeout; không suy ra thất bại hoặc thành công. Kiểm tra lại bằng cùng yêu cầu hoặc operation ID đã nhận.
- Mở lại màn tải operation từ Backend. Chỉ hiển thị hoàn tất khi `COMPLETED`, `active=false` và thời gian hoàn tất hợp lệ. `APPLIED` vẫn chờ Kitchen ACK.
- Chi tiết bàn/Barista cảnh báo hủy đang chờ; Bill pending chặn mở form thu tiền. Backend vẫn revalidate độc lập.
- 404/503 báo chưa khả dụng, không tự hủy tại Flutter. Demo Mode giữ nguyên; sửa/hủy riêng món vẫn có guard.

## API mới trong Backend

| Method | Path | Mục đích |
|---|---|---|
| GET | `/api/v1/orders/{orderId}/cancellation` | Scope, fingerprint, điều kiện và operation |
| POST | cùng path | `expectedSessionId`, `expectedFingerprint`, `reason`; header `Idempotency-Key` |
| POST | `.../cancellation/{operationId}/retry` | Tiếp tục operation cũ |

202 là đang chờ. 200 terminal **không mặc định là hủy thành công**: `REJECTED`/`ABORTED` khác `COMPLETED`. Không tạo/refund Payment. HTTP nội bộ reserve/commit/abort dùng machine key riêng, không JWT Mobile; không transaction/query bảng xuyên service.

## Phạm vi và blocker

Chỉ Dine-in/WholeOrder, phiên OPEN, chưa checkout/thu tiền, không voucher/promo. Kitchen kiểm tra chưa nhận/in/pha/remake/giao, không Recovery Hold/Cup task. CupV1, hủy riêng món, hoàn tiền và override cần duyệt riêng.

Hai migration additive và ACL cần duyệt trước khi bật runtime. Tác vụ này chỉ chạy schema trên PostgreSQL scratch; feature mặc định OFF, không apply database đang dùng, deploy/commit/push.

Hủy hết các lượt vẫn BLOCKED ở đóng phiên không thu tiền: không tạo Payment 0đ hoặc tự đóng để né điều kiện PAID. Cần chính sách riêng.

Flutter dùng MockClient, responsive 360/393/430px; Backend HTTP TestServer dùng Identity/JWT/Menu doubles; PostgreSQL scratch kiểm tra lock/race/receipt/SQL/ACL. Chưa phải Gateway + điện thoại E2E hoặc kiểm chứng Redis delivery. Kết quả cuối trong `IMPLEMENTATION_LOG.md`; Backend xem `docs/SAFE_ORDER_CANCELLATION_IMPLEMENTATION.md` và `docs/proposals/order-cancellation/README.md` ở worktree reviewed.

Kết quả: Flutter 424 PASS/9 SKIP (đúng cờ Demo), analyzer 0 issues; Backend solution 900 PASS/64 SKIP, focused 9 PASS sau guard heartbeat; PostgreSQL riêng 20 PASS. Các tập có chồng lặp, không cộng số PASS thành một E2E tổng hợp.
