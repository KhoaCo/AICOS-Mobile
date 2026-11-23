# CRUD Chi tiết bàn — triển khai và điều kiện mở dùng thật

Ngày: 23/11/2026. Tiếp tục source đã hoàn thành, không viết lại API hay Demo.

## Cập nhật 24/11/2026 — Mobile độc lập

Đã sửa cảnh báo giữ lý do hủy sau GET lỗi và phân biệt 503 có error code với tính năng chưa bật. 10 widget tests mới PASS; full **762 PASS / 10 SKIP / 0 FAIL**, analyzer 0. Không cần đổi layout sau kiểm tra chữ 200% + bàn phím ở 360/393/430px. Docker hiện tắt; người dùng chọn tạm hoãn kiểm tra runtime/điện thoại. Xem [báo cáo UX](TABLE_CRUD_MOBILE_UX_VALIDATION.md); checkpoint runtime dưới đây ghi ngày 23/11.

## Checkpoint hiện tại — runtime local đã bật

Người dùng đã duyệt gate tiếp theo: Ordering/Kitchen/Payments chạy image mới, hủy cả đơn an toàn và giảm giá được bật; **13 nhóm smoke chỉ đọc PASS**. DB credentials/JWT giữ nguyên, không thêm SQL hoặc thử mutation trên đơn thật. 31 bảng Ordering/Kitchen khớp snapshot xuyên startup; chưa kiểm thử trên điện thoại vì ADB không có thiết bị. Xem [kết quả runtime](TABLE_CRUD_LOCAL_RUNTIME.md). Checkpoint SQL bên dưới được giữ như biên bản trước activation; các chính sách CRUD BLOCKED chưa được mở.

## Checkpoint trước runtime — sau phê duyệt Gate SQL local

**8/8 stage SQL/GRANT PASS**, chỉ trên Docker local cluster `7703616372368646182`. Schema/ACL cho hủy cả đơn an toàn và giảm giá đã đủ: thêm 6 bảng rỗng/79 cột, giữ nguyên 208 dòng nghiệp vụ. **API vẫn chưa bật; 14 container ứng dụng/Redis vẫn dừng.** Xem [biên bản Gate SQL](TABLE_CRUD_LOCAL_SQL_GATE.md) cho thứ tự file, backup/restore và giới hạn.

CRUD Gateway E2E mới: **26 nhóm PASS / 1 nhóm chính sách BLOCKED**, có Flutter real HTTP qua Gateway. Flutter full mới **752 PASS / 10 SKIP**, analyzer 0; Backend focused **51 PASS**, exact cancellation SQL PostgreSQL **1 PASS**. Test live thêm mới: `test/table_crud_live_stack_test.dart`. Đã sửa SELECT journal chuyển bàn còn thiếu trong grant Backend; không đổi EF migration. Những số liệu/bảng schema ở các mục lịch sử bên dưới là trạng thái trước gate, không phải tình trạng hiện tại.

## Đã sửa trong lượt này

- **Hủy đơn:** GET sau mất ACK không còn tự xóa key/body POST chưa xác minh. Khi đã nhận operation ID nhưng GET tiếp theo lỗi, vẫn có thể tiếp tục đúng operation; không tạo yêu cầu hủy mới. Từ chối operation khác, version lùi hoặc trạng thái terminal bị đổi ngược.
- **Mở lại màn:** `MainOperationsRepository` giữ repository của lệnh hủy/giảm giá chưa rõ kết quả theo tenant, nhân viên, chi nhánh, phiên và đơn. Hai đường vào giảm giá từ Chi tiết bàn/Hóa đơn dùng chung yêu cầu cũ. Không dùng lại lệnh của người khác.
- **Quyền:** hủy/giảm giá kiểm tra chi nhánh được gán, vai trò thu ngân/quản lý và yêu cầu đổi mật khẩu trước khi gửi. Backend vẫn xác minh tài khoản thật, RBAC, phiên, version và điều kiện Bar độc lập.
- **Thoát/tải lại:** dùng `CrudOperationPopScope` chung. Cảnh báo trước khi bỏ nội dung chưa gửi hoặc đóng màn có lệnh chưa rõ kết quả. Giảm giá cần xác nhận bỏ nội dung trước khi tải lại, sau đó dựng lại form từ Backend. Đóng màn không hủy tác vụ Backend.
- Giữ theme, Demo Mode và các quy tắc một phiên/một Bill. Không xóa vật lý đơn/món, không sửa giá Menu hoặc tự xác nhận thanh toán.

Yêu cầu được giữ trong bộ nhớ của phiên ứng dụng, không phải journal trên disk. Sau khi app bị kill phải GET lại trạng thái Backend; không tuyên bố đã khôi phục key chưa nhận ACK từ disk.

## Trạng thái từng thao tác

| Thao tác | Source hiện tại | Điều kiện còn lại |
| --- | --- | --- |
| Tạo đơn và sửa giỏ trước gửi | Giữ luồng hiện có | Không mở lại đơn PAID để thêm món |
| Xem phiên/đơn/lịch sử | API thật hiện có | Phụ thuộc quyền/khả năng Backend đang chạy |
| Chuyển cả phiên sang bàn trống | Có API, journal, retry và khôi phục | Cần runtime hỗ trợ durable transfer; không phải ghép hai phiên |
| Tạo/sửa/gộp/xóa nhóm phân bổ nháp | Có API thật, version/fingerprint và bảo vệ mất ACK | Không thu tiền từng nhóm; không tạo thêm Bill gốc |
| Hủy cả đơn trước Bar | BE + Mobile có source và test | Chỉ Staff Dine-in/WholeOrder, chưa nhận/pha/in/Claim, không promo/voucher; cần schema/ACL/runtime riêng |
| Nhập/gỡ giảm giá % hoặc VND | BE + Mobile có source và test | Chỉ trước thanh toán; cần audit schema, quyền và runtime riêng |
| Sửa/hủy từng ly sau submit hoặc CupV1 | **BLOCKED** | Chưa có contract reserve/compensate theo CupId đã được duyệt |
| Ghép hai phiên có khách | **BLOCKED** | Cần chốt Session/Bill/custody ownership và thiết kế migration/API |
| Thu tiền từng nhóm tách | **BLOCKED** | Cần duyệt phân bổ discount/thuế/phí/payment/pending QR; không dùng API nháp để thu tiền |
| Đóng phiên sau hủy hết đơn, không còn nghĩa vụ thu | **BLOCKED** | Cần chính sách đóng không thu tiền riêng; không tạo Payment 0đ hoặc giả PAID |

## Lịch sử trước Gate SQL: database local chỉ đọc

Đích đã xác minh: Docker `aicos-main-postgres`, cluster **7703616372368646182**. Backend `main` hiện dùng các database service riêng; không áp dụng mô hình `aicos_db.public` cũ vào đây.

| Kiểm tra | Kết quả |
| --- | --- |
| Ordering `DurableTableTransfer` | Có history `20261114164841_DurableTableTransfer` |
| Kitchen routing | Có history `20261114164849_TableTransferRoutingVersion` |
| `ordering.session_discount_events` | Chưa có |
| `ordering.order_cancellation_operations` | Chưa có |
| `kitchen.order_cancellation_receipts` | Chưa có |
| Apriori baseline `20261113093202_OrderBasketsAssociationRules` | Chưa có history; phải review riêng trước migration cancellation của branch đã merge main |
| Preflight giảm giá Ordering | **PASS**, READ ONLY |
| Preflight hủy đơn Ordering | **BLOCKED**, exit 3 vì thiếu baseline manual-discount; Apriori cũng chưa có history |
| Preflight hủy đơn Kitchen | **PASS**, READ ONLY |
| MigrateOnStartup Ordering/Kitchen/Payments | `false` |

Không chạy CREATE/ALTER/GRANT hoặc API ghi dữ liệu lên stack này. Không thay container, credentials, QR, Payment Ledger hoặc feature flags.

## Kế hoạch trước Gate SQL — các bước SQL đã hoàn tất, runtime chưa duyệt

Kế hoạch gốc được giữ để truy vết. Các bước backup/restore/schema/GRANT đã hoàn tất theo gate tám file ở checkpoint mới nhất; riêng image/activation và thao tác nghiệp vụ thật vẫn chưa được duyệt:

1. Review baseline Apriori còn thiếu và scope migration độc lập. Không bỏ qua preflight hoặc tự chạy mọi migration pending.
2. Duyệt dừng business writers, backup nhất quán Ordering/Kitchen và restore-drill vào bản sao. Đối chiếu checksum, schema/history và quyền thực tế.
3. Duyệt riêng các SQL sau, đúng database/cluster, dừng khi lỗi và không tự rollback:
   - `docs/proposals/session-discount/01_expand.PROPOSAL.sql` trên Ordering.
   - `docs/proposals/session-discount/02_grants.PROPOSAL.sql` trên Ordering.
   - `docs/proposals/order-cancellation/01_ordering_expand.PROPOSAL.sql` trên Ordering, sau khi toàn bộ prerequisite PASS.
   - `docs/proposals/order-cancellation/02_kitchen_expand.PROPOSAL.sql` trên Kitchen.
   - `docs/proposals/order-cancellation/03_ordering_grants.PROPOSAL.sql` trên Ordering.
   - `docs/proposals/order-cancellation/04_kitchen_grants.PROPOSAL.sql` trên Kitchen.
4. Xác minh cột/FK/index/CHECK/history/ACL, không để service sở hữu bảng audit hoặc thừa quyền xóa. Không tạo lại role/password.
5. Duyệt riêng image phù hợp, machine key riêng ngoài Git và bật guard trước capture/dispatcher. Giữ `MigrateOnStartup=false`. Không bật tự động từ Mobile.
6. Kiểm thử dữ liệu tổng hợp trên stack cô lập trước; kiểm tra điện thoại/Web FE riêng. Không dùng tiền hoặc đơn thật để thử mutation.

Ba EF migrations không được sửa trong lượt này: `OrderingSessionManualDiscount`, `OrderingSafeOrderCancellation`, `KitchenSafeOrderCancellation`. **19 entries SQL/EF checksum** của hai proposal hủy/giảm giá khớp canonical UTF-8/LF.

## Kiểm thử checkpoint trước Gate SQL

- Flutter full: **752 PASS, 9 SKIP, 0 FAIL**, analyzer **0 issues**. Có 10 test mới về lost ACK, đọc lỗi sau ACK, sai operation/trạng thái, mở lại, đổi người thao tác, sai chi nhánh và xác nhận bỏ nội dung. MockClient/widget tests, không phải điện thoại/HTTP Gateway E2E.
- Backend regression bốn project: **1.030 PASS, 69 SKIP, 0 FAIL** (Integration 755/69, Identity 210, BuildingBlocks 15, Smoke InMemory 50). Lần `--no-restore` đầu bị NETSDK1004 ở ba project; đã restore và chạy đủ ba project, không tính lượt lỗi ban đầu là thành công.
- PostgreSQL thật cô lập: **25 PASS, 0 SKIP, 0 FAIL**, runner `Test-SessionBillingPostgres.ps1 -Run`, cluster **7711065178352738339**, `aicos_billflow_test`, random loopback port 58879, tmpfs/network riêng, credentials test. Bao gồm discount 6, cancellation 6, migration/ACL/repeat/rollback 1 và 12 case billing/projection/QR regression. Identity/JWT/transport trong HTTP TestServer là doubles; không phải full stack. Runner đã xóa đúng container/network scratch của lượt chạy.
- Gateway E2E `node scripts/tests/session-billing-stack.mjs --operations`: **44 nhóm PASS, 2 BLOCKED**, exit 0. Cluster test **7711069510606344233**, PostgreSQL/Redis/Identity/Gateway và service roles riêng; có Flutter real-HTTP repository/Bill-screen test, không phải thao tác trên điện thoại thật. Chuyển bàn khi Kitchen offline, lost ACK/restart, lịch sử/RBAC, hai Staff cùng chuyển (một thắng/một 409), tạo/gộp nhóm nháp/retry và guard xóa phân bổ đều PASS. Không thu tiền theo nhóm.
- Hai mục BLOCKED trong runner: chính sách gross/net sales/refund/Manager allocation, và Item Transfer/Cup routing/group-payment policy. Không dùng 44 nhóm PASS để tuyên bố các mục đó hoàn thành. QR chỉ Mock; không xác minh ngân hàng thật. Các lần guard FAIL trước đó được giữ là lỗi đã sửa, không cộng vào PASS.
- Runner xác nhận **mọi container có trước giữ nguyên ID/image/thời điểm khởi động/trạng thái/số restart**; đã xóa đúng container/network test. Backend evidence: `docs/TABLE_TRANSFER_SPLIT_E2E_EVIDENCE.json`.

## Sửa test harness Backend

Worktree tích hợp: `%TEMP%/aicos-payment-main-integration-20261119`, branch `be/payment-main-integration-20261119`.

- Chuẩn hóa LF và sửa manifest `docs/migrations/table-transfer-split/SHA256SUMS.txt`, thêm hai rule `.gitattributes`. Đã xác minh cả **8 SQL có nội dung canonical giống chính xác HEAD** trước khi viết; không đổi DDL, không sửa EF migration. Lưu đối chiếu hash cũ/mới trong bằng chứng báo cáo BE.
- `tests/AICOS.Billing.StackTools/Program.cs`: baseline Ordering offline của runner phải bao gồm Apriori đứng trước SessionCheckout; `post.sql` bắt đầu sau Checkout sẽ không thể bổ sung migration có ID cũ hơn. Giữ kiểm tra schema theo EF, không bỏ assertion để làm test xanh.
- Các thay đổi payOS có trước giữ nguyên, không commit/push hoặc merge PR #50.

## File Mobile chính

- `lib/repositories/main_operations_repository.dart`: giữ lệnh chưa xác minh theo đúng scope.
- `lib/repositories/main_order_cancellation_repository.dart`, `main_session_discount_repository.dart`: retry, receipt và quyền.
- `lib/screens/main_order_cancellation_screen.dart`, `main_session_discount_screen.dart`: xác nhận bỏ nội dung và đường phục hồi.
- `lib/widgets/common/crud_operation_pop_scope.dart`, `lib/widgets/billing/session_discount_form.dart`: UI dùng chung và trạng thái form.
- `main_table_detail_screen.dart`, `session_bill_detail_screen.dart`, `main_table_action_handler.dart`: dùng cùng repository khi mở lại.
- `test/table_crud_command_recovery_test.dart`.

Chưa đủ điều kiện gọi toàn bộ CRUD production-ready. Các phần cần schema, tiền nhóm hoặc quyền sở hữu sau ghép vẫn được khóa và phải duyệt riêng.
