# T4 — Chuyển bàn, Kitchen recovery và Dashboard runtime parity (24/11/2026)

Làm theo kế hoạch bàn giao: đối chiếu source với runtime/flag, **không bật feature, không áp SQL, không đổi dữ liệu**. Trong lúc làm T4, Docker Desktop đã tắt (không kết nối được engine); mình không tự bật vì sẽ khởi động lại cả stack của người dùng. Vì vậy các kiểm tra **đọc database thật** là NOT RUN và được liệt kê thành lệnh chỉ đọc ở mục 4.

## 0. Kết quả đọc DB thật sau khi người dùng bật lại Docker (chỉ đọc, thay thế mục 3–4 bên dưới)

Người dùng duyệt bật Docker Desktop; 10 container chính tự chạy lại (Postgres, Redis healthy). Mọi truy vấn dưới đây là `SELECT`/catalog, không ghi gì.

| Mục | Kết quả |
| --- | --- |
| **Migration chuyển bàn / admission trong DB thật** | **Đã áp đủ.** Ordering: `KitchenAdmissionOutbox`, `OrderingCupFulfillmentFoundation`, `DurableTableTransfer`, `OrderingSessionCheckout`, `OrderingSessionManualDiscount`, `OrderingSafeOrderCancellation`. Kitchen: `KitchenAdmissionReceipts`, `KitchenCupServingFoundation`, `KitchenBaristaWorkflow`, `TableTransferRoutingVersion`, `KitchenSafeOrderCancellation`. Các ghi chú Backend cũ "chưa áp migration trên DB vận hành" **đã lỗi thời** |
| Bảng liên quan | Có đủ: Ordering `kitchen_admission_outbox`, `kitchen_admission_reconcile_state`, `table_transfer_operations`; Kitchen `order_admission_receipts`, `cup_tasks`, `cup_claims`, `cup_stickers`, `kitchen_print_jobs`, `barista_acceptances` |
| Số dòng | Chuyển bàn và admission **rỗng** (`kitchen_admission_outbox` 0, `reconcile_state` 0, `table_transfer_operations` 0, `order_admission_receipts` 0, `cup_tasks` 0, `cup_claims` 0): các tính năng này chưa từng chạy trên DB thật. Barista đang dùng: `cup_stickers` 20, `kitchen_print_jobs` 25, `barista_acceptances` 14 |
| **Quyền Ordering (`ordering_svc`)** | **Đủ, đúng thiết kế tối thiểu theo cột:** `kitchen_admission_outbox` SELECT/INSERT toàn bộ 18 cột + UPDATE 8 cột; `kitchen_admission_reconcile_state` UPDATE 7/8 cột; `table_transfer_operations` SELECT/INSERT 13 cột + UPDATE đúng 1 cột (khớp `04_grants.PROPOSAL.sql`: `UPDATE(synced_at_utc)`). Lưu ý: kiểm bằng `has_table_privilege` sẽ báo thiếu UPDATE vì quyền là theo cột; phải xem `column_privileges` |
| **Quyền Kitchen (`kitchen_svc`)** | **THIẾU**: `order_admission_receipts` **không có quyền nào**; `cup_claims` không có quyền; `cup_tasks` chỉ SELECT. `kitchen_tickets` đủ (28 cột SELECT/INSERT/UPDATE, gồm `table_transfer_version`, cột hold) |
| Quyền cần cho receiver Kitchen (suy từ code) | `KitchenAdmissionService`/`CupAdmissionWriter` chỉ đọc (`SingleOrDefault`) và thêm (`Add`) bản ghi receipt, không cập nhật: cần **`GRANT SELECT, INSERT ON kitchen.order_admission_receipts TO kitchen_svc`**. Gói đề xuất `proposals/kitchen-recovery` **không chứa lệnh GRANT**, nên đây là bước riêng cần SQL được duyệt |
| **Khóa máy `KitchenAdmission__MachineKey`** | **Để trống (độ dài 0)** ở cả `aicos-main-order` và `aicos-main-kitchen` (các khóa `SessionBilling` 43 ký tự và `OrderCancellation` 64 ký tự đã có). Receiver/dispatcher không xác thực được cho đến khi có khóa ≥ 32 ký tự giống nhau ở hai bên |
| Cờ runtime | Vẫn **OFF**: `TableTransfer__Enabled/DispatcherEnabled`, `KitchenAdmission__Capture/Dispatcher/Receiver/Reconciliation`, `CupServing__*`, `SplitBill__Enabled`, `Barista__Worker`; `MigrateOnStartup=false` |

**Kết luận T4 sau khi kiểm thật:** schema đã sẵn sàng, **chặn bật còn lại là (1) thiếu GRANT cho Kitchen trên `order_admission_receipts` và (2) khóa máy admission còn trống**. Chuyển cả phiên sang bàn trống thì Ordering đã đủ quyền; còn cờ `TableTransfer__*` đang tắt, và phần Kitchen (`table_transfer_version`) đã đủ quyền.

Gate cụ thể, duyệt riêng từng bước (mục 5 bên dưới vẫn đúng, trừ các bước "áp migration" đã xong):

1. Chuyển bàn: bật `TableTransfer__Enabled` rồi `TableTransfer__DispatcherEnabled` (tạo lại container Ordering + Kitchen với cùng image/mạng/cổng, đổi đúng cờ; dùng cách script có kiểm tương đương và rollback như đã làm cho Payments). Thử có kiểm soát trên bàn TEST.
2. Kitchen admission: (a) SQL `GRANT SELECT, INSERT ON kitchen.order_admission_receipts TO kitchen_svc` kèm backup/restore thử và đối chiếu quyền sau khi cấp, (b) sinh khóa máy ≥ 32 ký tự lưu ngoài Git (DPAPI), đặt cùng giá trị cho Ordering và Kitchen, (c) bật cờ theo thứ tự Receiver → Capture → Dispatcher → Reconciliation, mỗi bước có smoke chỉ đọc, (d) rollback = đặt cờ `false`, giữ guard.

## 0b. Đã thực hiện (người dùng duyệt kế hoạch): bật Kitchen admission và chuyển bàn

| Bước | Kết quả |
| --- | --- |
| Backup | `pg_dump -Fc` `aicos_ordering`, `aicos_kitchen`, `aicos_payment` ra `D:\ki9\sep490\backups\admission-transfer-20261124-104306\` (ngoài Git, header PGDMP hợp lệ) |
| GRANT | Một transaction có guard (đúng database, bảng tồn tại, chưa có quyền): `GRANT SELECT, INSERT ON kitchen.order_admission_receipts TO kitchen_svc`. Kiểm sau: SELECT=true INSERT=true UPDATE=false DELETE=false. **Hoàn tác:** `REVOKE SELECT, INSERT ON kitchen.order_admission_receipts FROM kitchen_svc;` |
| Khóa máy | Hai khóa 64 ký tự (`kitchen-admission`, `table-transfer`) sinh ngẫu nhiên, lưu mã hóa DPAPI (theo tài khoản Windows) tại `D:\ki9\sep490\secrets\*.key.dpapi`, ngoài mọi repo Git; không in ra, không đưa vào lệnh (chỉ truyền qua biến môi trường của tiến trình). Chuyển bàn cần thêm `TableTransfer__MachineKey` (kế hoạch ban đầu chưa nêu) |
| Tạo lại container (cùng image/mạng/alias/cổng/nhãn/user/restart; script kiểm "chỉ các biến khai báo khác nhau" trước khi start, có rollback tự động, không phải dùng) | **Kitchen:** `ReceiverEnabled=true`, `TableTransfer__Enabled=true` + hai khóa. **Payments:** `TableTransfer__Enabled=true` + khóa chuyển bàn (cờ dispatcher thu tiền đã bật từ trước vẫn giữ). **Ordering:** `Capture` + `Dispatcher` admission, `TableTransfer__Enabled` + `DispatcherEnabled`, hai khóa. Mỗi container ngừng khoảng 7 giây |
| Container cũ giữ lại (dừng) để quay lại | `aicos-main-kitchen-before-admission-transfer-f38de765`, `aicos-main-payment-before-table-transfer-ce0e7f06`, `aicos-main-order-before-admission-transfer-787b2b3b` (+ hai bản trung gian của Ordering) |
| Cờ cuối cùng | Ordering: Capture ON, Dispatcher ON, **Reconciliation OFF**, TableTransfer Enabled + Dispatcher ON. Kitchen: Receiver ON, TableTransfer Enabled ON. Payments: TableTransfer Enabled ON. `MigrateOnStartup=false` ở cả ba |

### Sự cố ngoài dự đoán: bật Reconciliation làm bộ quét chạm vào đơn cũ (đã rollback cờ này)

Trước khi bật mình đọc mã và kết luận sai là "bộ quét chỉ xử lý đơn đã có dòng trong hàng đợi nên đơn cũ sẽ không bị đụng". **Thực tế bộ quét tạo dòng admission cho cả 18 đơn cũ.**

- Kết quả sau lần quét: hàng đợi `kitchen_admission_outbox` có 18 dòng (trước: 0): **2 `ACKED`, 16 `NEEDS_REVIEW`** (`admission.invalid_or_conflicting`, Kitchen trả 409 vì phiếu cũ không khớp nội dung admission mới). 16 dòng đó đều là đơn cũ `Completed / Paid`. Kitchen có 2 biên nhận.
- **Dữ liệu vận hành đã đổi 1 chỗ:** phiếu của đơn `6cbd5103-f438-4a11-87bd-e8d1e6ab738d` chuyển từ `ReadyForPickup` sang `Completed`. Đơn này đã giao từ trước nên trạng thái mới đúng, nhưng đây là thay đổi dữ liệu thật do bật Reconciliation, không phải việc mình báo trước. Số phiếu vẫn 18, không có phiếu mới, không có `recovery_hold_reason`. Các phiếu còn lại (gồm 5 phiếu "đã giao nhưng còn ReadyForPickup" và 1 đơn hủy còn phiếu Pending) **không đổi**.
- Vòng lặp: bộ quét liên tục đặt 16 dòng `NEEDS_REVIEW` về chờ, Kitchen liên tục trả 409 (tổng số lần thử 44 → 58 trong ~30 giây, khoảng 37 cảnh báo mỗi phút ở Ordering và 37 dòng 409 ở Kitchen). Không hại dữ liệu nhưng ồn và không có trần.
- **Xử lý:** tạo lại Ordering với `KitchenAdmission__ReconciliationEnabled=false` (đúng bước rollback trong kế hoạch). Sau đó số lần thử đứng yên ở 74, 0 cảnh báo, 0 dòng 409. Không xóa hay sửa tay các dòng outbox (không làm giả bằng chứng giao).
- Còn lại: 16 dòng `NEEDS_REVIEW` cần quyết định xử lý (Manager resolve/chính sách ở T5/T6, đang BLOCKED). Muốn bật lại Reconciliation cần xử lý 16 dòng này trước, nếu không vòng lặp sẽ quay lại.

### Chưa kiểm (NOT RUN)

- ~~Một đơn **mới** đi trọn đường admission~~ → **PASS trên DB thật** (người dùng tạo đơn mang về 1 món, `ORD-20261124-6619D9`, 24/11 04:03 UTC):
  - Ordering: 1 dòng `kitchen_admission_outbox` mới, `origin=CAPTURE`, `ACKED`, 1 lần thử, không lỗi, trỏ đúng phiếu `a74a7105…`.
  - Kitchen: **đúng 1 phiếu** (`Pending`, không hold), 1 món khớp đơn (1 dòng, số lượng 1), chưa có tem (tem tạo khi Bar bắt đầu pha). Có **2 biên nhận `APPLIED`** (event khác nhau, cùng producer/consumer `ordering → kitchen-order-admission-v1`) cùng trỏ vào phiếu đó: nhiều khả năng một từ đường HTTP bền vững và một từ đường Redis cũ, đúng thiết kế "hai đường, một phiếu" đã có test cô lập; mình chưa phân biệt được event nào là đường nào.
  - Số liệu: đơn 18→19, phiếu 18→19, outbox 18→19, biên nhận 2→4. 16 dòng `NEEDS_REVIEW` cũ không đổi (tổng số lần thử 72, đứng yên). 0 cảnh báo ở Ordering và Kitchen, 0 hold.
  - Chưa xác nhận bằng mắt: phiếu hiện ở tab "Quầy Bar" trên điện thoại.
- ~~Chuyển cả phiên sang bàn trống qua giao thức mới~~ → **PASS trên DB thật**. Người dùng tạo đơn 1 món ở bàn **L01** (phiên mới `4abff652…`, đơn `ORD-20261124-9BBCC9`) rồi chuyển cả phiên sang bàn trống **S01** (04:08 UTC). Mình chọn cách này vì phiên duy nhất đang mở (S03) đã PAID, mà luật đã chốt không chuyển phiên đã thanh toán.
  - Ordering: `table_transfer_operations` có đúng 1 dòng (`version=1`, nguồn `L01`, đích `S01`, một đơn trong `order_ids_json`), đã đồng bộ (`synced_at_utc` 0,16 giây sau khi tạo). Phiên chuyển thành `S01`, đơn có `table_id` = bàn đích và `table_number=S01`; chỉ **1** phiên mở ở bàn đích, không có phiên trùng.
  - Kitchen: vẫn đúng **1** phiếu cho đơn đó, `Pending`, `table_number=S01`, `table_transfer_version=1`, không hold, không phiếu mới.
  - Admission của đơn: 2 biên nhận `APPLIED`, outbox `ACKED` 1 lần thử. 16 dòng `NEEDS_REVIEW` cũ không đổi (tổng lần thử 72).
  - Payments: không tạo Bill nào cho phiên chuyển; Bill `PAID` 32.000đ của S03 không bị đụng.
  - Đơn/phiếu/outbox 19→20, biên nhận 4→6; Ordering/Kitchen/Payments 0 cảnh báo.
  - Ghi chú: trạng thái bàn trong dịch vụ Table vẫn `Available` cho cả L01 và S01 (mọi bàn luôn `Available`, kể cả S03 đang có phiên), nên dịch vụ Table không theo dõi bàn có người; không liên quan chuyển bàn. Chưa xác nhận bằng mắt trên app (bàn S01 hiện đơn, L01 trống).
- Còn NOT RUN trên DB thật: Kitchen offline/mất ACK lúc chuyển, hai người chuyển cùng lúc, thêm món/thanh toán đúng lúc chuyển (mới có bằng chứng ở stack cô lập: operations 44 PASS / 2 BLOCKED).

## 1. Dashboard / Reporting / Cashier Shift — xong trong ngày

| Hạng mục | Trạng thái |
| --- | --- |
| Reporting chạy, Gateway tới được (401 thay vì 503) | **DONE**, người dùng duyệt bật, xem [T2 mục 8](CLAUDE_T2_DEVICE_ACCEPTANCE_20261124.md) |
| Chuyển 10 khoản thu chưa giao (536.000đ) sang Reporting | **DONE**: dispatcher Payments bật, outbox 0/12 chưa giao, `collection_facts` 12 dòng 794.000đ |
| Dashboard trên điện thoại | Thẻ "Khoản thu đã xác nhận" hiện (kỳ 24/11: 0đ). Kỳ 17–23/11 chưa kiểm trên máy |
| Cash precheck | Backend quyết định và kiểm lại khi thu; `CashActorFilter` đòi thu ngân đã đổi mật khẩu lần đầu (đã gây 403 ở smoke CI, đã sửa script) |
| QR vào két/ca | Không: QR báo cáo riêng theo chi nhánh, đúng quy tắc 8 của kế hoạch |

## 2. Source (đọc trong worktree tích hợp `be/payment-main-integration-20261119`, HEAD `ba68a28`)

**Migration có trong source:**

- Ordering: `20261106164220_KitchenAdmissionOutbox`, `20261106183340_OrderingCupFulfillmentFoundation`, `20261114164841_DurableTableTransfer`, `20261118143317_OrderingSessionManualDiscount`, `20261118161648_OrderingSafeOrderCancellation`.
- Kitchen: `20261106164227_KitchenAdmissionReceipts`, `20261106183333_KitchenCupServingFoundation`, `20261114164849_TableTransferRoutingVersion`, `20261118161652_KitchenSafeOrderCancellation`.

**Mặc định trong `appsettings.json` (đều tắt):** `KitchenAdmission` (Ordering: Capture/Dispatcher/Reconciliation = false; Kitchen: Receiver = false), `OrderCancellation`/`SessionDiscount` Enabled+Guard = false; `SessionBilling` Enabled = false, dispatcher = true.

**Test của source, chạy hôm nay (HTTP / EF InMemory, không Docker):**

`dotnet test tests/AICOS.Services.IntegrationTests --filter` các lớp `TableTransferAndSplitTests`, `KitchenAdmissionRecoveryTests`, `KitchenTests`, `CupServingPersistenceTests`, `MergeCupCompatibilityTests`: **38 PASS, 0 FAIL, 18 SKIP** (tổng 56). 18 SKIP là bộ `KitchenAdmissionRecoveryTests` cần PostgreSQL + Redis (opt-in, cần Docker), **không tính là đạt**. Không phải PostgreSQL E2E.

**Bằng chứng cô lập đã có từ trước (lịch sử, không phải lượt chạy mới):** Kitchen admission hạ tầng 18 PASS (PostgreSQL 16 + Redis 7 tạm, kill tiến trình, mất ACK, hai dispatcher, lease/fence); operations stack 44 PASS / 2 BLOCKED; CRUD stack 26 PASS / 1 BLOCKED. Không cộng các bộ này thành một kết quả mới.

## 3. Runtime — những gì đã biết (trước khi Docker tắt) và chưa biết

| Mục | Trạng thái |
| --- | --- |
| Cờ chuyển bàn/Kitchen admission/Cup trên container đang chạy | **OFF** (đọc env lúc đầu ngày: `TableTransfer`, `KitchenAdmission` Capture/Dispatcher/Receiver/Reconciliation, `CupServing`, `SplitBill`, `Barista Worker` đều false; `MigrateOnStartup=false`) |
| History migration chuyển bàn (`DurableTableTransfer`, `TableTransferRoutingVersion`) trong DB thật | Tài liệu 23/11 ghi **đã có** history; **chưa xác minh lại hôm nay** (Docker tắt) |
| History/bảng cho Kitchen admission (`KitchenAdmissionOutbox`, `KitchenAdmissionReceipts`) trong DB thật | **Chưa xác minh**. Tài liệu Backend nói chưa áp trên DB vận hành; Gate SQL 23/11 chỉ thêm 6 bảng cho hủy/giảm giá |
| ACL các bảng chuyển bàn/admission, machine key (`KitchenAdmission__MachineKey`) | **Chưa xác minh** |
| Chạy binary mới vào DB chưa expand schema | **Không làm**: cờ tắt capture/worker/receiver nhưng EF Kitchen vẫn map cột hold trong truy vấn ticket (cảnh báo trong tài liệu Backend) |

## 4. Lệnh chỉ đọc để hoàn tất kiểm tra khi Docker bật lại

```powershell
docker exec aicos-main-postgres psql -U aicos_admin -At -d aicos_ordering -c "SELECT migration_id FROM ordering.__ef_migrations_history ORDER BY 1 DESC LIMIT 15;"
docker exec aicos-main-postgres psql -U aicos_admin -At -d aicos_kitchen  -c "SELECT migration_id FROM kitchen.__ef_migrations_history ORDER BY 1 DESC LIMIT 15;"
docker exec aicos-main-postgres psql -U aicos_admin -At -d aicos_ordering -c "SELECT table_name FROM information_schema.tables WHERE table_schema='ordering' ORDER BY 1;"
docker exec aicos-main-postgres psql -U aicos_admin -At -d aicos_kitchen  -c "SELECT table_name FROM information_schema.tables WHERE table_schema='kitchen' ORDER BY 1;"
```

Kết quả cần đối chiếu với danh sách migration ở mục 2. Mọi thiếu hụt chuyển thành SQL/diff/backup/rollback theo mục 5, không tự tạo bảng.

## 5. Gate để bật từng thành phần (chưa làm, mỗi bước duyệt riêng)

**Chuyển cả phiên sang bàn trống (durable table transfer)**

1. Xác minh history `DurableTableTransfer` (Ordering) + `TableTransferRoutingVersion` (Kitchen) và quyền SELECT/INSERT/UPDATE của role dịch vụ lên bảng journal; nếu thiếu, xuất SQL từ `docs/migrations/table-transfer-split` + checksum, backup + restore thử, rollback từ chối khi bảng không rỗng.
2. Bật `TableTransfer__Enabled` rồi `TableTransfer__DispatcherEnabled` (tạo lại container với cùng image/mạng/cổng, đổi đúng cờ; dùng cách đã dùng hôm nay cho Payments: script kiểm tương đương cấu hình + rollback).
3. Kiểm thử trên stack cô lập trước (đã đạt: chuyển cả phiên sang bàn trống, Kitchen offline, replay/lost ACK, hai người chuyển, add/close/payment cùng lúc); sau đó thử có kiểm soát trên bàn TEST. Chuyển bàn không phải ghép phiên có khách.

**Kitchen admission recovery (outbox/receipt/reconciliation)**

1. Backup + restore thử; preflight chỉ đọc.
2. Hai migration EF (`KitchenAdmissionOutbox` ở Ordering, `KitchenAdmissionReceipts` ở Kitchen) trên đúng cluster/database, có checksum; rollback từ chối khi có dữ liệu.
3. GRANT tối thiểu cho role dịch vụ; machine key, TLS/mạng giữa Ordering và Kitchen.
4. Thứ tự bật cờ: Receiver (Kitchen) → Capture → Dispatcher → Reconciliation (Ordering), từng bước có smoke chỉ đọc, giữ `MigrateOnStartup=false`.
5. Không dùng khóa minh họa trong tài liệu; khóa riêng lưu ngoài Git.

**Cup/CupServing và Item Transfer V2** không thuộc T4: xem T5 và T6.

## 6. Blocker và NOT RUN

- **NOT RUN (Docker tắt):** xác minh history/bảng/ACL/machine key trong DB thật; test PostgreSQL/Redis của Kitchen admission (18 SKIP); chạy lại stack cô lập.
- **BLOCKED chờ duyệt:** mọi thao tác bật cờ hoặc áp SQL ở mục 5.
- **Chưa kiểm trên máy thật:** Dashboard kỳ có giao dịch (17–23/11).
- Không thay đổi code sản phẩm, schema, flag hay container trong phần T4 này.
