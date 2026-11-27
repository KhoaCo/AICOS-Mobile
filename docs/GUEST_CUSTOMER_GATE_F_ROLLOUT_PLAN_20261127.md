# Gate F — kế hoạch đưa Gate C vào `aicos-main` (27/11/2026)

**Trạng thái: Phase 0 (chuẩn bị) ĐÃ XONG (27/11/2026, được duyệt). Chưa chạm `aicos-main`, DB hay container nào đang chạy. Cần duyệt từng Phase từ Phase 1.**

## 0. Kết quả Phase 0

| Việc | Kết quả |
| --- | --- |
| Đối chiếu image đang chạy với `c20a77e` | Build sạch `c20a77e` bằng đúng `docker/Dockerfile.dotnet`, rồi so `AICOS.Ordering.Api.dll` với image `linecancel2-20261124-b50a6a79`: cùng 1.225.216 byte, **chỉ khác 70 byte** nằm ở dấu thời gian PE, MVID và thư mục debug → **mã giống hệt**; cả ba assembly `AICOS.*.dll` đều cùng kích thước. Kết luận: image đang chạy được build từ `c20a77e` |
| Test đầy đủ nền `c20a77e` + Gate C | `dotnet test` toàn bộ: **820 PASS / 69 SKIP / 0 FAIL** |
| Image Gate F | Đã build: **`aicos-main/order:guestqr-20261127-c20a77e-pe0fcc58`** (344 MB; hậu tố là 7 ký tự đầu SHA256 của patch Gate C). Có `OrderingGuestBillLater` và `QrCheckoutIdempotency`, có `OrderingLineCancellation`, **không** có `UnitSessionTransferV2`. Chưa chạy container nào từ image này |
| Công cụ triển khai | `scripts/Deploy-LocalGuestQr.mjs` (theo mẫu `Enable-LocalBillCash.mjs`): các phase `plan/backup/migrate/deploy/enable/disable/rollback`; `plan` chỉ đọc và đã chạy thử trên `aicos-main` (đúng với số liệu mục 1). Copy ở thư mục ghi chú phiên và trong worktree `C:UsersASUSAppDataLocalTempaicos-gatef-check-20261127`. **Thay cho overlay compose**: Compose project của `aicos-main` đang trỏ vào thư mục tạm (`aicos-dashboard-sync-…`) có thể bị dọn, nên script nhân bản cấu hình từ container hiện tại qua Docker API như các script cục bộ trước |
| Nhánh publish | **Chưa tạo** (Claude không commit): Codex tạo `be/guest-qr-gate-f-20261127` từ `c20a77e`, cherry-pick `c502939`, `9e11f90`, rồi thêm `scripts/Deploy-LocalGuestQr.mjs`. Image đã build từ cùng nội dung nên không cần build lại sau khi commit; chỉ cần gắn thêm tag theo hash commit nếu muốn (`docker tag`) |

Điều kiện qua Phase 0 đều đạt. Phase 4 trở đi vẫn chờ bạn duyệt từng bước.

### Kết quả Phase 3 — thay image Ordering, cờ tắt (27/11/2026, đã duyệt)

`node scripts/Deploy-LocalGuestQr.mjs --phase deploy --approved-local-guest-qr --image aicos-main/order:guestqr-20261127-c20a77e-pe0fcc58` → **PASS**. `aicos-main-order` chạy image Gate F, cấu hình và biến môi trường giữ nguyên (script kiểm từng biến), `QrOrdering__GuestBillLater=false`, `MigrateOnStartup=false`, 0 lần khởi động lại. Container cũ được **giữ lại, đang dừng** là `aicos-main-order-before-guestqr-cbbcfc77` (đường lùi cấp 2; **chưa xóa**). Smoke tự động: `/health/ready` 200; Gateway `orders|payments|kitchen|tables|identity|menu/_info` đều 200; `GET /api/v1/orders/qr/capabilities` → 200 `{idempotentCheckout:true, cartVersion:true, orderByKey:true, cartUpsert:true, guestBillLater:false}` (app khách đặt món vẫn "chưa khả dụng", đúng); các container khác không bị restart (Up 39 phút); log Ordering sau khởi động không có lỗi (chỉ dòng "Subscribed to …PaymentFailedEvent"); 35 đơn/19 phiên giữ nguyên. Gián đoạn Ordering: vài giây.

### Kết quả Phase 5 — bật cờ (27/11/2026, đã duyệt)

`node scripts/Deploy-LocalGuestQr.mjs --phase enable --approved-local-guest-qr` → **PASS**: `QrOrdering__GuestBillLater=true`, `GET /api/v1/orders/qr/capabilities` → `guestBillLater:true`; Ordering chạy lại (0 restart), Gateway `orders|payments|kitchen|tables/_info` 200, log không lỗi, 35 đơn/19 phiên giữ nguyên. Container tiền nhiệm chỉ khác cờ đã bị xóa; `aicos-main-order-before-guestqr-cbbcfc77` (image trước Gate F) vẫn giữ để lùi. Tắt lại: `--phase disable`. **Đơn khách đầu tiên trên `aicos-main` (27/11/2026 22:17, điện thoại OPPO, bản khách có camera, bàn S04 Hồ Con Rùa — bàn có sẵn đang trống, không tạo được bàn thử vì không có tài khoản chủ quán; mã QR lấy từ DB bằng lệnh chỉ đọc):** quét QR → vào Menu → đặt 1 món 29.000đ. Kiểm DB (chỉ đọc): đơn `ORD-20261127-03DACF` trạng thái `Pending`, `guest_bill_later=true`, **không có `cashier_id`**; phiếu bếp mới nhất `Pending` với `pay_first=false` (Bar thấy được ngay, đúng thiết kế B1-a); tổng 36 đơn/20 phiên (+1/+1). Điện thoại hiện đúng bàn S04 · Tầng trệt · Hồ Con Rùa, đơn "Đã nhận đơn" 29.000đ và chip "Trạng thái đơn tự cập nhật". Log Ordering không lỗi. **Còn lại (bạn làm tay, tôi không có tài khoản):** pha chế nhận/hoàn thành phiếu → xem điện thoại tự đổi; thu ngân thu tiền mặt Bill phiên và **đóng phiên S04** (phiên đang mở trên bàn thật).

**Vòng đời đơn khách trên `aicos-main` (kiểm DB chỉ đọc, 27/11/2026 ~22:35, sau khi người dùng thử tay):** phiếu bếp `Completed`; đơn `ORD-20261127-03DACF` → `Completed` + `Paid` (`guest_bill_later=true`, vẫn không có `cashier_id`); bill phiên → `PAID` (đã được Ordering ghi nhận `ordering_acknowledged=true`); thanh toán: lần QR PayOS 29.000đ → `FAILED` (đã hủy), rồi **tiền mặt 29.000đ → `SUCCEEDED`** (22:33:19). Không có lỗi trong log Ordering. **Phiên bàn S04 (`34b99213…`) CHƯA đóng** (`closed_at_utc` rỗng; còn 9 phiên mở trong tổng 20) nên bàn S04 vẫn "Có khách" trên sơ đồ cho tới khi thu ngân bấm Đóng phiên.

**Phase 4 còn lại (bạn làm tay):** trên app thu ngân/pha chế nối `aicos-main`: thu ngân tạo đơn và thu tiền, pha chế nhận và hoàn thành phiếu, hủy dòng, xem sơ đồ bàn — kết quả phải giống trước. Có hồi quy → `--phase rollback`.

### Kết quả Phase 2 — migration (27/11/2026, đã duyệt)

`node scripts/Deploy-LocalGuestQr.mjs --phase migrate --approved-local-guest-qr` → **PASS**: cột `ordering.orders.guest_bill_later boolean NOT NULL DEFAULT false` đã có; lịch sử có `20261125135904_OrderingGuestBillLater` (đứng trên `…LineCancellation`); **0/35 đơn có cờ true**; role `ordering_svc` có SELECT/INSERT/UPDATE trên cột mới. Sau đó, với **image cũ vẫn đang chạy** (không đổi container): Ordering `/health/ready` 200, Gateway `orders/_info`, `payments/_info`, `kitchen/_info` đều 200, log Ordering 5 phút gần nhất không có lỗi/exception, 35 đơn/19 phiên giữ nguyên. **Chưa tự thử tạo đơn thật bằng image cũ** (cần tài khoản thu ngân thật); lý do an toàn: mô hình EF cũ không biết cột nên không đọc/ghi nó, cột có giá trị mặc định. Bạn nên bấm thử tạo một đơn bình thường trên app thu ngân để xác nhận trước khi sang Phase 3.

### Kết quả Phase 1 — backup (27/11/2026, đã duyệt)

`node scripts/Deploy-LocalGuestQr.mjs --phase backup --approved-local-guest-qr` → **PASS**. Dump `pg_dump -Fc` của `aicos_ordering` (96.991 byte, SHA256 bắt đầu `a0dd900eee9d875a`, header `PGDMP`) nằm ở `%LOCALAPPDATA%\AICOS\private-backups\guestqr-20261127T145251Z-b5088e20\` (kèm `manifest.json`), ACL chỉ user hiện tại + SYSTEM, ngoài Git. Restore thử sang PostgreSQL tạm trong RAM: **18 bảng khớp số dòng**; container tạm đã bị xóa. Kiểm lại bằng `--phase plan` sau đó: `aicos-main-order` không đổi (cùng image, 35 đơn/19 phiên, chưa có cột, migration cuối vẫn `…LineCancellation`). Không dừng dịch vụ nào.

Mục tiêu: khách quét QR bàn, dùng giỏ chung và đặt món (R2–R4) ngay trên Backend dev thường (`aicos-main`, cổng 8081), thay vì chỉ trên stack cô lập. Thay đổi Backend nhỏ và cộng thêm: một cột `ordering.orders.guest_bill_later boolean NOT NULL DEFAULT false`, các endpoint QR mới, và một công tắc `QrOrdering:GuestBillLater` mặc định **tắt**.

## 1. Hiện trạng đã kiểm (chỉ đọc, 27/11/2026)

| Mục | Kết quả |
| --- | --- |
| Image Ordering đang chạy | `aicos-main/order:linecancel2-20261124-b50a6a79` (nhãn revision `396b7e8` + phần hủy dòng), tạo 24/11 |
| Lịch sử migration DB `aicos_ordering` | mới nhất đã áp: `20261124140123_OrderingLineCancellation`, `20261124114509_OrderingSeatingLink`, `20261118161648_OrderingSafeOrderCancellation`, `20261118143317_OrderingSessionManualDiscount`, `20261114164841_DurableTableTransfer` |
| Cột `guest_bill_later` | **chưa có** (đúng dự kiến) |
| Dữ liệu | 35 đơn, 19 phiên bàn (dữ liệu dev đang dùng → cần backup) |
| `Database__MigrateOnStartup` | `false` → migration phải áp tay |
| Cờ Ordering đang bật | `SessionBilling`, `OrderCancellation` (+guard, dispatcher), `KitchenAdmission` (capture + dispatcher) — cùng tập cờ stack cô lập `-Billing` đã chạy Gate C 10/10 và Payments 7/7 |
| Gateway đang chạy | đã có route `/hubs/orders/{**catch-all}` → **không cần đổi Gateway** |

### Phát hiện quan trọng: nền để build KHÔNG phải `origin/main`

`OrderingLineCancellation` (đã áp ở DB) **không có** trong `origin/main` (514ef53, mới nhất là `OrderingSeatingLink`). Nó nằm ở nhánh `be/line-cancel-publish-20261124` (`c20a77e`). Nếu build Gate C từ `origin/main` thì image không biết migration đó → mất tính năng hủy dòng đang chạy. Cây WIP `D:\ki9\sep490\Sep490\AICOS-BE` (`98c2783`) cũng **không** có các migration 18–24/11 nên **không** dùng làm nền.

→ **Nền đúng: `c20a77e` + hai commit Gate C (`c502939`, `9e11f90`).**

### Đã kiểm chứng trước (worktree tạm `C:\Users\ASUS\AppData\Local\Temp\aicos-gatef-check-20261127`, chưa commit)

- Patch Gate C áp **sạch** lên `c20a77e` (`git apply --check` = 0); cũng áp sạch lên cây WIP (nhưng cây WIP không phải nền, xem trên).
- Build + `dotnet test --filter Qr`: **72 PASS / 2 SKIP / 0 FAIL**.
- `dotnet ef migrations has-pending-model-changes`: **không có thay đổi** (snapshot khớp migration).
- SQL migration (`dotnet ef migrations script 20261124140123 20261125135904`) chỉ gồm:
  ```sql
  START TRANSACTION;
  ALTER TABLE ordering.orders ADD guest_bill_later boolean NOT NULL DEFAULT FALSE;
  INSERT INTO ordering.__ef_migrations_history (migration_id, product_version) VALUES ('20261125135904_OrderingGuestBillLater', '8.0.31');
  COMMIT;
  ```
  Trên PostgreSQL 16 thêm cột `NOT NULL DEFAULT` hằng số chỉ đổi metadata (không viết lại bảng); khóa độc quyền rất ngắn. Image cũ vẫn chạy được khi cột đã tồn tại (cột cộng thêm).

### Chưa xác minh (phải làm ở Phase 0)

- Image đang chạy (`b50a6a79`) có thật sự build từ đúng `c20a77e` không (mới thấy tên tag, chưa đối chiếu nội dung).
- Quyền DB của role dịch vụ Ordering đối với cột mới (kiểm bằng smoke sau migration).

## 2. Phạm vi

- **Chỉ đổi dịch vụ Ordering** (image `order`) và Mobile. Không đổi Gateway, Identity, Menu, Table, Kitchen, Payment, Reporting.
- Công tắc `QrOrdering:GuestBillLater` **tắt** khi triển khai; bật ở bước riêng sau smoke.
- Không đụng `aicos-main-postgres` ngoài một lệnh `ALTER TABLE` ở DB `aicos_ordering` (cộng thêm). Không đụng 58 file WIP trong `D:\AICOS-BE`.

## 3. Quyết định cần bạn duyệt

| # | Quyết định | Khuyến nghị |
| --- | --- | --- |
| D1 | Duyệt thực hiện Gate F trên `aicos-main` | Duyệt khi sẵn sàng làm trong một buổi, không để dở giữa chừng |
| D2 | Nền build = `c20a77e` + 2 commit Gate C (không phải `origin/main`, không phải cây WIP) | Đồng ý |
| D3 | Backup trước migration | **A (khuyến nghị):** `pg_dump -Fc` riêng DB `aicos_ordering` (ảnh chụp nhất quán, không cần dừng dịch vụ), lưu ngoài Git, ACL chỉ user + SYSTEM, kiểm SHA256 + restore thử sang PostgreSQL tạm. **B:** quy trình đầy đủ 4 DB của script `Backup-LocalCashierDashboard.ps1` (đòi tạm dừng mọi dịch vụ ghi) — chắc hơn nhưng thừa cho một cột cộng thêm |
| D4 | Bật `QrOrdering:GuestBillLater=true` | Ở bước riêng (Phase 5), sau smoke tắt cờ, bạn tự xác nhận luồng thu ngân/pha chế |
| D5 | Ai bấm lệnh | Khuyến nghị: bạn nói "chạy Phase N", tôi thực hiện từng Phase và dừng chờ bạn giữa các Phase; không tự chạy liền một mạch |

## 4. Các bước (runbook)

### Phase 0 — Chuẩn bị, không chạm hệ thống đang chạy

1. Đối chiếu image đang chạy với `c20a77e` — **xong** (mã giống hệt, xem mục 0).
2. Tạo nhánh publish `be/guest-qr-gate-f-<ngày>` = `c20a77e` + cherry-pick `c502939`, `9e11f90` + script triển khai (Codex commit; Claude không commit). Toàn bộ `dotnet test` — **xong, 820 PASS/0 FAIL**.
3. Build image mới với tag **không đè** — **xong**: `aicos-main/order:guestqr-20261127-c20a77e-pe0fcc58`.
4. Công cụ triển khai thay overlay compose — **xong**: `scripts/Deploy-LocalGuestQr.mjs`; cờ mặc định `QrOrdering__GuestBillLater=false`, `Database__MigrateOnStartup` giữ `false`, container Ordering cũ đổi tên và giữ lại.
5. SQL migration nằm ngay trong script (đúng bản đã xem ở mục 1); không có "Down" tự động — rollback không xóa cột (xem mục 5).

**Điều kiện qua Phase 0:** test xanh, image build được, SQL khớp bản đã xem, đối chiếu image OK — **đều đạt**.

### Phase 1 — Backup (cần D3)

Chạy: `node scripts/Deploy-LocalGuestQr.mjs --phase backup --approved-local-guest-qr`.

1. Kiểm cluster đúng (`aicos-main-postgres`, `system_identifier` khớp với script đã duyệt).
2. `pg_dump -Fc aicos_ordering` ra `%LOCALAPPDATA%\AICOS\backups\gatef-<UTC>-<8 hex>\`, ACL chỉ user hiện tại + SYSTEM, ghi SHA256, kiểm header `PGDMP`.
3. Restore thử sang PostgreSQL tạm (tmpfs), so số dòng và vân tay bảng `orders`, `table_sessions`, lịch sử migration.

**Điều kiện qua:** restore khớp. Không khớp → dừng, không migration.

### Phase 2 — Áp migration (cộng thêm, không downtime)

Chạy: `node scripts/Deploy-LocalGuestQr.mjs --phase migrate --approved-local-guest-qr`.

1. `SET LOCAL lock_timeout = '3s'` rồi chạy SQL ở mục 1 trong một transaction (script còn kiểm: migration cuối đúng là `…LineCancellation`, mọi đơn cũ `false`, role `ordering_svc` có SELECT/INSERT/UPDATE trên cột mới).
2. Kiểm: cột `guest_bill_later` tồn tại, mọi hàng cũ `false`; history có `20261125135904_OrderingGuestBillLater`; dịch vụ Ordering hiện tại (image cũ) vẫn trả lời bình thường (thu ngân/pha chế không bị ảnh hưởng).

**Hết `lock_timeout` hoặc lỗi → transaction tự hủy, không có gì thay đổi; thử lại sau.**

### Phase 3 — Thay image Ordering (cờ tắt)

Chạy: `node scripts/Deploy-LocalGuestQr.mjs --phase deploy --approved-local-guest-qr --image aicos-main/order:guestqr-20261127-c20a77e-pe0fcc58`.

1. Dừng container Ordering cũ (khoảng vài giây gián đoạn đặt/đọc đơn), đổi tên giữ làm đường lùi: `aicos-main-order-before-guestqr-<id8>` (như thông lệ `…-before-linecancel2-…`).
2. Tạo container mới từ image Gate F với **đúng cấu hình và biến môi trường cũ** (không in bí mật) + `QrOrdering__GuestBillLater=false`. Kiểm từng biến được giữ nguyên.
3. Chờ `/health/ready`, Gateway `/api/v1/orders/_info` 200, `/qr/capabilities` 200 với `guestBillLater=false`. **Không sẵn sàng → tự động lùi về container cũ.**

### Phase 4 — Smoke với cờ tắt (không đổi hành vi)

- `GET /api/v1/orders/qr/capabilities` → 200, `guestBillLater=false` (app hiển thị "chưa khả dụng" đặt món — đúng, đây là trạng thái an toàn).
- Bạn kiểm tay các luồng đang dùng: thu ngân tạo đơn quầy/đơn bàn và thu tiền; pha chế nhận và hoàn thành phiếu; hủy dòng; xem sơ đồ bàn. Kết quả phải giống trước đó.
- Log Ordering không có lỗi mới.

**Có hồi quy → Rollback cấp 2 ngay.**

### Phase 5 — Bật `GuestBillLater` (cần D4, duyệt riêng)

Chạy: `node scripts/Deploy-LocalGuestQr.mjs --phase enable --approved-local-guest-qr` (tắt lại bằng `--phase disable`).

1. Tạo lại container Ordering với `QrOrdering__GuestBillLater=true` (script kiểm `capabilities.guestBillLater=true`, rồi xóa container tiền nhiệm chỉ khác cờ; container `before-guestqr` vẫn giữ).
2. **Không chạy bộ e2e 10 + 7 kịch bản của Gate C/E trên `aicos-main`** (chúng tạo tenant/bàn/đơn trong DB thật). Thay vào đó dùng **một bàn thử** do bạn tạo trong app thu ngân (tên rõ là bàn thử): quét QR bằng điện thoại, đặt món → pha chế nhận → giao → thu ngân thu tiền mặt Bill phiên → đóng phiên → xóa/ngừng bàn thử.
3. Kiểm: đơn khách vào Bar ngay; thu ngân thu theo Bill phiên; hủy dòng/giảm giá hoạt động với đơn khách (đã kiểm trên stack cô lập 7/7); app khách tự cập nhật (R4).

### Phase 6 — Mobile

Sau khi Codex commit R2–R4 và bạn đưa vào cây chính, cài lại bằng `scripts\run-local.ps1` (cổng 8081, `aicos-cashier-local`).

## 5. Đường lùi (rollback)

| Cấp | Khi nào | Cách | Thời gian | Mất dữ liệu? |
| --- | --- | --- | --- | --- |
| 1 | Hành vi khách có vấn đề | `--phase disable` (tạo lại container với `QrOrdering__GuestBillLater=false`) | vài giây | Không (đơn đã đặt vẫn là đơn bình thường, có cờ `guest_bill_later=true`) |
| 2 | Hồi quy ở luồng đang dùng | `--phase rollback` (dừng container mới, đổi tên và khởi động lại `aicos-main-order-before-guestqr-<id8>`) | dưới 1 phút | Không (cột cộng thêm; image cũ bỏ qua cột) |
| 3 | Chỉ khi hỏng dữ liệu (không dự kiến) | Restore `aicos_ordering` từ dump Phase 1 theo duyệt riêng | vài phút | Mất ghi sau thời điểm dump |

**Không chạy "Down" của migration (xóa cột)** trừ khi cột chưa được dùng và có duyệt riêng — nó xóa luôn dấu "đơn khách thanh toán sau" của các đơn đã tạo.

**Điều kiện dừng:** `lock_timeout` hết hạn; restore thử không khớp; container mới không healthy sau 2 phút; thu ngân/pha chế lỗi ở Phase 4; log lỗi mới liên tục.

## 6. Rủi ro còn lại (đừng coi là đã xong)

- Thu **PayOS thật/chuyển khoản ngân hàng**, ca thu ngân bắt buộc, hoàn tiền, tách Bill/chuyển bàn với đơn khách chưa kiểm (chỉ cash + QR Mock trên stack cô lập). Nền `c20a77e` có `DurableTableTransfer` nên luồng chuyển bàn với đơn khách cần kiểm tay ở Phase 5.
- Backend chưa phát `OrderChanged` khi thu tiền → app khách thấy "đã thanh toán" trễ tối đa 20 s (ghi ở mục 6b của `BACKEND_BRIEF_GUEST_QR_ORDERING_GATE_C_20261125.md`). Không chặn rollout.
- Chưa có chỉ mục unique cho `(TenantId, TableSessionId, IdempotencyKey)`; hiện dựa vào khóa advisory theo bàn (đã chứng minh 8 request song song = 1 đơn trên PostgreSQL thật).
- Unit-billing (`transfer.legacy_session`) chỉ có trong WIP, không có trong nền; quyết định B3 chưa áp dụng được.
- Cây WIP `D:\AICOS-BE` sẽ phải rebase sau này: patch Gate C áp sạch lên đó, nhưng snapshot cùng chỗ với migration `UnitSessionTransferV2` chưa commit → cần tạo lại snapshot khi hợp nhất.
- Chưa kiểm: iOS, đổi mạng trên điện thoại thật, nhiều khách cùng bàn đồng thời.

## 7. Cách tái chạy các kiểm chứng Phase 0

```powershell
git -C D:\ki9\sep490\Sep490\AICOS-BE worktree add --detach <thư mục tạm> be/line-cancel-publish-20261124
git -C <thư mục tạm> apply <patch be-guest-qr-gate-c-20261125.patch>
dotnet test tests/AICOS.Services.IntegrationTests/AICOS.Services.IntegrationTests.csproj --filter "FullyQualifiedName~Qr"
dotnet ef migrations script 20261124140123_OrderingLineCancellation 20261125135904_OrderingGuestBillLater --context OrderingDbContext --no-build
dotnet ef migrations has-pending-model-changes --context OrderingDbContext --no-build
```

Patch nằm ở thư mục ghi chú phiên (`be-guest-qr-gate-c-20261125.patch`). Worktree kiểm hiện còn ở `C:\Users\ASUS\AppData\Local\Temp\aicos-gatef-check-20261127` (đã áp patch, chưa commit); có thể xóa bằng `git worktree remove --force`.

## 8. Ghi chú về lượt kiểm này

Lượt kiểm chỉ chạy lệnh đọc trên `aicos-main` (`docker inspect`, `docker image ls`, `psql` SELECT vào `information_schema` và bảng lịch sử migration, `docker exec` đọc `appsettings.json` của Gateway). Một lệnh liệt kê biến môi trường của container Ordering đã in nhầm giá trị `MachineKey` (bị cắt ngắn) vào log phiên làm việc; đây là khóa của môi trường dev cục bộ, không được ghi vào tài liệu này, nhưng nếu bạn xem log phiên là chia sẻ được thì nên xoay các khóa đó trước.
