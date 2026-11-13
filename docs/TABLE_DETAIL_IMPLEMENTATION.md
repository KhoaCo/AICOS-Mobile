# Chi tiết bàn AICOS Staff

## Đối soát trên màn Bill — 2026-11-13

Màn Bill thêm Kiểm tra giao dịch qua API settlement GET hiện có, với scope phiên/
Order, concurrency giới hạn và cảnh báo Pending/đối soát/thiếu dữ liệu. Đây là
advisory snapshot, không xác nhận Bill PAID hoặc cho phép close; giữ nguyên UI
Chi tiết bàn và guard một phiên/một Bill. Audit mới phát hiện auto-close theo
Paid trong source Backend: xem [SESSION_BILL_BACKEND_AUDIT.md](SESSION_BILL_BACKEND_AUDIT.md).


## Khung món và số lượng — 2026-11-13

Bill và Chi tiết bàn dùng chung OrderItemTile mới: từng món có khung viền riêng,
số thứ tự và tên đầy đủ, phần tùy chỉnh/ghi chú riêng, bảng ba cột **Số lượng –
Đơn giá – Thành tiền**. Hàng giá trị thẳng nhau kể cả khi nhãn xuống dòng ở chữ
lớn. Giá và quantity vẫn là snapshot đã đặt; khung này chỉ hiển thị, không tự sửa
đơn. Các món cùng tên khác tùy chỉnh không bị gộp. Kết quả kiểm tra tại mục cùng
ngày trong IMPLEMENTATION_LOG.md.


## Hóa đơn phiên bàn theo ảnh riêng — 2026-11-13

Nâng cấp chính `SessionBillDetailScreen` đã có; không tạo màn hình hóa đơn trùng.
Chi tiết triển khai tại [BILLING_PAYMENT_IMPLEMENTATION.md](BILLING_PAYMENT_IMPLEMENTATION.md).

- Xem hóa đơn/Thanh toán từ Chi tiết bàn vẫn truyền đúng phiên, refresh khi mở và
  khi quay lại; không tạo bill. Màn Bill có thông tin bàn, tổng hợp các đơn dạng
  hàng ngắn, danh sách món phẳng giữ tùy chỉnh, chi tiết tiền, chọn Cash/QR và
  thanh ba nút cố định.
- Order trong Bill mở đúng MainOrderDetailScreen bằng real orderId; Demo giữ sheet
  chi tiết hiện có. Bấm lặp được chặn, trước khi mở đọc lại và kiểm tra phiên/đơn.
- Thay MainSessionBillCard cũ bằng các widget billing nhỏ. OrderItemTile được tách
  từ OrderRoundCard và tái sử dụng, không sao chép UI món sang Bill.
- Bản xem trước tạm tính đọc lại dữ liệu trước mở, khóa vào snapshot của phiên,
  không có dòng Còn phải thu. Không gửi máy in/không đánh dấu in thành công.
- Trạng thái payment vẫn Chưa xác minh vì chưa có Payments Bill contract;
  tiền mặt/QR theo Bill, in chính thức và đóng phiên vẫn BLOCKED. Chọn phương thức
  chỉ đổi lựa chọn UI, không tạo giao dịch hoặc QR giả.


## Bố cục theo ảnh tham khảo — 2026-11-13

Đây là cập nhật mới nhất, thay phần bố cục/điều hướng trong mục nâng cấp trước.
Tái sử dụng màn Chi tiết bàn chung cho Demo và API, không tạo bản sao màn hình.

- Card thông tin nền surfaceContainerLowest: icon bàn, tên/khu vực, sessionId thật
  có thể chọn/copy, trạng thái và bốn ô bắt đầu/thời lượng/khách/nhân viên.
  Không rút gọn UUID thành mã phiên giả; nhân viên phụ trách chỉ hiện nếu có dữ liệu,
  tách biệt tên người gọi món trên từng order.
- Stepper ngang `Mở phiên → Gọi món → Phục vụ → Thanh toán → Đóng phiên` và
  đường nối trung tính. Mỗi mốc có bằng chứng riêng: thanh toán không làm phục vụ
  hoặc đóng phiên thành hoàn thành. Thiếu dữ liệu thì trung tính. `paymentVerified`
  mặc định false; aggregate paid/due của Ordering không đủ xác nhận Payments Bill.
- SegmentedButton dùng theme sẵn có: Đơn hàng / Đã phục vụ / Lịch sử.
  Tab đơn giữ card/menu/tùy chỉnh và API serving; các lượt sau lượt đầu mặc định
  thu gọn, người dùng mở được và lựa chọn không bị reset khi refresh.
- Đã phục vụ chỉ nhận item `statusKnown && served`, giữ nguyên từng dòng tùy chỉnh,
  không gộp các ly khác đường/đá/topping. Không đánh dấu cả order đã phục vụ nếu
  số lượng thiếu hoặc còn item chưa giao/chưa rõ trạng thái.
- Lịch sử đọc các timestamp có thật: startedAt của phiên, createdAtUtc/readyAtUtc/
  deliveredAtUtc của order. Sắp theo DateTime đầy đủ (không sort chuỗi giờ qua đêm).
  Đây là mốc từ dữ liệu snapshot, chưa phải audit log đầy đủ; không dựng sự kiện
  gửi Bar/thanh toán/đóng phiên khi không có timestamp.
- Card Tổng phiên bàn: tổng món hoạt động, tạm tính, giảm giá, tổng thanh toán.
  Giá Order được giữ nguyên snapshot; số tổng API dùng từ aggregate theo sessionId.
  Tạm tính/giảm giá chưa có thì hiện chưa có dữ liệu, không tự tính hoặc gán 0.
- Thanh thao tác cố định: Gọi thêm món / Xem hóa đơn / Thanh toán theo quyền và
  phiên hiện tại. Nút tự giãn chiều cao khi tăng chữ, không dùng width âm hoặc
  ép scale text để che overflow. Các thao tác đang tải/lỗi bị chặn như trước.
- Xem hóa đơn và Thanh toán mở chung `SessionBillDetailScreen`, truyền repository
  và ý định mở thanh toán. Route refresh khi vào, có polling/kéo tải lại, kiểm tra
  phiên không đổi. Không tạo bill hay payment khi điều hướng; bấm lặp bị chặn.
  Nếu phiên đổi, không hiển thị lại bill/controls của phiên mới dưới định danh cũ.
- Cash/QR và in hóa đơn chính thức vẫn **BLOCKED** bởi API đã ghi ở mục dưới.
  Chỉ tại màn hóa đơn mới hiển thị phần thanh toán/in theo quyền; không đặt công
  cụ này trong Table Detail. Nút Thanh toán dẫn tới màn xem/kiểm tra, chưa thu tiền.
  Demo có nút Công cụ bill Demo để giữ thao tác mô phỏng cũ, có banner rõ ràng;
  không dùng mô hình bill theo lượt Demo làm bằng chứng hỗ trợ bill phiên thật.
- API AppBar chỉ liệt kê thao tác đã được adapter hỗ trợ (hiện Chuyển bàn),
  không bày các mục chưa kết nối. Người không có quyền thao tác bàn không thấy menu.

Widget mới: `table_session_progress.dart`, `table_session_tabs.dart`,
`table_served_items.dart`, `table_session_history.dart`; màn riêng mới duy nhất
`screens/session_bill_detail_screen.dart`. Tái sử dụng OrderRoundCard,
TableInformationCard, TableTotalCard, TableDetailActionBar, MainSessionBillCard,
OperationalRefreshScope và adapter/state management hiện có. Widget overview cũ
không còn dùng được thay bằng stepper, không giữ hai khối trùng trách nhiệm.

Kiểm thử mới `test/table_detail_reference_layout_test.dart`: prepayment độc lập
serving/close, aggregate không xác minh không bật mốc paid, món giao một phần,
history không bịa sự kiện, quyền chỉ đọc, tabs/điều hướng/đổi phiên ở 360/393/430px
và chữ 1.3x. Bộ test cũ còn kiểm tra chữ 1.4x. Kết quả chạy cuối **252 PASS / 0 FAIL**,
analyzer **0 issues**, formatter/diff check sạch. Đây là widget/MockClient/fake
transport, chưa kiểm tra thiết bị hoặc E2E Backend thật trong task này. Chi tiết tại
[IMPLEMENTATION_LOG.md](IMPLEMENTATION_LOG.md). Không sửa Backend/database/migration.


## Cập nhật 2026-11-13 — Chi tiết theo phiên, Backend main

**Trạng thái: PARTIAL.** Phần dưới mục này là lịch sử Demo; các bill theo lượt,
in và thanh toán Demo không chứng minh Payments Backend hỗ trợ bill theo phiên.

### Đã triển khai

- Giữ theme nâu AICOS, Be Vietnam Pro/Space Grotesk, AppBar, thông tin bàn,
  card lượt gọi, menu chi tiết và thanh thao tác chung với Demo. Không tạo screen trùng.
- Hiển thị sessionId thật, thời gian sử dụng tính từ thời điểm mở phiên, khách từ
  ghi chú hợp lệ mới nhất; không dùng sức chứa bàn thay số khách, không suy diễn
  người tạo đơn là nhân viên phụ trách bàn.
- Tổng quan phiên, lượt gọi thu gọn/mở rộng; nguồn nhân viên/khách QR khi DTO có
  bằng chứng, người gọi từ Identity, thời gian, size/đường/đá/topping/ghi chú,
  đơn giá/thành tiền. Ảnh HTTP(S) optional, lỗi ảnh dùng icon hiện có.
- Tiến độ từng món chưa được DTO cung cấp đầy đủ thì hiển thị chưa có dữ liệu;
  không biến `Completed` hoặc `Paid` thành đã phục vụ. Tổng quan hiển thị `—`
  nếu không đủ tiến độ, không lấy trạng thái toàn order giả làm trạng thái từng ly.
- Gọi thêm món xác minh lại phiên trước điều hướng, giữ expectedSessionId;
  chặn bấm mở nhiều lần, bàn không có phiên không được gọi thêm vào phiên giả.
- WholeOrder Ready có nút xác nhận đã phục vụ, hộp thoại/busy, refresh trước ghi,
  kiểm tra phiên/bàn/chi nhánh/quyền. Backend xác nhận mới báo thành công;
  mất phản hồi phải đọc lại, không tự replay mutation. Không yêu cầu đã trả tiền.
- CupV1 mở luồng từng ly hiện có, không gọi legacy deliver để bỏ qua claim.
- Xem tổng hợp `total/paid/due` từ session-bill API, không cộng lại card để suy ra
  tiền phải thu. Sheet hóa đơn lắng nghe refresh, dữ liệu thiếu/lỗi hiện chưa có dữ liệu.
- API mode chặn thu tiền riêng từng DineIn Order ở cả eligibility, prepare và record.
  Takeaway giữ luồng tiền mặt hiện có. Không tự xác nhận QR.
- Tái sử dụng OperationalRefreshScope: refresh 15 giây, kéo xuống, resume;
  chỉ tải khi route hiện và không có lượt tải đang chạy.
- Thêm SignalR client `signalr_netcore` 1.4.4: `/hubs/kitchen`, `JoinPosGroup(branchId)`,
  nghe `TicketStatusChanged`/`OrderReadyForPickup` để tải lại REST, debounce 250ms.
  Reconnect phải join lại; fallback polling khi lỗi, ngắt transport khi background/dispose,
  thử kết nối lại định kỳ 30 giây. Token lấy từ Identity trong RAM, dùng chung refresh,
  không log payload/token. Không dùng hub khách `/hubs/orders` bằng JWT Staff.
  Dependency sử dụng theo [tài liệu package](https://pub.dev/packages/signalr_netcore).

### Quyền và API thực tế

- Identity main hiện trả một `role`. Mobile nhận thêm optional `roles` và xét hợp
  quyền canonical Cashier/Barista/BranchManager/BrandAdmin; không tự cấp quyền quản lý.
  Cashier đã làm được counter và phục vụ theo API hiện có. `SERVER`/`CASHIER` viết
  hoa trong master prompt chưa phải mã role Backend; không tự ánh xạ để cấp quyền.
- GET `/api/v1/orders/qr/sessions?branchId=...` và
  `/api/v1/orders/qr/sessions/{sessionId}/bill` được tái sử dụng; kiểm tra sessionId
  response trước khi cho thao tác phục vụ. Tổng hợp này thuộc Ordering, chưa phải
  một Payments Bill đã phát hành.
- GET Order/bàn/Identity display-names và POST `/api/v1/orders/{orderId}/deliver`
  giữ nguyên contract. SignalR JoinPosGroup chỉ đăng ký nhóm, không ghi dữ liệu nghiệp vụ.
- Không sửa source Backend, public API, Identity assignment, schema hoặc migrations.

### Blocker cần xử lý riêng

| Hạng mục | Trạng thái / lý do |
| --- | --- |
| Payments Bill duy nhất/session; Cash/QR theo Bill | BLOCKED: main chưa có API bill/session mutation phù hợp. Hai nút được disable, có lý do |
| Mã/trạng thái Bill, subtotal/discount, in bill | BLOCKED: session aggregate chưa cung cấp hợp đồng chính thức; không bịa mã hoặc trạng thái |
| Đóng phiên an toàn | BLOCKED: API close hiện chưa bảo đảm phục vụ + settlement + chống race thêm món. API screen disable nút, bỏ endSession khỏi menu |
| Gán/issue JWT đa role SERVER+CASHIER | BLOCKED ở Identity; chỉ hỗ trợ đọc hợp quyền hiện có, chưa đổi Backend |
| Tiến độ từng món trong session aggregate | PARTIAL: luồng CupV1 đã có ở chi tiết order; cần DTO trạng thái thực để tổng hợp đủ tại bàn |
| SignalR đủ mọi thay đổi phiên/bill | PARTIAL: Kitchen có hint, Orders hub hiện chỉ khách/member. Refresh REST là fallback |
| Demo bill model cũ | Giữ fixture/luồng mô phỏng để không phá Demo; chưa coi là minh chứng bill phiên Backend |

### File và xác minh

Chi tiết nhóm file và kết quả chạy được cập nhật tại mục cùng ngày trong
[IMPLEMENTATION_LOG.md](IMPLEMENTATION_LOG.md). Test mới:
`test/main_table_session_upgrade_test.dart` và `test/table_realtime_scope_test.dart`.
Bao gồm 360/393/430px, chữ 1.4x, nhiều lượt, sai phiên, quyền, ready/unpaid,
lost response, Cup guard, nút thanh toán/đóng phiên bị chặn, refresh/lifecycle.
Kết quả regression cuối: **243 PASS / 0 FAIL**, analyzer **0 issues**,
formatter và `git diff --check` sạch; nhóm focused nâng cấp 28 PASS,
nhóm SignalR/Identity 13 PASS (các nhóm này nằm trong bộ full, không cộng dồn).
Các test dùng MockClient/fake transport; chưa nghiệm thu thiết bị thật, SignalR
server thật hoặc PostgreSQL/Redis E2E trong task này. Cash/QR theo phiên và close
nghiệp vụ là BLOCKED, không báo PASS chỉ vì nút bị disable.

---

## Lịch sử giao diện và Demo

## Phạm vi chỉnh sửa

- Nâng cấp giao diện chi tiết bàn hiện có thành màn hình toàn trang theo HTML
  Google Stitch, giữ nguyên theme AICOS và dữ liệu dùng chung với Sơ đồ bàn.
- Header riêng, thông tin bàn, cảnh báo Bar, các lượt gọi món, danh sách món,
  tổng tiền và thanh thao tác cố định phía dưới.
- Menu ba chấm cấp bàn gồm Chuyển bàn, Ghép bàn, Tách bill, Điều chỉnh bill và
  Kết thúc phiên phục vụ.
- Mỗi lượt order có menu riêng: Xem chi tiết, Sửa/Yêu cầu sửa món, Hủy/Yêu cầu
  hủy món và Hủy order.
- `Gọi thêm món` vẫn là CTA chính ở thanh dưới, không nằm trong menu ba chấm.
- Nút Gọi thêm món hiện đã được nối ở hạng mục Tạo đơn / Gọi thêm món kế tiếp.
- Nút `Bill & thanh toán` mở danh sách từng bill để Thu ngân phát hành/in lại bill,
  xác nhận thanh toán theo phương thức và đóng bill.
- Với Nhân viên phục vụ, cùng khu vực này chỉ cho gửi yêu cầu thanh toán; các nút
  phát hành/in bill, xác nhận thanh toán và đóng bill được ẩn theo permission.

## Dữ liệu demo S02

- Khu vực: Tầng trệt; 3 khách; bắt đầu 14:15; phục vụ bởi Thùy Linh.
- Lượt 1: `#BK-881`, 2 món, Bar đã hoàn thành, bill `#BL-881` trị giá
  110.000đ, in thành công và đã thanh toán.
- Lượt 2: `#BK-885`, 1 món, Bar đang pha chế, bill nháp `#BL-885` trị giá
  55.000đ, chưa phát hành/in và chưa thanh toán.
- Tổng tiền 165.000đ; còn chưa thanh toán 55.000đ.

## Quy tắc trạng thái

- Trạng thái Bar, trạng thái in bill và trạng thái thanh toán hiển thị thành ba
  nhãn độc lập trên từng lượt order.
- Bar hoàn thành không tự suy ra bill đã in hoặc khách đã thanh toán.
- Thu ngân có thao tác phát hành/in bill, xác nhận thanh toán và đóng bill theo
  trạng thái của từng bill.
- Order chưa gửi Bar cho phép thao tác trực tiếp; order đã gửi chuyển sang yêu
  cầu; order đang pha cần Bar/quản lý duyệt; order hoàn thành chỉ điều chỉnh
  theo quyền; order đã thanh toán bị khóa sửa/hủy.
- Hủy order, đóng bill và kết thúc phiên có dialog xác nhận. Mock UI chỉ ghi nhận
  trạng thái đang chờ, không giả lập Bar/quản lý đã duyệt, máy in thành công hay
  thanh toán/bill đã hoàn tất.
- Không cho kết thúc phiên khi còn bill chưa thanh toán.
- Bàn Trống và Chờ dọn không hiển thị menu nghiệp vụ của bàn Có khách hoặc nút
  Gọi thêm món.
- Thời lượng phục vụ được tính từ `startedAt` tại thời điểm render, không lưu
  chuỗi thời lượng cố định trong model.

## File liên quan

- `lib/screens/table_detail_screen.dart`
- `lib/controllers/table_detail_controller.dart`
- `lib/models/table_model.dart`
- `lib/models/demo_table_repository.dart`
- `lib/widgets/table_detail/table_detail_app_bar.dart`
- `lib/widgets/table_detail/table_orders_section.dart`
- `lib/widgets/table_detail/`
- `lib/screens/table_screen.dart`
- `test/table_detail_controller_test.dart`
- `test/widget_test.dart`

## Cấu trúc code

- `TableDetailScreen` điều phối bottom sheet, dialog và navigation.
- `TableDetailController` tập trung permission và mutation liên quan bàn,
  order-change, bill/payment; screen không gọi các repository này rải rác.
- `TableDetailAppBar` sở hữu header và menu thao tác bàn.
- `TableOrdersSection` sở hữu tiêu đề, số lượt/món và danh sách order card.
- Controller lắng nghe table/order-change repository và phát cập nhật về screen.
- Sau refactor, `table_detail_screen.dart` giảm từ 740 xuống 556 dòng, không đổi
  business rule hoặc trạng thái mock.

## Điểm chờ tích hợp

- `Gọi thêm món` mở màn hình chọn món và thêm lượt order vào phiên hiện tại.
- `Bill & thanh toán` hiện là UI/mock state chờ tích hợp API phát hành bill, print
  job, payment và đóng bill; trạng thái chỉ đổi khi Backend phản hồi.
- Không gọi API hoặc triển khai backend.

## Kiểm tra

- `dart format lib test`: thành công.
- `flutter analyze`: không có lỗi.
- Test controller/UI liên quan gần nhất: 32/32 đạt.
- Toàn bộ test suite gần nhất: 63/63 đạt.
- Đã kiểm tra Chi tiết bàn ở viewport 360px, dữ liệu S02, ba nhóm trạng thái và
  luồng thao tác thu ngân không tự giả lập thành công.
- Không chạy Android Emulator trong phiên này.
