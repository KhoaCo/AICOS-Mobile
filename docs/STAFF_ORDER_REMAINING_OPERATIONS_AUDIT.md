# Remaining Staff Order Operations — 2026-11-07

**Cup foundation sau conditional approval:** [review thực tế](../../AICOS-BE/docs/CUP_SERVING_CONDITIONAL_APPROVAL_REVIEW.md). Core/state/EF storage/legacy guards **PARTIAL**, public Claim/Pickup/Serve/Multi-Staff PostgreSQL E2E và Dine-in rollout **BLOCKED/NOT RUN**. Migration mới chỉ sinh file, schema rút gọn 4+2. Các bảng GAP lịch sử bên dưới mô tả trước foundation, không phải feature đã bật.

**Serving/Claim design follow-up:** xem [đề xuất từng ly](ITEM_LEVEL_SERVING_AND_MULTI_STAFF_PROPOSAL.md), thay phạm vi PerLineV1 cũ bằng CupV1 được đề xuất. Chưa code/apply schema, trạng thái vẫn BLOCKED chờ duyệt. Ownership/timeout/Web/session policy được nêu rõ, không coi tài liệu là tính năng đã chạy.

Đối chiếu source Mobile và Backend main, tiếp tục các phần đã làm. Không thay đổi Payment/Bill, schema hoặc runtime vận hành. Bằng chứng test mới được ghi cuối tài liệu sau khi chạy, không coi kết quả lịch sử là lượt kiểm thử mới.

| Phần | Trạng thái đầu lượt | Source / GAP | Hướng xử lý |
| --- | --- | --- | --- |
| Login, branch, area, table, menu, cart | DONE theo bằng chứng trước | MainIdentityRepository, MainOperationsRepository, MainProductCatalogRepository | Giữ contract/UI/Demo; regression |
| Create/add-more | PARTIAL | expectedSessionId + idempotency có test; close/create chưa chung protocol | Không sửa close tài chính; giữ guard |
| Kitchen conditional status | DONE theo test trước | KitchenTicketWrites, KitchenTicketTransitions; 409/cycle | Giữ nguyên |
| Admission recovery | DONE ở isolated test; UNVERIFIED vận hành | 18 PG/Redis PASS lịch sử; flags OFF, chưa rollout | Không bật flags/migration/deploy |
| Tem ly | API_ONLY / BUG | cup_stickers, GET stickers có SaveChanges; chưa có printer job/audit; PrintedAtUtc thực chất là thời điểm tạo | Thêm preview chỉ đọc + Mobile; serialize GET legacy; ngăn durable admission phát legacy print event |
| Giao toàn Order | DONE theo test trước | OrderDeliveryEndpoints, DeliveredAtUtc/DeliveredBy, replay idempotent | Không gọi đây là claim/per-item |
| Serving từng món | BLOCKED | KitchenTicketItem thiếu OrderItemId/state; không có servedQuantity/task | Duyệt correlation + serving task/history trước |
| Multi-Staff Claim | DEMO_ONLY / BLOCKED | Không có persisted task/lease/claim; advisory lock chỉ là serialization | Không bật UI claim trong API mode |
| Xem Order/người gọi/thời điểm | DONE theo test trước | MainOrderActorRepository và MainOrderDetail | Giữ nguyên |
| Sửa/hủy sau submit | BLOCKED / API_ONLY | CancelOrder legacy thiếu Bar approval và bảo vệ served-unpaid; ảnh hưởng tài chính | Không bật sửa/hủy API mode; cần version, reason, approval/audit |
| Chuyển bàn | PARTIAL / BUG | TableTransferEndpoints locks bàn; KitchenTableTransferHandler chưa dùng chung khóa; Pub/Sub có thể mất | Thêm Kitchen shared lock, test; không tuyên bố durable transfer/history |
| Ghép bàn có khách | BLOCKED | Target occupied bị reject; thiếu membership/redirect, một Bill/phiên chưa chốt merge policy | Giữ disabled; duyệt schema/business riêng |
| Mobile loading/error/retry/409 | PARTIAL | MainStaffController, OperationalRefreshScope, capability guard; chưa có màn tem | Preview load/error/retry, responsive; mock không phải UI E2E thật |
| Máy in tem | UNVERIFIED / BLOCKED | Không có printer driver/job/receipt, không có hardware | Không thêm nút báo “in thành công”; cần duyệt printer integration và durable print audit |

## Ranh giới cần duyệt

Serving/Claim/sửa-hủy/merge: dùng thiết kế MVP, DTO, RBAC, migrations và nghiệm thu trong `SERVING_MULTI_STAFF_AND_RECOVERY_DESIGN.md`. Không tạo/chạy schema mới cho các phần này. Staff hiện tại trong Main hỗ trợ Cashier/BranchManager/BrandAdmin; không tự bổ sung role waiter chưa được Backend cấp.

Tem: dữ liệu options/size/đường/đá/topping/ghi chú hiện nằm trong `KitchenTicketItem.Note` → `CupSticker.Customizations`; giữ nguyên văn bản do Ordering tạo, không suy hoặc bịa options. Mỗi quantity tạo một tem, index 1..TotalCups; dữ liệu legacy thiếu/corrupt phải trả lỗi để review. Preview lấy vị trí bàn hiện tại từ ticket, không sửa snapshot tem cũ. Không đổi tên trường legacy hoặc SignalR event mà Web có thể đang dùng.

Recovery HTTP có thể là admission ban đầu hoặc reconciliation; không có bằng chứng máy in. Chỉ phát thông báo ticket cho durable admission, không phát `CupStickersPrinted`. Legacy Redis event giữ tương thích; Web handler tự in dựa vào ticket notification chưa kiểm tra được vì không có source Web trong lượt này.

## Rủi ro còn lại

- Transfer event sau commit vẫn best-effort; event đảo thứ tự có thể đặt lại bàn cũ. Shared lock chống lost update cùng transaction, không biến event thành versioned/durable. Cần outbox/version cho transfer trước khi cam kết phục hồi toàn bộ luồng.
- Started/Ready/Delivered chưa có outbox tổng quát. Admission recovery không tương đương recovery mọi sự kiện.
- Không áp migration recovery đã chuẩn bị vào DB thật; binary Kitchen mới cần cột hold đã duyệt trước rollout.
- TestServer + PostgreSQL/Redis thật vẫn dùng Identity/Menu/Table doubles; không coi là toàn stack UI/printer E2E.

## Kết quả sau triển khai

- **A PARTIAL:** đã có GET `/api/v1/kitchen/tickets/{id}/sticker-preview` và màn tem từng ly ở Quầy Bar, chỉ Barista/Manager. Loading/error/retry, 404/409 fail closed, không fallback GET legacy có thể ghi. Tem có mã đơn/bàn hoặc mang về, số ly và toàn văn options/ghi chú. Chưa có hardware printing/print audit/reprint.
- **E PARTIAL:** Kitchen transfer handler dùng cùng transaction lock với preparation/admission, không ghi đè trạng thái khi thao tác đồng thời; giữ snapshot tem cũ và hiển thị bàn từ Kitchen projection. Chưa có durable transfer/version/history; merge vẫn BLOCKED.
- **B/C/D:** không thay mutation đã đúng; Serving từng món/Claim/sửa-hủy sau submit vẫn BLOCKED theo thiết kế đã có. Menu ba chấm API mode không rơi về Demo. Các phần này cần phê duyệt schema/policy trước code phụ thuộc.
- **F/G:** full Flutter **155 PASS** (trước khi bổ sung 2 case role/409 cuối), file test tem cuối **7 PASS** gồm 360/393/430px; analyzer cuối **0 issues**; format 198 files sạch. Các số này có overlap, không cộng thành tổng E2E.
- Backend: **20 Kitchen HTTP/InMemory PASS**, **9 PostgreSQL/Redis operations PASS**, **18 PostgreSQL/Redis recovery PASS**, **15 BuildingBlocks PASS**. Regression rộng đầu **460 PASS/1 FAIL/11 SKIP**, PaymentConfig fail chạy riêng **PASS**, full rerun có TRX **461 PASS/0 FAIL/0 SKIP** khi exclude 11 CashPostgres cần runner riêng. Chưa rõ nguyên nhân fail ban đầu, không sửa Payment.
- PG/Redis chạy trên cluster tmpfs mới có guard; không đổi container cũ hoặc DB vận hành, chỉ cleanup tài nguyên tạm. Recovery kiểm tra thêm không phát legacy print event; baseline operations vẫn có characterization event loss khi durable flags OFF, không gọi reconnect là recovery toàn bộ.
- Chưa chạy hardware printer, Web/thiết bị UI E2E, runtime ACL hoặc rollout. Không tạo migration mới, không đổi Payment/Bill, database chính, flags, credentials; không deploy/commit/push.

Chi tiết files/API/trước-sau/test/rollback và approvals MVP: `AICOS-BE/docs/STAFF_ORDER_REMAINING_OPERATIONS_RESULT.md`. Thứ tự cần duyệt tiếp: schema phục vụ từng line + claim hoặc printer job/audit, sau đó submitted change workflow và transfer/general event durability; merge cần chốt session/Bill policy riêng.
