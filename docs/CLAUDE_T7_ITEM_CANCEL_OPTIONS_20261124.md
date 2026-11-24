# T7 — Hủy từng ly và sửa món đã gửi: lựa chọn để duyệt (24/11/2026)

Trạng thái: **người dùng chọn Hướng 2 và duyệt thiết kế (24/11/2026); code + test xong, đã áp migration, đổi ảnh, bật cờ và thử trên máy thật: hủy bớt 1 Americano thành công (mục 3d), qua hai lỗi thật đã sửa.** Sửa món đã gửi: người dùng đồng ý "hủy bớt dòng cũ + gọi lại ở lượt mới theo giá menu hiện tại" (không cần API mới). Nguồn: `TABLE_CRUD_REMAINING_CONTRACTS_FOR_APPROVAL.md` (Backend, mục A và B), `CLAUDE_T4_RUNTIME_PARITY_20261124.md`, hiện trạng source.

## 1. Hiện trạng

- Đã có và đang chạy thật: **hủy cả đơn trước khi lên Bar** (Dine-in, WholeOrder), có hoàn tất đồng bộ Kitchen, ghi lý do và audit. Giảm giá thủ công theo phiên cũng chạy.
- Đề xuất hủy từng ly (mục A của tài liệu hợp đồng) hoạt động theo **CupId**: Kitchen giữ/chốt/hủy (reserve/commit/abort) từng ly, Ordering ghi bản sửa manifest và số lượng hiệu lực. Kitchen **chưa có trạng thái "ly đã hủy"** (Review là nghi ngờ người cầm ly, không phải hủy); không được xóa ly khỏi manifest bất biến.
- **Phụ thuộc quan trọng:** CupId chỉ tồn tại khi tính năng Cup/Serving bật. Theo T4, `CupServing__*` đang **TẮT** ở Docker local và việc bật nó là T5 (chờ chính sách TTL/quyền Manager). Nên hủy theo CupId **không thể chạy thật** cho đến khi T5 được duyệt và bật.
- Sửa món đã gửi: đề xuất "hủy một đơn vị đủ điều kiện + tạo ly thay thế có CupId mới", chưa có quy tắc giá/lượt gọi/bồi hoàn khi lỗi giữa chừng. Hiện chỉ được sửa giỏ chưa gửi.

## 2. Ba hướng

**Hướng 1 — Đúng đề xuất: hủy theo CupId (trước Bar).**
Cashier/Manager hủy một hoặc vài ly trong nhiều ly giống nhau, trước khi Bar nhận. API GET eligibility / POST hủy các CupId kèm version / GET + retry operation. Cần: trạng thái cancelled-marker + revision ở Kitchen, manifest amendment ở Ordering, loại ly đã hủy khỏi Bill quote, giảm giá phải review lại. Code và test làm được ngay (HTTP/InMemory), nhưng **chưa triển khai thật được** cho đến khi T5 bật Cup. Khối lượng lớn: Ordering + Kitchen + Payments (quote) + migration + Mobile.

**Hướng 2 — Hủy theo dòng món, không cần Cup (đề xuất mới của mình, chưa có trong tài liệu duyệt).**
Hủy một dòng món hoặc bớt số lượng của đơn **chưa lên Bar**, dựa trên cơ chế hủy cả đơn đã chạy (cùng quy tắc, cùng audit, cùng Kitchen ACK), nhưng áp lên từng dòng/số lượng. Chạy thật được ngay vì không cần CupId. Nhược: phải thiết kế riêng (chưa được duyệt), bản sửa manifest/quote vẫn cần làm; khi Cup bật sau này phải nối với hủy theo CupId để không có hai cách hủy mâu thuẫn.

**Hướng 3 — Chưa làm T7, đi T5 trước.**
Duyệt chính sách TTL/cadence và quyền Manager để bật Cup/Serving, sau đó hủy theo CupId (Hướng 1) mới có ý nghĩa. Ít rủi ro nhất về thứ tự, nhưng chậm.

## 3. Sửa món đã gửi (quyết định riêng, chưa chặn Hướng 1/2)

Đề xuất: hủy một đơn vị đủ điều kiện rồi tạo ly thay thế có CupId mới, giữ nguyên lịch sử. Cần bạn chốt: giá thay thế là **giá gốc** hay **giá menu hiện tại**; thay thế là lượt gọi mới hay cùng lượt; nếu hủy xong mà tạo ly mới thất bại thì làm gì (bồi hoàn/thử lại). Đến khi chốt, chỉ sửa giỏ chưa gửi.

## 3b. Người dùng chọn Hướng 2 (24/11/2026) — thiết kế đề xuất, chờ duyệt trước khi viết code

Căn cứ source: hủy cả đơn hiện tại (Ordering `OrderCancellation*`, Kitchen `OrderCancellation`) chạy máy trạng thái `QUEUED → RESERVED → APPLIED → COMPLETED` (Kitchen `HELD → CANCELLED`), có fingerprint đơn, khóa theo đơn rồi theo bàn, retry theo operation, chặn ghi vào ticket khi `HELD`. Quote hóa đơn (`SessionBillQuotes`) lấy dòng từ `OrderItem.Quantity/UnitPrice` của các đơn chưa void, nên mọi nơi đọc (quote, phiếu, báo cáo, Mobile) đều dùng `Quantity`.

**Đề xuất** (cùng điều kiện đủ như hủy cả đơn: Dine-in, WholeOrder, chưa lên Bar, phiên mở, chưa trả/chưa freeze, không khuyến mãi/voucher, không chuyển bàn dở):

1. **Hành vi:** Cashier/Manager chọn một dòng món và số lượng cần hủy (từ 1 đến còn lại). Không cho hủy hết mọi dòng bằng đường này: phần còn lại bằng 0 thì báo `order.cancel_all_lines_use_order_cancel` và dùng luồng hủy cả đơn đã có (một đường duy nhất để hủy toàn bộ, kể cả đóng phiên không thu tiền).
2. **Dữ liệu:** giảm `Quantity` tại chỗ (hiệu lực) và ghi `OriginalQuantity` (nullable, đặt một lần ở lần giảm đầu) để hiển thị "đã hủy 1/3". Ảnh chụp trước/sau nằm trong bản ghi operation (bất biến). Cách này giữ nguyên quote, phiếu, báo cáo, Mobile đang đọc `Quantity`, không phải sửa nhiều nơi. Dòng không bị xóa khỏi lịch sử vì còn `OriginalQuantity` và snapshot.
3. **Giao thức:** dùng lại bảng/giao thức hủy đơn: thêm cột nullable `scope` (`ORDER|LINES`) và `lines_json` vào `order_cancellation_operations` (Ordering) và vào bảng receipt của Kitchen. Kitchen giữ (HELD) cả ticket như hiện nay (chặn nhận/in/pha), khi commit thì giảm `KitchenTicketItem.Quantity` tương ứng trong cùng giao dịch với receipt; Ordering áp thay đổi chỉ sau bằng chứng HELD, rồi chờ ACK `CANCELLED`. Timeout/mất mạng **không** nhả HELD.
4. **API (Ordering, thêm mới, tên tạm):** `GET /api/v1/orders/{id}/line-cancellation` (dòng đủ điều kiện, số lượng tối đa, fingerprint, lý do bị chặn), `POST` cùng đường dẫn `{expectedSessionId, expectedFingerprint, lines:[{itemId, quantity}], reason}` + `Idempotency-Key`, `POST .../{operationId}/retry`. Quyền, kiểm tài khoản `/auth/me`, cờ riêng (mặc định tắt).
5. **Tiền:** Bill quote tính lại theo `Quantity` hiệu lực, vì thế phần bị hủy không còn trong nợ. Giảm giá thủ công của phiên chuyển sang `reviewRequired` (cơ chế có sẵn), không tự đặt phần trăm mới. Bill đã PAID/đã freeze thì không cho hủy.
6. **Mobile:** ở chi tiết đơn, mỗi dòng món có nút "Hủy bớt": chọn số lượng, nhập lý do (có gợi ý nhanh như hủy đơn), xác nhận, hiện trạng thái đang chờ/thử lại; không xóa dòng ở máy như thể đã thành công.
7. **Migration (cộng thêm, nullable):** Ordering `order_items.original_quantity`, `order_cancellation_operations.scope/lines_json`; Kitchen receipt `scope/lines_json`. Áp theo quy trình đã dùng (backup, SQL sinh offline, kiểm tra).
8. **Test:** hủy một phần trong nhiều ly giống nhau; vượt số lượng; fingerprint cũ; Bar nhận chạy đua; mất ACK reserve/commit; hai thu ngân; thử lại; Bill quote đúng sau hủy và giảm giá cần xem lại; hủy hết dòng bị từ chối; khuyến mãi/đã trả/đã freeze bị chặn; luồng cũ (hủy cả đơn, Web cũ) không đổi.

**Sửa món đã gửi bằng cách ghép sẵn có (không cần API mới):** hủy bớt dòng cũ + gọi thêm món đúng ý ở **lượt gọi mới** theo **giá menu hiện tại** (đúng hành vi thêm lượt hiện có). Lịch sử: lượt cũ giữ `OriginalQuantity`, lượt mới tự có mã đơn riêng. Không viết lại ly đã nhận/đang pha. Nếu hủy xong mà gọi thêm thất bại thì đơn vẫn nhất quán (chỉ thiếu món), nhân viên gọi lại.

**Rủi ro/giới hạn:** (a) giảm `Quantity` tại chỗ chỉ phù hợp vì đơn chưa lên Bar; khi Cup/Serving bật (T5), đơn Cup sẽ vẫn bị từ chối `order.cup_cancellation_required` cho đến khi có hủy theo CupId; (b) Kitchen ticket chưa tồn tại thì giữ trạng thái chờ như hủy cả đơn (phụ thuộc admission recovery); (c) báo cáo/Reporting đọc đơn đã hoàn tất có thể lệch nếu một đơn đã vào Reporting trước khi hủy bớt, nhưng đơn Dine-in chưa trả thì chưa vào Reporting (cần kiểm tra khi viết); (d) chưa có bằng chứng PostgreSQL/Gateway/máy thật cho đến khi làm.

## 3c. Đã làm theo thiết kế được duyệt (source + test)

**Backend** (cờ `OrderLineCancellation:Enabled` mặc định `false`; còn cần `OrderCancellation:Enabled/GuardEnabled` và Billing machine key như hủy cả đơn):

- Hợp đồng: `CancelLine(ItemId, ProductId, Note, BeforeQuantity, CancelQuantity)` và `CancellationReservation.Lines` tùy chọn, **bỏ qua khi null** nên mã băm của thao tác hủy cả đơn không đổi.
- Ordering: `OrderItem.OriginalQuantity` + `CancelQuantity`; `Order.CancelLines` (giảm tại chỗ; hủy cả dòng thì dòng bị xóa, lịch sử nằm ở snapshot trước/sau của operation; không cho hủy hết mọi đơn vị: `order.cancel_all_lines_use_order_cancel`); `order_cancellation_operations.scope/lines_json`; dispatcher chung (RESERVED áp `CancelLines`, kiểm lại số lượng đúng `BeforeQuantity`, nếu lệch thì ABORTING); khi xong chỉ báo "LinesCancelled" (không phát sự kiện hủy đơn). API `GET/POST /api/v1/orders/{id}/line-cancellation`; thử lại dùng `POST /{id}/cancellation/{operationId}/retry` sẵn có. `CancellationOperationView` thêm `scope`.
- Kitchen: tái dùng `/internal/order-cancellations/*`; khóa dòng ticket bằng (ProductId, Note) với tổng số lượng phải khớp `BeforeQuantity` (Note đúng là ghi chú Kitchen đã nhận khi tạo ticket); lệch → `REJECTED` `order.cancel_lines_stale`; commit giảm/xóa dòng ticket cùng giao dịch với biên nhận. `order_cancellation_receipts.scope/lines_json`.
- Tiền: quote đọc `Quantity` hiệu lực nên giảm đúng; vân tay Bill đổi nên "giảm giá cần xem lại" tự bật (cơ chế sẵn có).
- Migration (cộng thêm, nullable/default): Ordering `20261124140123_OrderingLineCancellation` (`order_items.original_quantity`, `scope`, `lines_json`), Kitchen `20261124140131_KitchenLineCancellation` (`scope`, `lines_json`). Sinh offline, **chưa áp**. Thứ tự rollout: áp migration trước, rồi đổi ảnh Ordering + Kitchen, rồi bật cờ.
- Test `LineCancellationTests` (14): hủy bớt giữ đơn và đổi đồng thời đơn/ticket/Bill; hủy cả dòng; replay idempotent và cùng khóa khác nội dung → 409 (test bắt được lỗi băm tuple trước đó); không cho hủy hết; số lượng ngoài khoảng/dòng lạ/trùng; Bar đã pha → REJECTED không đổi gì; ticket lệch → REJECTED `order.cancel_lines_stale`; Kitchen offline → chờ, chặn thu tiền, thử lại đúng operation; fingerprint cũ/lý do trống/khuyến mãi; đã trả; hủy cả đơn vẫn chạy sau khi hủy bớt; quyền + tài khoản còn hiệu lực; cờ tắt → 503. Toàn bộ `AICOS.Services.IntegrationTests`: **788 PASS / 69 SKIP / 0 FAIL** (trước: 774). HTTP TestServer + EF InMemory, **không phải PostgreSQL/Gateway E2E**.

**Mobile**: màn "Hủy bớt món" (`MainOrderLineCancellationScreen`) mở từ màn "Hủy / kiểm tra hủy đơn": mỗi dòng có nút −/+ chọn số lượng hủy, gợi ý lý do nhanh, hộp xác nhận tóm tắt, trạng thái chờ + "Kiểm tra / tiếp tục yêu cầu cũ" (cùng khóa yêu cầu khi mất phản hồi). `OrderCancellationOperation` có `scope`; màn hủy cả đơn không còn coi "hủy bớt xong" là đã hủy cả đơn. Test `order_line_cancellation_test.dart` (18). Analyzer 0 issues; toàn bộ test Mobile **806 PASS / 10 SKIP / 0 FAIL** (trước: 788).

**Chưa làm / chưa kiểm tra:** áp migration, build/chạy ảnh, bật cờ, thử máy thật; PostgreSQL/Gateway E2E (hủy chạy đua với Bar nhận, kill process); báo cáo (Reporting) với đơn đã hủy bớt (đơn Dine-in chưa trả chưa vào Reporting, cần kiểm khi thử thật); đơn Cup (T5) vẫn bị từ chối `order.cup_cancellation_required`.

## 3d. Triển khai và thử trên máy thật (người dùng duyệt kế hoạch; Claude thao tác điện thoại theo yêu cầu "bạn thao tác luôn cho tôi")

| Bước | Kết quả |
| --- | --- |
| Backup | `pg_dump -Fc` `aicos_ordering` (18 bảng dữ liệu) và `aicos_kitchen` (13 bảng) ra `D:\ki9\sep490\backups\linecancel-20261124-211744\` (header PGDMP hợp lệ), kèm hai file SQL đã áp (SHA256 Ordering `F0E6F2C6…38D6`, Kitchen `AE9AA5D6…2E7E`) |
| Migration | Áp bằng `psql` mỗi DB một transaction từ SQL do `dotnet ef migrations script` sinh offline: Ordering thêm `order_items.original_quantity`, `order_cancellation_operations.scope` (NOT NULL DEFAULT 'ORDER') và `lines_json`; Kitchen thêm `order_cancellation_receipts.scope/lines_json`. Kiểm lại: cột đúng kiểu, history đúng, dòng cũ mang `scope='ORDER'`, số đơn/dòng không đổi |
| Ảnh/cờ | Ban đầu `linecancel-20261124-f292635e` (Ordering+Kitchen), sau hai bản sửa dưới đây là `aicos-main/order:linecancel2-20261124-b50a6a79` và `aicos-main/kitchen:linecancel2-20261124-edf9ce93`; `OrderLineCancellation__Enabled` đã bật, mọi cờ trước đó giữ nguyên; các container trước đó được giữ lại (`…-before-linecancel…`) |
| App | Cài lại bản có màn "Hủy bớt món" |
| Đơn thử | Tạo qua app ở bàn **S02** (2 Americano + 1 Bạc xỉu, 96.000đ): `ORD-20261124-0F09F3` (`8abb5657…`), Pending, chưa thanh toán, ticket Bar Pending 2 + 1 |
| Lần 1 | Bấm hủy bớt 1 Americano: **bị từ chối an toàn** `order.cancel_lines_stale`, đơn và ticket không đổi |
| Nguyên nhân (lỗi thật, chỉ lộ ra với dữ liệu thật) | Ghi chú dòng Ordering gửi là `M, Bình thường, 100%` còn ticket Bar lưu `M, 100%, Bình thường`: cùng tùy chọn nhưng khác **thứ tự** (EF nạp tùy chọn theo thứ tự khác lúc tạo). Test InMemory không có tùy chọn nên không bắt được |
| Sửa 1 | Kitchen so khớp ghi chú không phụ thuộc thứ tự (`KitchenTicket.NoteKey`: tách theo `,` và `|`, sắp xếp rồi so), vẫn bắt buộc tổng số lượng khớp `BeforeQuantity`. Thêm test 7 trường hợp |
| Lỗi thứ hai | Sau lần từ chối `lines_stale`, màn hình **không cho thử lại** (Backend coi mọi `REJECTED` là vĩnh viễn) |
| Sửa 2 | `OrderCancellationRules.RejectionBlocks`: từ chối `order.cancel_lines_stale` không chặn yêu cầu mới (cả hủy bớt lẫn hủy cả đơn); từ chối vì Bar đã nhận vẫn chặn. Thêm 2 test |
| Lần 2 (sau sửa) | Hủy bớt 1 Americano, lý do "Khách đổi ý", xác nhận: **COMPLETED**. Database: đơn vẫn `Pending/Unpaid`; Americano `quantity 2 → 1`, `original_quantity 2`; Bạc xỉu 1; tổng hiệu lực **64.000đ** (96.000 − 32.000); ticket Bar vẫn Pending, Americano 1 + Bạc xỉu 1; thao tác `LINES` `REJECTED` rồi `COMPLETED`; biên nhận Kitchen `REJECTED` rồi `CANCELLED`; Payments vẫn 8 Bill/4 Payment; không lỗi trong log |

**Phát hiện khác (chưa sửa, ghi lại):**
- Màn "Gọi thêm món" ở bàn **đã có phiên** (thử ở S01) hiện "0 khách hiện tại" và Backend từ chối gửi: "Số khách phải lớn hơn 0". Đơn không được tạo. Tạo đơn ở bàn trống (hỏi số khách) chạy bình thường. Là lỗi của app, không thuộc T7.
- Menu đơn vẫn còn mục "Hủy món · Backend chưa hỗ trợ"; tính năng mới chỉ vào được qua "Hủy / kiểm tra hủy đơn → Hủy bớt món". Nên nối mục "Hủy món" vào màn mới.

**Chưa kiểm tra:** hủy cả một dòng khi còn dòng khác, và kịch bản Bar nhận đúng lúc đang hủy, trên dữ liệu thật; quote/hóa đơn đọc trực tiếp (chỉ đối chiếu tổng qua database); PostgreSQL/Gateway E2E tự động.

## 3e. Hai việc nhỏ sau khi thử máy thật (Mobile, đã có test)

- **Nối menu đơn:** mục "Hủy món · Backend chưa hỗ trợ" nay thành **"Hủy bớt món (Bar chưa nhận)"** và mở thẳng màn "Hủy bớt món" khi tài khoản là quầy (`onCancelItems`, giống cách "Hủy / kiểm tra hủy đơn" được nối). Tài khoản không phải quầy và chế độ Demo giữ nguyên hành vi cũ.
- **Lỗi "Gọi thêm món" báo 0 khách:** nguyên nhân là `CreateOrderScreen.main` dựng bàn bằng `MainDiningTable.presentation()` mà bàn từ sơ đồ không có số khách (mặc định 0), trong khi chi tiết bàn đã đọc đúng số khách từ ghi chú đơn ("1 người"). Sửa: `presentation({guestCount})` và `CreateOrderScreen.main(knownGuestCount)`, chi tiết bàn truyền số khách đã biết (chỉ khi > 0; không bao giờ suy từ số ghế). Không có số khách thật thì app vẫn từ chối như cũ.
- Test mới `order_menu_wiring_test.dart` (3): menu mở màn mới và không gửi lệnh nào; "Gọi thêm món" hiện đúng số khách (đã kiểm: **test đỏ khi bỏ bản sửa**, xanh khi có); `presentation` giữ số khách và không tự bịa. Analyzer 0 issues; toàn bộ test Mobile **809 PASS / 10 SKIP / 0 FAIL**.
- **Đã xem trên điện thoại (22:05–22:06, chỉ xem, không gửi đơn; số đơn trong database giữ 22):** "Gọi thêm món" ở S01 hiện **"1 khách hiện tại"** (trước là 0); menu đơn ở S02 có **"Hủy bớt món (Bar chưa nhận)"** bấm được và mở màn "Hủy bớt món", hiện đúng "Còn 1 (đã hủy bớt từ 2)" và trạng thái "Đã hủy bớt món và cập nhật phiếu Bar" của lần hủy trước; thẻ đơn S02 hiện Americano ×1.
- **Quan sát chưa sửa:** ngay sau khi cài đè app đang chạy, màn hình đỏ `Failed assertion ... _dependents.isEmpty` xuất hiện; log cho thấy `operational_refresh_scope.dart` gọi `ModalRoute.of(context)` từ bộ đếm giờ khi widget đã bị hủy kích hoạt ("Looking up a deactivated widget's ancestor is unsafe"). Khởi động lại sạch thì bình thường. **Đã sửa sau đó:** tái hiện được bằng test (chuyển widget có khóa giữa hai nơi trong cùng một khung hình rồi kích hoạt làm mới lúc nó đang bị hủy kích hoạt), test đỏ với đúng lỗi "Looking up a deactivated widget's ancestor is unsafe" trên code cũ; `_OperationalRefreshState` giờ theo dõi `deactivate/activate` và bỏ qua yêu cầu làm mới khi chưa active. Test mới `operational_refresh_scope_deactivated_test.dart` (1; file test cũ `operational_refresh_scope_test.dart` giữ nguyên, lúc đầu mình lỡ ghi đè nó rồi đã khôi phục từ Git). Toàn bộ test Mobile **810 PASS / 10 SKIP / 0 FAIL**, analyzer 0. Chưa xem lại việc cài đè app đang chạy trên điện thoại.

## 4. Không thay đổi trong mọi hướng

Không sửa Bill đã PAID, không đặt lại món đã pha/giao, không mở quyền Barista chỉnh giá, không tự thu hồi ly khi mất mạng/timeout. Hủy sau khi Bar nhận (accepted/carrying/served) không nằm trong MVP, cần quy trình Manager/Bar riêng.
