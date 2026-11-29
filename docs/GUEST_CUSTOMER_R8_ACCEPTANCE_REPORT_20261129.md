# Guest/Customer R8 — nghiệm thu đầy đủ trên stack cô lập (29/11/2026)

Trạng thái: **đã chạy; 1 phát hiện Backend (F1) đã sửa ở nhánh riêng và đối soát chạy lại 6/6 PASS** (chưa commit, chưa deploy). Chỉ chạy trên **stack cô lập** (PostgreSQL 15434 + Redis 16381 trong Docker `aicos-ge-*`, dịch vụ .NET chạy trên máy, Gateway 18090). **Không** đụng `aicos-main`, **không** migration thật, **không** deploy, không mock: mọi bước đi qua Gateway và dịch vụ thật.

## 1. Cái gì được chạy

| Thành phần | Phiên bản |
| --- | --- |
| Backend | `origin/main` `63bc8be` (đã gồm Gate C/F, sửa điểm, R7 bản đồ + tiện ích); **9 dịch vụ** gồm cả Reporting (cổng 15106), build Debug từ worktree sạch, `Database__MigrateOnStartup=true` (chỉ trên DB cô lập), `QrOrdering__GuestBillLater=true`, `SessionBilling__Enabled=true` |
| App | `origin/main` `3f86185` (R2–R7) |
| Tài khoản | chủ, thu ngân, pha chế của thương hiệu thử; thành viên và khách do bài test tự tạo (mật khẩu ngẫu nhiên không in ra) |

Script dựng stack và kịch bản nằm ở thư mục ghi chú phiên (`gate-r8/`: `start-r8.ps1` có thêm Reporting, `r8_tables.mjs`, `r8_live.ps1`, `r8_reconcile.mjs`, kèm file kết quả).

## 2. Bằng chứng

### 2.1 Client Flutter thật nói chuyện với Backend thật (`test_live/`)

| Bài | Kết quả | Nội dung |
| --- | --- | --- |
| `guest_live_test` | **1/1 PASS** | duyệt chi nhánh/menu, quét QR, giỏ chung theo bàn, đặt món idempotent |
| `guest_live_status_test` | **3/3 PASS** (chạy riêng từng kịch bản trên bàn mới) | bếp nhận/xong và app khách theo kịp qua kênh trực tiếp (0,4 s) hoặc polling khi hub hỏng (≈2 s); thu tiền mặt rồi thu ngân đóng phiên, app thấy "đã thanh toán" (≈0,5 s) và "đã đóng" (≈0,4 s) không cần làm mới |
| `member_account_live_test` | **2/2 PASS** | đăng nhập thành viên, hồ sơ/điểm, đơn của tôi, làm mới token |
| `member_notifications_live_test` | **1/1 PASS** | thông báo cục bộ của khách; hộp thư thành viên: sẵn sàng, đã thanh toán, hoàn tất, đọc/đọc hết khớp máy chủ |
| `indoor_map_live_test` | **1/1 PASS** | bản đồ công khai 2 tầng, 7 loại tiện ích, "bạn đang ở đây" |

Lưu ý cách chạy: `guest_live_status_test` cần **một bàn mới cho mỗi kịch bản** (như ghi trong đầu file). Chạy cả ba kịch bản trên cùng một bàn thì hai đơn "chỉ làm xong" của hai kịch bản đầu chặn việc đóng phiên (`qr.session_unserved`), kịch bản thứ ba báo lỗi. Đây là giới hạn của cách chạy, **không phải** lỗi sản phẩm: chạy riêng trên bàn mới thì PASS (xem `r8_status_per_scenario.txt`).

### 2.2 Kịch bản HTTP/DB của Backend (chạy lại trên `main` mới)

- `e2e.mjs on` (Gate E): **10/10 PASS**: replay cùng khóa, 8 yêu cầu song song, khôi phục sau sự cố trên Redis thật, `cartVersion`, tra theo khóa, upsert, đơn vào Bar trước khi thanh toán.
- `payments_e2e.mjs`: **7/7 PASS**: đơn khách vào Bar qua đường admission, hóa đơn phiên gồm đơn khách, bàn lẫn POS + khách một hóa đơn một lần thu, giảm giá, hủy đơn, đóng phiên, khóa đặt thêm khi đang thu.

### 2.3 Đối soát Đơn hàng / Thanh toán / Bếp / Báo cáo (`r8_reconcile.mjs`: lần đầu **5/6 PASS**, sau khi sửa F1 **6/6 PASS**)

Hai khách ngồi cùng một bàn (một phiên), đặt hai đơn (98.000đ + 28.000đ), một bàn đối chứng đã phục vụ nhưng chưa trả.

| # | Kiểm | Kết quả |
| --- | --- | --- |
| R1 | hai lượt quét một bàn cho một phiên; mỗi đơn là đơn thật và có phiếu Bar trước khi thanh toán; tổng từng đơn đúng | PASS |
| R2 | đơn đã phục vụ nhưng chưa trả **không** là doanh thu ở Báo cáo | PASS |
| R3 | bếp nhận → xong → phục vụ; phiếu bếp khớp đơn (mỗi đơn 1 phiếu, đã hoàn tất) | PASS |
| R4 | Thanh toán: **một** hóa đơn bằng đúng tổng hai đơn (126.000đ); một lần thu tiền mặt (có tiền thừa) là xong; đúng 1 lần thử `SUCCEEDED`; lần thu thứ hai bị từ chối; khách thấy còn nợ 0 | PASS |
| R5 | cả hai đơn `Completed`+`Paid`; **thanh toán không tự đóng bàn**, thu ngân đóng thì bàn mở phiên mới | PASS |
| R6 | Báo cáo tăng đúng số đơn đã trả, doanh thu và tiền mặt | lần đầu **FAIL (F1)**; sau sửa **PASS**: đã trả +2 đơn, doanh thu +126.000đ, tiền mặt +126.000đ, đúng bằng số đã thu |

## 3. Phát hiện F1 — Báo cáo không ghi nhận doanh thu của thanh toán theo hóa đơn bàn (ĐÃ SỬA, chưa commit)

- **Hiện tượng:** sau khi thu 126.000đ tiền mặt, `GET /reporting/branch` vẫn `paidOrders = 0`, `grossRevenue = 0`, `/reporting/payment-methods` rỗng (chờ 45 s). DB Báo cáo: **14 bản ghi đơn, 7 hoàn tất, 0 đã thanh toán, tổng đã trả 0**, trong khi Ordering có **9 đơn `Paid`** trong 3 giờ qua. Số đơn đã đặt (`orders`) và đơn hoàn tất thì đúng, chỉ phần thanh toán bị thiếu.
- **Nguyên nhân (đọc code `main`):** Báo cáo chỉ ghi "đã trả" khi nhận `PaymentSucceededEvent` (`ReportPaymentSucceededHandler`). Sự kiện đó chỉ do `PaymentProcessor` (thanh toán từng đơn) phát. Đường thanh toán theo hóa đơn bàn (`/internal/session-billing/paid` ở Ordering, nơi bản sửa #54 đã bắt đầu phát `OrderPaidIntegrationEvent`) **không** phát `PaymentSucceededEvent`, nên doanh thu bán theo hóa đơn bàn không vào Báo cáo. Cũng vậy với thông báo cho nhân viên và thông báo quầy bắt nguồn từ sự kiện này.
- **Phạm vi:** không riêng đơn khách QR; mọi đơn thu qua hóa đơn bàn, kể cả bàn POS, đều thiếu doanh thu trong Báo cáo. Đây là khoảng trống có sẵn của đường hóa đơn bàn, lộ ra khi đối soát.
- **Đã sửa theo phương án A (người dùng duyệt "Phương án A"):** `PaidAsync` ở Ordering, ngay sau commit và cạnh `PaidAsync`/`ReceiptAsync` của từng đơn **vừa được trả** (một lần thu lặp lại hoặc lần ack bị mất gửi lại không phát lại), gọi `OrderEventPublisher.PaymentSucceededAsync` phát `PaymentSucceededEvent` (số tiền `FinalAmount`, `Method`, `PaidAtUtc` từ `BillPaidNotice`). Mã thanh toán của sự kiện là **mã suy ra riêng cho từng đơn** (hash xác định của mã thanh toán hóa đơn và mã đơn), vì hóa đơn chỉ có một thanh toán cho nhiều đơn mà thông báo nhân viên về thanh toán online khóa theo mã thanh toán: dùng chung mã thì chỉ một thông báo mang số tiền của đơn đầu. Không migration. Test mới: 3 trong `SessionBillFlowTests` (20/20 PASS). Hồi quy trên stack cô lập sau khi đổi Ordering: `payments_e2e` 7/7, `e2e.mjs on` 10/10, live thông báo thành viên và "đóng bàn" PASS.
- **Các phương án đã cân nhắc:**
  - **A. Phát `PaymentSucceededEvent` cho từng đơn vừa được trả** ngay sau commit trong `PaidAsync` (số tiền `FinalAmount`, `Method`/`PaymentId`/`PaidAtUtc` lấy từ `BillPaidNotice`), cạnh `events.PaidAsync(...)`. Nhỏ (~10 dòng + test), không migration; Báo cáo có cả doanh thu lẫn tách theo phương thức. Tác dụng phụ: Ordering coi như đã trả nên bỏ qua; Bếp đánh dấu phiếu đã trả (đã trả rồi thì chỉ ghi log) và gửi một thông báo quầy mỗi đơn; thông báo nhân viên có thêm một dòng "đã thanh toán" mỗi đơn.
  - **B. Báo cáo nghe `OrderPaidIntegrationEvent`:** chỉ đổi Báo cáo, không tác dụng phụ ở nơi khác, nhưng sự kiện không mang phương thức nên mất phần tách tiền mặt/chuyển khoản, trừ khi thêm `Method` vào hợp đồng sự kiện (thêm tham số cuối có mặc định thì tương thích ngược).
  - Lưu ý: cây chính Backend của người dùng đang có việc dở về hóa đơn bàn ("durable Bill journal" trong bản làm việc cashier-dashboard, chưa vào `main`); sửa ở đây có thể trùng thiết kế đó.

## 4. Chưa kiểm / giới hạn

- **PayOS thật**, hoàn tiền thật, ca thu ngân, chia/chuyển món với đơn khách, đóng ca: chưa chạy trong R8 (cần tài khoản/hạ tầng thật).
- **Nhiều điện thoại cùng lúc**, đổi mạng (Wi-Fi ↔ 4G), app ở nền lâu, tải lớn/thời gian dài, iOS: chưa kiểm. Hai khách cùng bàn đã được kiểm bằng hai ứng dụng khách trong tiến trình (kịch bản R1), không phải hai máy thật.
- **Điện thoại thật:** R2–R7 đã được người dùng thử từng bước trên OPPO (quét QR, đặt món, theo dõi đơn, đăng nhập, thông báo, bản đồ có tiện ích). Lượt đi suốt một vòng R8 trên máy chưa làm riêng; kết quả client ở 2.1 là Flutter chạy trên máy tính với Backend thật.
- **`aicos-main`:** chưa chạy gì (dịch vụ khách của nó dừng, DB chưa có khách; bản đồ/tiện ích chưa có migration). Chuyển sang đó là R9 + duyệt riêng.
- **CI:** Mobile PR #1/#2 chưa có CI chạy hai file test Staff; 1257 test chạy local cho R7 (`AICOS_MAIN_API=false`).
- Giới hạn của kịch bản đối soát: so sánh trước/sau ở Báo cáo trong khoảng ngày [hôm qua, ngày mai]; Báo cáo đọc các sự kiện qua bus nên cần vài giây.
