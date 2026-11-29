# Guest/Customer R9 — báo cáo sẵn sàng rollout lên `aicos-main` (29/11/2026)

Trạng thái: **chỉ báo cáo, chưa làm gì lên `aicos-main`.** Đã đọc `aicos-main` ở chế độ **chỉ đọc** (liệt kê container, tên biến cờ, đếm bản ghi); không ghi, không khởi động, không migration, không deploy. Mọi bước dưới đây cần **duyệt riêng từng phase** của người dùng, theo mẫu Gate F (`GUEST_CUSTOMER_GATE_F_ROLLOUT_PLAN_20261127.md`).

## 1. `aicos-main` đang ở đâu (đọc ngày 29/11/2026)

| Mục | Hiện trạng |
| --- | --- |
| Ordering | image `aicos-main/order:memberpoints-20261128-4b765f6` (Gate C/F + sửa điểm); cờ `QrOrdering__GuestBillLater=true`, `SessionBilling__Enabled=true`, `SessionDiscount__Enabled=true`, `OrderCancellation__Enabled=true`, `KitchenAdmission__CaptureEnabled=true`, `Database__MigrateOnStartup=false` |
| Table | image `bd55e3f90413` (chưa có endpoint sơ đồ công khai và bảng tiện ích); migration mới nhất `20261021102726_ConstraintsAndIndexes`; **chưa có** bảng `table_facilities`; **120/120 bàn đã có tọa độ** (tốt cho bản đồ) |
| Payment, Kitchen | đang chạy, `SessionBilling__Enabled=true`; Bếp `BaristaWorkflow__Enabled=true` |
| Reporting | đang chạy (image `dashboard-396b7e8`); **34 bản ghi đơn, 7 đã trả (419.000đ)**, trong khi Ordering có **23 đơn `Paid`** ⇒ **16 đơn thanh toán theo hóa đơn bàn không có doanh thu ở Báo cáo** (đúng phát hiện F1 của R8) |
| Customer (khách hàng/điểm/thông báo) | container **đang dừng** (6 ngày), DB có **0 khách, 0 thông báo** ⇒ đăng nhập thành viên, điểm, hộp thư (R5/R6) chưa dùng được |
| AI, Workforce | đang dừng (không liên quan guest) |
| Gateway | đang chạy; route `tables` là `catch-all`, nên endpoint công khai mới **không cần đổi Gateway**; giới hạn 600 yêu cầu/phút |
| Dự phòng hoàn tác | còn các container `*-before-swap-*`, `*-before-guestqr-*`, `...-linecancel2-...`, `...-ttransfer-...` |

## 2. Đã vào `main` nhưng CHƯA lên `aicos-main`

| Thay đổi | Ở `main` | Trên `aicos-main` | Cần |
| --- | --- | --- | --- |
| R7: `GET /tables/public/branches/{id}/floor-plan`, bảng `table_facilities`, API `/tables/facilities` | Backend `63bc8be` | **chưa** | build image Table mới + **migration thêm bảng** (additive); không đổi dịch vụ khác |
| F1: Ordering phát `PaymentSucceededEvent` cho đơn trả theo hóa đơn bàn | **chưa vào `main`** (đang ở nhánh chờ Codex commit) | chưa | build image Ordering mới; không migration |
| Customer service (R5/R6) | có | **dừng** | khởi động và kiểm lại; có thể cần build image mới từ `main` (image hiện là bản `dashboard-396b7e8`, chưa kiểm có đủ mã thông báo trạng thái đơn) |
| App khách R2–R7 | Mobile `3f86185` | trên điện thoại hiện là bản trỏ stack cô lập | cài lại bản trỏ `127.0.0.1:8081`, mã thương hiệu `aicos-cashier-local` (`scripts/run-local.ps1`) |

## 3. Danh sách kiểm sẵn sàng

| Hạng mục | Trạng thái | Việc cần làm / bằng chứng |
| --- | --- | --- |
| **Schema** | 1 migration chờ: `20261129040551_TableFacilities` (chỉ `CREATE TABLE` + 3 index; `Down` chỉ `DROP TABLE`). Đã chạy trên PostgreSQL cô lập, không đụng bảng cũ | backup `aicos_table_reservation` trước; áp bằng cách chạy bản Table mới với `Database__MigrateOnStartup=true` một lần rồi trả về `false`, hoặc script migrate của Gate F; **hoàn tác**: `DROP TABLE table_reservation.table_facilities` (chỉ mất dữ liệu tiện ích, chưa có) và xóa dòng lịch sử migration |
| **Quyền (ACL)** | endpoint sơ đồ công khai ẩn danh, không trả `QrToken`/trạng thái/id (test + kiểm trên Gateway thật); `/tables/facilities` đọc cho nhân viên, ghi cho quản lý chi nhánh/BrandAdmin (test) | không thêm vai trò mới; theo dõi tần suất gọi endpoint công khai (Gateway giới hạn 600/phút) |
| **Bí mật** | không có bí mật mới; thành viên/khách không giữ token ngoài bộ nhớ | **khóa máy của stack cô lập đã từng in nhầm ở một đầu ra công cụ** (khóa dev, không phải của `aicos-main`); nếu từng dùng chung thì cần xoay |
| **Cờ tính năng** | `GuestBillLater=true` và các cờ hóa đơn bàn đã bật trên Ordering | bản bản đồ/tiện ích không có cờ riêng: bật bằng việc triển khai image Table; tắt bằng hoàn tác image |
| **Backup** | Gate F có quy trình backup + thử khôi phục (`...\private-backups\guestqr-...`) | tạo backup mới cho `aicos_table_reservation` (và `aicos_ordering`, `aicos_reporting` nếu sửa/bù dữ liệu) và thử khôi phục trên PostgreSQL cô lập trước khi migrate |
| **Giám sát** | log từng container, `/health`, đối soát hằng ngày | sau rollout: đối chiếu số đơn `Paid` ở Ordering với số bản ghi đã trả ở Báo cáo (hiện 23 vs 7); xem log Bếp cho lỗi JWT `IDX10503` (nhiều dòng trong R8, chưa rõ nguồn); xem lỗi 5xx của endpoint công khai |
| **Hoàn tác** | quy trình đổi tên container giữ bản cũ (đã dùng ở Gate F): `swap-image` và `rollback` của `Deploy-LocalGuestQr.mjs` | mỗi phase giữ container cũ `*-before-...`; bản đồ/tiện ích hoàn tác = chạy lại image Table cũ (bảng mới thừa không gây hại) |
| **CI** | Mobile PR #1/#2 merge khi chưa có CI chạy 2 file test Staff; Backend CI 16 PASS / 2 SKIP (CodeQL, Dependency review SKIP) | đề xuất thêm `--dart-define=AICOS_MAIN_API=false` vào CI Mobile; bật lại CodeQL |
| **Kiểm thử đã có** | live Flutter 8/8, Gate E 10/10, payments 7/7, đối soát 6/6 sau F1, Backend 831 PASS (stack cô lập) | chưa chạy gì trên `aicos-main` |

## 4. Đề xuất thứ tự rollout (mỗi phase cần duyệt riêng, đều hoàn tác được)

- **Phase 0 — Backup + thử khôi phục: ĐÃ LÀM (29/11/2026, người dùng duyệt "Duyệt Phase 0"), PASS.** Chỉ đọc `aicos-main` (`pg_dump` + `SELECT count(*)`). Sao lưu 5 DB vào `%LOCALAPPDATA%AICOSprivate-backupsphase0-20261129T162014Z-9afcfb39` (kèm `manifest.json` có SHA-256): `aicos_table_reservation` (15.529 B, migration cuối `20261021102726_ConstraintsAndIndexes`), `aicos_ordering` (98.118 B, `20261125135904_OrderingGuestBillLater`), `aicos_reporting` (11.009 B, `20261114125038_ConfirmedCollectionInbox`), `aicos_customer` (25.920 B, `20261113175515_HuntVouchers`), `aicos_kitchen` (72.259 B, `20261124140131_KitchenLineCancellation`). Thử khôi phục vào một PostgreSQL tạm (cùng image `pgvector/pgvector:pg16`, tmpfs, mật khẩu ngẫu nhiên, không mở cổng, đã xóa sau khi xong): cả 5 DB khôi phục đủ bảng và **số dòng từng bảng bằng** số dòng đang chạy. Script: `phase0-backup.mjs` ở thư mục ghi chú phiên. Không container nào của `aicos-main` bị đổi (tất cả vẫn Up).
- **Phase 1 — Bản đồ + tiện ích (Table): ĐÃ LÀM (29/11/2026, người dùng duyệt "Duyệt Phase 1"), PASS.** Image `aicos-main/table:facilities-20261129-63bc8be` (id `c48b0281c63a`) build từ checkout sạch của `main` `63bc8be` (bản chạy trước là `396b7e8`, tổ tiên của `main`; phần Table của `main` chỉ thêm R7: 726 dòng thêm, 0 xóa). Migration `20261129040551_TableFacilities` áp trong một giao dịch (SQL do EF sinh ra, kiểm chỉ thêm: `CREATE TABLE` + 3 index + 1 dòng lịch sử), bảng thuộc `table_reservation_svc`, rỗng. Đổi container `aicos-main-table` (giữ bản cũ là `aicos-main-table-before-facilities-1204d126`, đã dừng; mọi biến môi trường và `MigrateOnStartup=false` giữ nguyên). Kiểm qua Gateway `8081`: `GET /tables/public/branches/{id}/floor-plan` 200 (3 khu, 40 bàn, 40 bàn có vị trí, 0 tiện ích), **không có** `qrToken`/`status`, không chứa token nào của DB; chi nhánh lạ 404; tra QR (đường quét) 200; `/tables/_info`, `/orders/_info`, `/menu/_info`, danh sách chi nhánh đều 200; các container khác không đổi. Chưa thử CRUD tiện ích bằng tài khoản quản lý thật (cần đăng nhập thật của quán). Scripts: `Deploy-LocalTableFacilities.mjs` + `phase1-table-facilities.sql` ở thư mục ghi chú phiên. Hoàn tác: `node Deploy-LocalTableFacilities.mjs --phase rollback --approved-phase1` (bảng `table_facilities` ở lại, vô hại).
- (Kế hoạch ban đầu của Phase 1:) build image Table từ `main`, đổi container (giữ bản cũ), áp migration thêm bảng, kiểm `GET /tables/public/branches/{id}/floor-plan` qua Gateway `8081` (không `QrToken`), 120 bàn đã có tọa độ nên bản đồ có ngay; tiện ích rỗng cho tới khi quản lý đặt (qua API). Hoàn tác: image cũ.
- **Phase 3 — Khách hàng (Customer): ĐÃ LÀM (29/11/2026, người dùng duyệt "duyệt"), PASS.** Cách làm ít rủi ro nhất: **chỉ khởi động lại container `aicos-main-customer` đang dừng** (image `aicos-main/customer:dashboard-396b7e8…`, khớp trạng thái DB; không build lại vì `main` có thêm migration `20261113093517_CrmAndLastPaid` mà DB `aicos_customer` **chưa áp** (đã áp `HuntVouchers` và các migration trước), đổi image sẽ phải migrate). Bus sự kiện là Redis pub/sub không lưu nên khởi động không phát lại sự kiện cũ. Kiểm qua Gateway `8081`: `/customers/me` không token → 401 (Gateway tới được dịch vụ); thành viên thử đăng nhập lại (hồ sơ do sự kiện tạo sau khi chọn thương hiệu) → `/customers/me` 200 (hạng "Member", 0 điểm), `/me/loyalty` 200, `/me/notifications` 200; không lỗi trong log; các container khác không đổi. DB khách: 1 khách (tài khoản thử đã đăng nhập). Hoàn tác: `docker stop aicos-main-customer` (nó chạy lại theo `unless-stopped` khi Docker khởi động lại, vì đã được start). **Chưa kiểm** luồng điểm và thông báo trọn vòng bằng một đơn thành viên đã trả (cần nhân viên thu tiền). Lưu ý: nếu sau này nâng image Customer lên bản `main` thì phải áp migration `CrmAndLastPaid` trước.
- **Phase 4 — Điện thoại: ĐÃ LÀM MỘT PHẦN (29/11/2026, người dùng duyệt "Duyệt Phase 4").** App build từ `main` `3f86185` (bản sạch) trỏ `aicos-main` (`127.0.0.1:8081` qua `adb reverse`, mã thương hiệu `aicos-cashier-local`), cài lên OPPO. Người dùng xác nhận trên máy: thấy 3 chi nhánh thật và **bản đồ bàn thật** (Hồ Con Rùa 3 tầng, mỗi tầng lưới 2 cột × 7 hàng). Bàn thử: **S14** Hồ Con Rùa (trống, không có phiên mở). Theo yêu cầu người dùng: (a) tạo tài khoản khách thử trên `aicos-main` qua đăng ký chính thức của Identity (đăng nhập + chọn thương hiệu đã kiểm, vai trò Customer), hai tài khoản: một tài khoản mới và một tài khoản **cùng email/mật khẩu với tài khoản thử đã dùng trên stack cô lập**, thông tin chỉ ở file riêng trong thư mục ghi chú, không in ra; (b) thêm **31 tiện ích mẫu** (WC, thu ngân, quầy pha chế, cầu thang, lối vào, vùng máy lạnh/ngoài trời/ban công) cho cả 3 chi nhánh, mỗi nơi bố trí hơi khác, ghi chú có "(mẫu)", **vị trí tự đặt, không phải sơ đồ thật của quán**; gỡ bằng `Seed-LocalSampleFacilities.mjs --phase remove`. Người dùng xác nhận đã thấy tiện ích trên bản đồ. **Chưa làm:** đặt món/thu tiền thật trên `aicos-main` từ điện thoại (sẽ tạo đơn thật ở bếp/thu ngân); đăng nhập thành viên chỉ vào được, hạng/điểm/hộp thư chưa có vì dịch vụ khách còn dừng (Phase 3).
- **Vòng thật đầu tiên trên `aicos-main` (29/11/2026, người dùng đặt từ điện thoại và nhân viên thao tác trong app Staff): PASS.** Bàn S14 Hồ Con Rùa, hai đơn (1 khách + 1 thành viên đăng nhập), mỗi đơn 1 Americano đá 32.000đ: đơn vào Bếp ngay khi đặt (phiếu Pending, chưa trả, đúng đơn thu sau); pha chế nhận → xong, thu ngân phục vụ rồi **thu một hóa đơn bàn bằng tiền mặt cho cả hai đơn** (cùng thời điểm 17:07:31 UTC); phiên bàn **đóng bởi nhân viên** lúc 17:07:56 (thanh toán không tự đóng bàn). Kết quả phía hệ thống (chỉ đọc): cả hai đơn `Completed`/`Paid`/`Cash`, phiếu bếp `Completed` và đã trả; **dịch vụ khách: tài khoản thành viên có 3 điểm** (32.000đ ÷ 10.000, làm tròn xuống) và hạng Member; **hộp thư thành viên có đúng 3 thông báo**: "Đơn đã sẵn sàng", "Đã thanh toán", "Hoàn tất" (đơn khách không có điểm/thông báo, đúng thiết kế). **F1 trên dữ liệu thật:** Báo cáo vẫn **7 bản ghi đã trả, 419.000đ** (không tăng) trong khi Ordering có **25 đơn `Paid`** ⇒ **18 đơn đã trả không có doanh thu ở Báo cáo**; cần Phase 2.
- **Phase 2 — Sửa doanh thu Báo cáo (Ordering F1):** sau khi F1 vào `main`, build image Ordering mới, đổi container, kiểm bằng một đơn thử trên một bàn thử rồi đối soát Báo cáo. Quyết định riêng: **bù** 16 đơn đã trả mà Báo cáo thiếu (script đọc Ordering và ghi bản ghi đã trả cho Báo cáo) hay bỏ qua dữ liệu cũ.
- **Phase 3 — Khách hàng (Customer):** khởi động dịch vụ khách (build lại nếu image cũ thiếu mã), tạo một thành viên thử, đặt/thanh toán một đơn thử, kiểm điểm và hộp thư (`floor(tiền / 10.000)`; thương hiệu chưa có quy tắc điểm dùng mặc định). Hoàn tác: dừng container.
- **Phase 4 — Điện thoại:** cài app trỏ `aicos-main`, thử một vòng thật với bàn thật (bàn đã có tọa độ), cài đặt thông số cho từng nhân viên nếu cần.

## 5. Rủi ro và tồn đọng

- **Báo cáo đã sai từ trước** (23 đơn trả vs 7 có doanh thu) cho mọi bán hàng qua hóa đơn bàn, kể cả POS: F1 sửa phía sau, không bù quá khứ.
- Sự kiện phát sau commit chưa bền (một lần sự cố giữa commit và phát có thể mất sự kiện cho Báo cáo/điểm); outbox là việc sau.
- PayOS thật, hoàn tiền, chia/chuyển món với đơn khách, ca thu ngân, nhiều điện thoại, đổi mạng, iOS: chưa kiểm.
- Bản đồ chỉ là sơ đồ lưới ước lượng; chưa có màn quản lý Web để đặt tiện ích; chưa có số phiên bản bố cục.
- Customer service ở `aicos-main` đang dừng, 0 khách: chưa có dữ liệu thật để thử điểm/thông báo.
- Cây chính Backend của người dùng có việc dở về hóa đơn bàn ("durable Bill journal") có thể trùng với F1 và `PaidAsync`.

## 6. Việc cần người dùng quyết định/duyệt

1. Duyệt (hoặc không) từng phase 0–4; thứ tự trên là đề xuất.
2. Bù hay bỏ dữ liệu Báo cáo cũ (16 đơn).
3. Tên thương hiệu/mã `aicos-cashier-local` là thương hiệu thật của quán dùng cho Phase 4?
4. Có xoay khóa máy đã từng in nhầm không.
