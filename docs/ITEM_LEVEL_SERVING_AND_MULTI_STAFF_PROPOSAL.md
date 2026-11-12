# Serving từng ly và Multi-Staff Claim — chờ duyệt

**Cập nhật sau phê duyệt có điều kiện:** nguyên tắc per-cup/Kitchen ownership/concurrency/no auto-release đã được duyệt. Đã làm foundation, chưa mở API/feature. Xem [Backend conditional approval review](../../AICOS-BE/docs/CUP_SERVING_CONDITIONAL_APPROVAL_REVIEW.md): schema rút gọn **4 Kitchen + 2 Ordering**, EF migrations/SQL chưa apply; TTL/Manager/session policy và public flow vẫn chờ. Phần dưới giữ lịch sử thiết kế, không coi là trạng thái code mới nhất.

Ngày: 2026-11-07. Lượt này **chỉ đọc source, phân tích và viết tài liệu**. Chưa code entity/API/controller/widget/migration mới, chưa kết nối hoặc thay đổi DB, chưa tạo fixture/tài khoản/JWT; không deploy/commit/push. Các thay đổi sản phẩm đang có trong working tree thuộc lượt trước và được giữ nguyên.

Thiết kế chi tiết duy nhất để review: [Backend Item-level Serving & Multi-Staff](../../AICOS-BE/docs/ITEM_LEVEL_SERVING_AND_MULTI_STAFF_DESIGN.md). Tài liệu có source evidence, state machine, schema/migrations dự kiến, API/DTO/RBAC, recovery, Mobile/Web impact, rủi ro, test matrix và thứ tự triển khai. Các API/tables bên dưới đều là **đề xuất, chưa tồn tại**.

## Quy trình đề nghị

`Barista hoàn thành từng ly → Staff giữ ly → Staff xác nhận đã nhận từ Bar → Staff giao khách`.

- Mỗi quantity có CupId riêng. Một dòng 3 bạc xỉu tạo 3 ly độc lập; A nhận ly 1, B nhận ly 2, ly 3 còn lại không bị đánh dấu Served. Không dùng product name, tên Staff hoặc vị trí item trong list làm identity.
- Đề xuất **CupV1**, thay phạm vi PerLineV1 của thiết kế cũ. Kitchen sở hữu prep + claim + serving trong cùng transaction, Ordering nhận projection phi tài chính có version/ACK. Thay đổi ownership này cần duyệt riêng.
- Serving `Waiting → Available → Reserved → Carrying → Served`, tách Preparation `Pending → Brewing → Ready`; hold/review chặn mutation nhưng task vẫn xem được. Hoàn tất phục vụ không có nghĩa Bill paid, Order legacy Completed hoặc session đã đóng.
- Một ly chỉ có một claim còn quyền; owner lấy từ JWT UserId. Claim dùng version/cycle/fence, unique index, operation ledger và audit transaction. Cashier/Manager nhận-giao, Barista/Manager pha chế; không tự thêm role Waiter.
- Đề nghị lease 120 giây, renew 30 giây. **Quá hạn không tự thả ly về hàng đợi**, vì người cầm có thể mất mạng trước POST pickup commit. Đưa Overdue/Review, giữ quyền tới khi Manager kiểm chứng vị trí ly.
- Manager resolve/reassign cần lý do, bằng chứng vật lý và fence mới. Ly Carrying không release như ly còn ở Bar; Served không quay lại Available. Mất ACK/retry cùng key không tạo effect thứ hai.

## Database và API

- Đề xuất 5 bảng Kitchen: cup_tasks, cup_claims, cup_operations, cup_audit, fulfillment_outbox; 2 bảng Ordering: order_fulfillment_projection, fulfillment_receipts.
- Thêm mode/correlation/version trên Order/ticket/item và CupId nullable liên kết tem; legacy default WholeOrder. Không FK xuyên service, không tạo lại unique index cũ, không tự backfill Served/claim của Order cũ.
- Đề xuất admission v2 có OrderItemId/mode; giữ payload/hash/receipt v1 nguyên trạng. Dual-reader và guards trên mọi replica phải có trước enable mode; Redis legacy không được tạo nhầm ticket WholeOrder cho CupV1.
- API mới trong Kitchen: list/detail cups, cập nhật preparation, claim/renew/release/pickup/serve, issue/Manager resolve, operation lookup. Ordering có GET fulfillment và machine-authenticated snapshot receiver; Kitchen có durable outbox/checkpoint/reconciliation.
- EF migrations additive sẽ được tạo **sau khi được duyệt code/schema**, review SQL/preflight/locking/ACL/rollback riêng trước apply. Chưa tạo file migration/SQL thực thi ở lượt này.

## Mobile cần thay đổi sau duyệt

- Thêm typed model/repository/controller Serving riêng; screen điều phối, widget tách nhỏ. Giữ style AICOS, Demo repository/state hiện tại và các màn Payment/Bill.
- Quầy Bar hiển thị/tác động theo CupId; màn Serving nhóm theo Order nhưng mở từng ly, options/note, người giữ, lease, trạng thái. Tổng đã giao lấy từ server, không cộng local.
- Các nút có nghĩa riêng “Giữ ly”, “Đã nhận từ Bar”, “Đã giao khách”; Manager có sheet overdue/reassign/physical evidence. Với CupV1, không để nút giao cả Order bỏ qua claim.
- Loading/empty/error/retry, chống double tap theo cup; 409 tải lại, 401 đăng nhập lại, capability thiếu fail closed. Offline hiển thị dữ liệu cũ/chưa xác nhận; không gửi mutation tự động lúc reconnect hoặc báo Served trước ACK.
- Dùng request key/intent cũ khi retry; replay trả operation result cùng cup snapshot hiện tại. Sau app kill, GET task/history để xác minh; lưu pending intent bền vững cần duyệt storage nhỏ tách tenant/user, không lưu token plaintext.
- Paging, bộ lọc việc của tôi/sẵn sàng/đang mang/cần kiểm tra/đã giao; không ẩn nhiệm vụ Carrying/Review chỉ vì ticket hold. Responsive 360/393/430px và chữ lớn. Tem preview liên kết CupId/cycle, không giả lập đã in.

## Rủi ro và điểm cần quyết định

1. Source hiện tự đóng phiên theo paid mà chưa kiểm tra Serving. Không sửa Payment/Bill ở task này; **DineIn production vẫn BLOCKED** tới khi policy đóng/giữ phiên được duyệt riêng. Không được giao ly phiên cũ cho khách mới sau khi bàn được tái sử dụng.
2. Transfer chưa có location version/recovery bền vững: đề nghị chặn transfer/switch-type khi CupV1 chưa Fulfilled, trừ khi duyệt thêm protocol. Merge, sửa/hủy quantity/options và refund chưa mở.
3. WholeOrder giữ nguyên, CupV1 opt-in; Web cũ không được bypass bằng whole-order deliver/remake/cancel hoặc event aggregate. Tác động các guard cho order opt-in phải có owner Web review; chưa có Web E2E.
4. Projection phục vụ không tự gọi Order.Deliver/CloseIfSettled hoặc sửa PaymentStatus/amount/Bill. Đồng bộ ngược legacy Order.Completed/Delivered cần đánh giá riêng, không coi đó là phần đã được duyệt.
5. PostgreSQL restart/replay giữ claim/cycle/Served; mất dữ liệu custody thì hold/restore/review, không dựng lại từ tổng số ly. Máy in/hardware ACK không được kiểm thử trong thiết kế.

## Kế hoạch triển khai và kiểm thử

1. Duyệt mô hình per-cup/ownership, TTL/quarantine, role/Manager policy và schema đề xuất.
2. Chốt DTO/identity/hash v2, tạo/review additive EF SQL và preflight; duyệt schema test cô lập riêng.
3. Storage/domain + admission v2/recovery + sticker correlation; commands/lease/audit/idempotency và guards.
4. Durable snapshot projection/reconciliation; Mobile/API integration, Web contract review, rồi mới cân nhắc rollout riêng.
5. Tests: 3 ly giống nhau; 2 Staff claim cùng/khác ly; serve/expiry/reassign/remake race; timeout trước/sau commit; app kill/offline; lost ACK; process/Redis restart; v1/v2 concurrent replay; hold; RBAC/tenant/branch; all-cups completion; state tài chính không đổi; session/location stale; legacy Web contract; Android widths/large font.

**Trạng thái nghiệm thu mới: NOT RUN / BLOCKED.** Không dùng các test PASS lượt trước làm bằng chứng Serving/Claim mới. Chỉ kiểm tra tài liệu/diff ở lượt này; không chạy business suite hay tạo môi trường/schema mới. Dừng chờ duyệt, chưa triển khai.
