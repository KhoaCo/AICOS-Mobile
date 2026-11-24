# T2 — Nghiệm thu CRUD trên máy thật (24/11/2026)

Trạng thái: **chuẩn bị xong, thao tác UI/ghi dữ liệu NOT RUN/BLOCKED**. Không chạm màn hình, không mutation, không đổi dữ liệu trong lượt này.

## 1. Môi trường đã xác minh (chỉ đọc)

| Mục | Kết quả |
| --- | --- |
| Thiết bị | `506e58f8`, OPPO CPH2333, Android 13, 1080×2412, density 480 |
| Main API / chi nhánh | App build với `AICOS_MAIN_API=true`, Gateway `http://127.0.0.1:8081`, tenant `aicos-cashier-local`; chi nhánh đang xem: Hồ Con Rùa (Q.3) |
| `scripts/check-local.ps1` (chỉ đọc, không thiết lập mapping) | Host Gateway/Identity **Ready**; USB reverse 8081 **PASS**; Android → Gateway `/health/live` **HTTP 200**; exit 0 |
| Bản app trên máy | Debug APK build từ working tree hiện tại (WIP CRUD + analyzer 0 issues) trong phiên này; process `com.example.aicos_mobile` đang chạy |
| Log process AICOS (logcat, 151 dòng gần nhất) | **0** `E/flutter`, Unhandled Exception, RenderFlex, FATAL, ANR. Phạm vi nhỏ, không thay cho kiểm tra có chủ đích |
| Docker | 9 container chính chạy; `aicos-main-reporting` và workforce/customer/ai đang Exited (xem T4) |
| App ở foreground | **Không phải AICOS.** Tại thời điểm kiểm tra foreground là app game (`com.ABC.hisinhngcrng2`), có cửa sổ nổi che app |

Vì app khác đang ở trước, T2 dừng thao tác chạm: kế hoạch cấm xử lý cửa sổ ứng dụng khác và cấm chạm tự động khi người dùng đang thao tác. Không dùng ảnh chụp cũ để bấm theo tọa độ. Lượt trước có một lần `adb input tap` rơi vào game (đã ghi trong `IMPLEMENTATION_LOG.md`); không lặp lại.

## 2. Bảng ca thử

Chỉ `PASS` khi có bằng chứng UI/API/log thật từ máy. Hiện chưa ca nào chạy.

### A. Chỉ xem, không ghi (có thể làm ngay khi người dùng đưa AICOS lên trước)

| # | Ca | Kết quả |
| --- | --- | --- |
| A1 | Chi tiết bàn mở được, menu ba chấm hiện đúng thao tác theo vai trò và trạng thái | NOT RUN |
| A2 | Form giảm giá mở được, chỉ hiện %/VND; không có ô 0đ/promo; không bấm Lưu | NOT RUN |
| A3 | Màn hủy đơn mở ra, hiện điều kiện khóa theo trạng thái Bar; không bấm gửi | NOT RUN |
| A4 | Thông báo khóa: PAID, đã nhận/pha/in, có promo/voucher | NOT RUN |
| A5 | Loading/error/retry khi tắt Gateway tạm (ví dụ ngắt USB reverse) và back/đóng màn | NOT RUN |
| A6 | Đưa app xuống nền/mở lại ở màn hủy/giảm giá, bản nháp lý do được giữ | NOT RUN |
| A7 | Dữ liệu legacy bị chặn khác với lỗi mạng (thông báo khác nhau) | NOT RUN. Bàn S01 không dùng được nữa (đã gỡ chặn theo yêu cầu người dùng), cần bàn legacy khác hoặc fixture |

### B. Có ghi dữ liệu (BLOCKED: cần fixture TEST và duyệt)

| # | Ca | Kết quả |
| --- | --- | --- |
| B1 | Giảm giá VND, giảm giá %, gỡ giảm giá | BLOCKED (cần fixture) |
| B2 | Không về 0đ, không cộng promo; đổi món sau giảm giá yêu cầu review lại | BLOCKED |
| B3 | Hủy cả đơn trước Bar thành công; sau khi Bar nhận phải bị từ chối | BLOCKED |
| B4 | Mất ACK rồi retry cùng key, không tạo hủy/giảm giá lần hai | BLOCKED |
| B5 | Sai quyền (Barista/Waiter) và sai chi nhánh bị từ chối | BLOCKED |
| B6 | Đóng/mở lại màn và app background giữa lúc đang gửi | BLOCKED |

Lý do BLOCKED: plan cấm mutation trên đơn đang dùng và cấm sửa S01 làm fixture; Docker local giữ dữ liệu thật của người dùng. Stack E2E cô lập của Backend (`--crud`) là loại disposable với tài khoản/phiên/order có nhãn TEST, nhưng nó dùng cổng ngẫu nhiên và không nối với điện thoại. Kết quả trước đó (**26 nhóm PASS / 1 BLOCKED**) đã phủ API + Flutter real HTTP, không phải thao tác trên máy.

## 3. Fixture đề xuất — xin duyệt (chưa thực hiện)

Cách 1 (ưu tiên): dựng thêm **stack test riêng có nhãn TEST** và nối điện thoại vào cổng của stack đó bằng `adb reverse`; không động Docker local đang giữ dữ liệu.
Cách 2: dùng Docker local hiện tại nhưng chỉ tạo **một bàn/phiên/đơn gắn nhãn `TEST`** qua API ứng dụng, backup trước; người dùng tự bấm xác nhận từng mutation.

Mình cần người dùng chọn cách 1 hoặc 2, và xác nhận đang không dùng điện thoại, trước khi mở form/ghi. Tuyệt đối không dùng đơn hoặc bàn đang vận hành thật.

## 4. Liên quan Dashboard

Thẻ "Khoản thu đã xác nhận · Chi nhánh" gọi `/api/v1/reporting/collections` do dịch vụ Reporting trả lời; `aicos-main-reporting` đang Exited. Mình chưa bật container này vì chưa có duyệt; đây là blocker runtime của T4, không phải lỗi Flutter. Kết luận cuối cần kiểm chứng khi Reporting chạy.

## 5. Cập nhật sau khi người dùng chọn "Stack test riêng"

Người dùng chọn cách 1 (stack TEST riêng). Đã làm:

- Backend (worktree tích hợp, chưa commit): chế độ `node scripts/tests/session-billing-stack.mjs --crud --device-hold` trong `session-billing-stack.mjs`, `session-billing-stack-flow.mjs`, `table-crud-flow.mjs`. Dựng stack disposable (tenant/tài khoản giả, tmpfs, cổng loopback ngẫu nhiên), tạo 5 bàn gắn nhãn TEST rồi giữ tối đa 90 phút; không ghi đè `TABLE_CRUD_E2E_EVIDENCE.json`. Thông tin đăng nhập ghi vào file riêng trong `%TEMP%`, không in ra log/chat. Stack chạy lên thành công; **không** chạy bộ kiểm tra cuối của runner (rollback/restore) nên phải đối chiếu container cũ thủ công.
- Điện thoại nối vào stack TEST bằng `adb reverse` cổng riêng; app build với tenant/base URL của stack TEST. Cổng 8081 (Docker local thật) giữ nguyên, chưa đụng.
- Fixture: `TEST-GIAM-GIA-1/2`, `TEST-HUY-DON-1/2`, `TEST-SAU-BAR` (mỗi bàn 2 đơn; `TEST-SAU-BAR` có đơn đầu đã được Barista nhận).

### Phát hiện và sửa lỗi thật khi đăng nhập

| Việc | Kết quả |
| --- | --- |
| Bấm đăng nhập sai liên tiếp trên máy thật | **Lỗi Flutter**: `Duplicate keys found` ở `login_form_card.dart` (`AnimatedSwitcher` giữ hai khối cùng key `'error'` khi lỗi bị xóa rồi hiện lại trong 300 ms), sau đó màn đỏ `_dependents.isEmpty` |
| Sửa | Đổi `AnimatedSwitcher` thành `AnimatedSize` (không dùng key). Thêm `test/login_error_toggle_test.dart` |
| Test hồi quy | **FAIL** trên code cũ (xác nhận bắt được lỗi), **PASS** sau sửa |
| Format / analyzer / test liên quan | 0 thay đổi / **0 issues** / **32 PASS** (`widget_test.dart` 31 + test mới 1); không chạy full suite |
| Đăng nhập lại trên máy thật sau bản sửa | **PASS**: người dùng đăng nhập Cashier vào stack TEST, log lần chạy mới 0 `EXCEPTION CAUGHT`/Duplicate keys. Màn đỏ `_dependents.isEmpty` chưa tái hiện; chưa chứng minh nó chỉ là hậu quả của lỗi trên |

Sự cố vận hành khi đăng nhập (không phải lỗi app):

- Tài khoản bị khóa tạm 15 phút nhiều lần do nhập sai. Nguyên nhân: bàn phím Laban Key (Telex tiếng Việt) tự đổi `es` thành `é` trong mật khẩu dài 83 ký tự. Đã mở khóa trong DB của stack TEST và đặt mật khẩu mới 11 ký tự không có nguyên âm cho `cashier`/`cashier2` (qua API `change-password`); không đổi cài đặt bàn phím điện thoại.
- Đã dùng `adb input text` để gõ mật khẩu/email TEST vào ô đang focus trong app (chỉ khi app AICOS ở foreground). Tài khoản này chỉ tồn tại trong stack giả.
- Dashboard trên stack TEST: `GET /payments/cashier-shifts` và `GET /reporting/collections` trả 503, đúng thiết kế của stack CRUD (CashierShifts OFF, không phải lỗi Flutter, không liên quan Reporting local).

### Trạng thái ca thử (cập nhật sau khi người dùng thử giảm giá)

Bằng chứng từ DB `session_discount_events` của stack TEST (bàn `TEST-GIAM-GIA-2`, 9 phiên bản) và ảnh chụp màn hình máy thật:

| Ca | Kết quả |
| --- | --- |
| A2 Form giảm giá mở được; chỉ có Số tiền/Phần trăm, không có ô 0đ hay promo; lý do bắt buộc ≥ 5 ký tự | **PASS** (ảnh chụp form, lỗi lý do hiện khi trống) |
| B1 Giảm VND, giảm %, thay thế giá trị cũ | **PASS** (phiên bản 1–5, 7, 9) |
| B1 Gỡ giảm giá bằng giá trị 0 | **PASS** (phiên bản 6, 8: `PERCENT 0`) |
| Nút **Gỡ giảm giá** mới (nút chứ không nhập 0) | **Chưa xác nhận riêng** (cách gỡ nhập tay vẫn dùng được; DB không phân biệt được hai đường) |
| Nút chọn nhanh mức giảm + lý do | **PASS** (phiên bản 9: 20%, "Khách thân thiết") |
| Dashboard lỗi 503 ở ca thu ngân/khoản thu trên stack TEST | Đúng thiết kế stack CRUD (CashierShifts OFF) |
| B2 Giảm vượt tổng / 100% bị từ chối trên máy | **NOT RUN** |
| B2 Đổi món sau giảm giá yêu cầu review lại | **NOT RUN** (E2E cô lập đã PASS, chưa trên máy) |
| B3 Hủy cả đơn trước Bar (`TEST-HUY-DON-1`) | **PASS** trên máy thật: đơn `ORD-20261123-95425D` → `Cancelled`; `order_cancellation_operations` 1 dòng `COMPLETED`; Kitchen `order_cancellation_receipts` 1 dòng `CANCELLED`; ticket Kitchen `Cancelled`. Đơn còn lại `ORD-...2719C7` vẫn `Pending`, phiên bàn không bị đóng, không có Payment |
| B3 Hủy sau khi Bar đã nhận (`TEST-SAU-BAR`) phải bị từ chối | **PASS** trên máy thật: màn "Hủy / kiểm tra hủy đơn" của `ORD-20261123-A489E1` hiện "Đơn không đủ điều kiện hủy trực tiếp. Đơn đã pha, đã giao hoặc CupV1 cần quy trình được Bar/quản lý phê duyệt." và **không có nút gửi yêu cầu**, chỉ còn "Tải lại trạng thái". DB: đơn vẫn `Preparing`, không thêm dòng `order_cancellation_operations` hay receipt Kitchen (tổng vẫn 1, của ca trước). Ghi chú: câu thông báo nói "đã pha" dù trạng thái là Bar đã nhận (Preparing); chung chung nhưng đúng hướng, chưa đổi |
| B4 Mất ACK rồi thử lại cùng key (`TEST-HUY-DON-2`) | **NOT RUN** |
| B5 Sai quyền / sai chi nhánh, B6 background giữa lúc gửi | **NOT RUN** |
| A1, A3–A7 | **NOT RUN** (chưa mở menu ba chấm đầy đủ, màn hủy) |

Lỗi tìm thấy khi thử trên máy: `Duplicate keys` ở thẻ đăng nhập (đã sửa, xem trên). Bàn `TEST-GIAM-GIA-1` có một Bill UNPAID 70.000đ được tạo khi người dùng mở màn thanh toán; ca "giảm giá sau khi Bill đã chốt" chưa kiểm cụ thể.

## 6. Kết luận T2 (đợt thử 24/11/2026, đã đóng)

**Đã chạy và đạt trên máy thật (stack TEST disposable):** giảm giá % / VND và thay thế, gỡ bằng giá trị 0, nút chọn nhanh mức giảm + lý do, hủy cả đơn trước Bar (đủ bản ghi Ordering + Kitchen), hủy sau khi Bar nhận bị chặn ở màn hình và không có yêu cầu nào được tạo.

**Lỗi tìm thấy và sửa:** `Duplicate keys` ở thẻ đăng nhập (kèm màn đỏ). Có test hồi quy.

**Cải tiến đã làm theo yêu cầu người dùng:** nút Gỡ giảm giá, nút chọn nhanh mức giảm/lý do.

**Điểm dùng khó đã ghi, chưa đổi:** mục hủy đơn nằm trong menu ba chấm của từng lượt order, không có ở menu của cả bàn; câu thông báo từ chối nói "đã pha" cả khi Bar mới nhận.

**Còn NOT RUN trên máy** (đã PASS ở E2E cô lập, không tính là đã chạy trên máy): mất ACK/retry cùng key, sai quyền/chi nhánh, app xuống nền lúc gửi, giảm vượt tổng/100%, đổi món sau giảm giá, giảm giá khi PAID, ca "Bill đã chốt" (bàn `TEST-GIAM-GIA-1` có Bill UNPAID 70.000đ), hóa đơn K80 đã thanh toán có giảm giá, A1/A3–A7. Dashboard Reporting chưa kiểm vì `aicos-main-reporting` vẫn tắt (T4, chờ duyệt).

**Dọn dẹp:** tạo file `STOP`, runner xóa đúng 11 container + network TEST (0 còn lại); 22 container ban đầu giữ nguyên ID/tên, 9 container chính chạy liên tục. Xóa thư mục thông tin đăng nhập TEST trong `%TEMP%`, gỡ `adb reverse` cổng stack TEST (còn `8081`), cài lại app trỏ stack local. Docker local thật không bị sửa dữ liệu trong đợt này (ngoại trừ việc tách đơn S01 đã được duyệt riêng, xem T0).

## 8. Bật Reporting cho Dashboard (người dùng duyệt)

Thẻ "Khoản thu đã xác nhận" gọi `/api/v1/reporting/collections`; trước đó Reporting tắt nên Gateway trả 503.

| Bước | Kết quả |
| --- | --- |
| Trước khi bật | Container `aicos-main-reporting` Exited (từ 22/11); Gateway có route `reporting:8080`; `MigrateOnStartup=false`; DB `aicos_reporting` có 3 bảng: `collection_facts` 2 dòng, `order_facts` 16 dòng, `__ef_migrations_history` 2 dòng |
| Hành động | Chỉ `docker start aicos-main-reporting` (cùng image `dashboard-396b7e85...`, không recreate, không sửa env/DB/migration) |
| Sau khi bật | Container `running`, 0 restart; log: đăng ký nhận 5 sự kiện (`OrderCreated`, `PaymentSucceeded`, `PaymentRefunded`, `OrderCancelled`, `OrderCompleted`), 0 dòng lỗi; Gateway `GET /reporting/collections` không token → **401** (trước là 503), `/health/live` 200 |
| Dữ liệu | Số dòng 3 bảng Reporting **không đổi**. 9 container còn lại giữ nguyên, 0 restart |
| Dashboard trên điện thoại | **PASS (hiển thị)**: người dùng đăng nhập tài khoản thật; thẻ "Khoản thu đã xác nhận · Chi nhánh" kỳ 24/11–24/11 hiện **0đ**, Cash 0đ, QR 0đ, "0 giao dịch đã xác nhận" (hôm nay chưa có thu tiền); lỗi 503 đã hết. Thẻ "Tiền mặt dự kiến trong két" hiện 381.000đ (số của ca thu ngân, không phải của Reporting). **Chưa kiểm** số liệu khi chọn kỳ có giao dịch (04–17/11) và đối soát với Payments. **Cập nhật sau khi bật dispatcher Payments → Reporting:** thẻ kỳ 24/11 hiện **114.000đ** (Cash 114.000đ, QR 0đ), "2 giao dịch đã xác nhận" (ảnh chụp 10:59); khớp Payments: hai khoản 32.000đ (01:10) và 82.000đ (01:39) giờ địa phương = 114.000đ. Dashboard khớp dữ liệu thật cho kỳ này |

Lưu ý: Reporting hiện nhận sự kiện mới từ Redis; không phát lại sự kiện cũ. Số tiền thực thu hiện có trong Payments (4 giao dịch tiền mặt, 330.000đ, 04–17/11) có thể chưa khớp `collection_facts` (2 dòng): đối soát này chưa làm và không được ghi lại ledger cho khớp. Muốn tắt lại: `docker stop aicos-main-reporting`.

### Đối soát Reporting với Payments (chỉ đọc, không ghi)

| Nguồn | Số liệu |
| --- | --- |
| `payment.collection_outbox` | **12** sự kiện thu tiền mặt (04/11 → 23/11): **2 đã giao** (208.000đ ngày 04/11, 50.000đ ngày 06/11), **10 chưa giao** (17/11 → 23/11), tổng **536.000đ** |
| `reporting.collection_facts` | 2 dòng, khớp đúng 2 sự kiện đã giao |
| Kết luận | Reporting thiếu 10 khoản thu (536.000đ) vì dispatcher chuyển sự kiện của Payments **đang tắt có chủ đích** (`CashierShifts__DispatcherEnabled=false` ở payment). Không phải lỗi dữ liệu hay lỗi Flutter. Dashboard chọn kỳ 17–23/11 sẽ hiện 0đ cho đến khi dispatcher chạy |

Nhận sự kiện ở Reporting an toàn khi gửi lại: `POST /internal/collections` dùng machine auth, khóa chính `id`, gửi lại cùng nội dung là no-op, đổi nội dung → 409 `collections.identity_conflict`.

### Đã thực hiện (người dùng duyệt kế hoạch): bật dispatcher Payments → Reporting

| Bước | Kết quả |
| --- | --- |
| Backup trước khi đổi | `pg_dump -Fc` của `aicos_payment` và `aicos_reporting` ra `D:\ki9\sep490\backups\dispatcher-20261124-033950\` (ngoài Git, header PGDMP hợp lệ) |
| Điều kiện | Khóa máy `CashierShifts__MachineKey` ở Payments và Reporting trùng nhau (so băm, không in giá trị); `Services__Reporting__BaseUrl` có sẵn; `CashierShifts__Enabled=true`. Dispatcher chạy mỗi 10 giây, tối đa 100 khoản, chỉ đánh dấu đã giao khi Reporting trả đúng `EventId` |
| Hành động | Tạo lại **chỉ** container `aicos-main-payment`: cùng image (ID sha256 không đổi), cùng mạng/alias `payment`, cổng `127.0.0.1:5205`, nhãn, user, restart policy; env lấy từ container cũ, chỉ đổi `CashierShifts__DispatcherEnabled` `false → true`. Script kiểm tra tương đương cấu hình trước khi start và tự quay về bản cũ nếu lỗi (không phải dùng). File env tạm đã xóa. Container cũ giữ lại ở trạng thái dừng: `aicos-main-payment-before-dispatcher-f63b6864` |
| Kết quả | Outbox: **0 chưa giao / 12** (trước: 10/12). Reporting `collection_facts`: **12 dòng, 794.000đ** (= 258.000đ cũ + 536.000đ mới). `order_facts` (16) và `__ef_migrations_history` (2) không đổi. Payments và Reporting 0 cảnh báo/lỗi, 0 restart. Gateway: `/payments/cashier-shifts` và `/reporting/collections` không token → 401. 8 container còn lại không restart |
| Ngừng dịch vụ | Payments ngừng khoảng 7 giây trong lúc tạo lại |
| Chưa kiểm | Dashboard trên điện thoại với kỳ 17–23/11 (người dùng tự mở lại để xem); chưa đối chiếu từng khoản với ca thu ngân |

Hoàn tác: dừng và xóa `aicos-main-payment` rồi `docker rename aicos-main-payment-before-dispatcher-f63b6864 aicos-main-payment` và `docker start`. Dữ liệu Reporting đã nhận là sự kiện đúng nguồn, không cần xóa.

*(Nội dung bên dưới là gate đề xuất trước khi được duyệt, giữ để truy vết.)* **Gate đề xuất:** bật dispatcher ở Payments (đổi env `CashierShifts__DispatcherEnabled=true` nghĩa là tạo lại container Payments với cùng image/volume, giữ machine key và các flag khác); backup `aicos_payment` + `aicos_reporting` trước; kiểm `collection_facts` tăng đúng 10 dòng và tổng 536.000đ; rollback bằng đặt lại cờ `false`. Không tự POST thủ công, không ghi tay `collection_facts`.

### Hủy đơn thử ở bàn S01 trên dữ liệu thật + đóng phiên bị chặn (xác nhận T10)

Người dùng hủy đơn `ORD-20261124-9BBCC9` (ăn tại bàn, bàn S01, chưa thanh toán) lúc 04:13 UTC. DB: đơn `Cancelled`; `order_cancellation_operations` 1 dòng `COMPLETED` (version 3, hoàn tất sau 0,4 giây); Kitchen `order_cancellation_receipts` `CANCELLED`, phiếu `Cancelled`, không hold; 0 Payment; phiên `Open`. **Hủy cả đơn trước Bar trên dữ liệu thật: PASS** (lần thứ hai; lần đầu ở stack TEST).

Sau khi hủy, phiên S01 vẫn `Open` và app **đòi thanh toán trước khi đóng phiên**. Đây là chặn đã biết: phiên không còn khoản phải thu nhưng chưa có chứng từ thanh toán, nên guard đóng phiên từ chối; "đóng phiên không thu tiền sau khi hủy hết" (T10) **BLOCKED chờ chính sách** (không tạo Payment 0đ, không giả PAID). Không phải lỗi hủy đơn.

### Phát hiện thêm khi dọn đơn thử: đơn mang về không hủy được từ Mobile (theo thiết kế)

Người dùng không thấy mục hủy trong chi tiết đơn mang về. Đúng thiết kế: `OrderCancellationRules` chỉ nhận `OrderType.DineIn` có `TableSessionId`/`TableId`, đơn mang về trả `order.cancel_session_required`; tài liệu ghi "Chỉ Dine-in/WholeOrder". Mobile không hiện mục hủy cho đơn mang về. **Hủy đơn mang về chưa có luồng an toàn: BLOCKED chờ chính sách/contract riêng** (tương tự giảm giá Takeaway). Đơn thử mang về `ORD-20261124-6619D9` vì vậy vẫn `Pending`, chưa thanh toán, nằm trong hàng đợi Bar; không xóa trực tiếp trong DB.

## 7. Gate cần duyệt tiếp

1. Đối soát Dashboard với dữ liệu thật khi người dùng đăng nhập (T4); bật dispatcher Payments → Reporting theo gate ở mục 8. Workforce/Customer/AI vẫn tắt.
2. Commit/push: Mobile (`login_form_card.dart`, `session_discount_form.dart`, các test mới) và Backend (`--device-hold`, preflight runner) đều **chưa commit**; chờ yêu cầu Git riêng. Backend PR #50 giữ mở.
3. Muốn chạy nốt các ca NOT RUN trên máy: dựng lại stack TEST bằng `node scripts/tests/session-billing-stack.mjs --crud --device-hold` (chỉ vài phút, bàn TEST được tạo mới).
