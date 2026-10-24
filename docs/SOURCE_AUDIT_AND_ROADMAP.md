# Phân tích source và lộ trình phát triển AICOS Mobile

Ngày phân tích: 2026-10-21.

## 1. Kết luận nhanh

Source hiện tại đã có một luồng demo tương đối tốt từ đăng nhập, chọn bàn, tạo
order, gửi Bar và mở lại Chi tiết bàn. UI đã được tách thành nhiều widget, dùng
chung theme và có test responsive cơ bản.

Tuy nhiên, workflow vận hành chưa khép kín. Order chưa có state machine để chuyển
từ chờ pha chế đến phục vụ món; chưa có luồng nhận/phục vụ món; thao tác bill chỉ tạo
pending message và không cập nhật mock state; chưa có màn Đơn hàng hoặc Thông báo.
Dashboard đã được chuyển sang facade repository dùng chung ngày 2026-10-22; phần
còn lại cần Backend realtime hoặc polling để đồng bộ giữa nhiều thiết bị.

### Quyết định vai trò đã xác nhận

Ngày 2026-10-21 đã xác nhận dùng chung **AICOS Staff** cho nhân viên phục vụ và
Thu ngân, thay cho nhận diện toàn ứng dụng là **AICOS Cashier**.

Mô hình được chọn là quyền theo phiên đăng nhập:

- `WAITER`: quản lý bàn, tạo order, theo dõi Bar, nhận/phục vụ món, yêu cầu thanh toán.
- `CASHIER`: có thêm phát hành/in bill, xác nhận thanh toán và đóng bill.

UI dùng chung và chỉ hiển thị thao tác theo permission. Backend sau này vẫn phải
kiểm tra quyền độc lập trên mỗi request.

## 2. Kiến trúc hiện tại

| Hạng mục | Hiện trạng | Nhận xét |
| --- | --- | --- |
| Framework | Flutter, Dart 3.11, Material 3 | Phù hợp, không cần đổi framework |
| Design system | `AppTheme`, Be Vietnam Pro, Space Grotesk, bảng màu AICOS | Đã dùng khá nhất quán |
| Navigation | Router tập trung cho Login/Home/Bàn/Đơn hàng/Thông báo/Cá nhân; `MaterialPageRoute` cho Tạo đơn/Chi tiết bàn | Route Staff đã có auth guard theo mock session; chưa có token recovery Backend |
| State management | `StatefulWidget`, `ChangeNotifier`, callback | Đủ cho mock hiện tại; chưa cần thêm package mới |
| Data layer | Repository chuyên biệt, facade Dashboard và contract cho Bàn/Dashboard | UI Bàn/Home đã có điểm thay implementation; các domain còn lại vẫn là mock |
| Backend | Chưa kết nối | Đúng phạm vi hiện tại |
| Test | 3 unit test và 15 widget test | Bao phủ tốt Create Order cơ bản; thiếu state transition và workflow cuối |

Các screen đang làm đúng vai trò điều phối ở mức cơ bản. Tuy nhiên
`table_screen.dart` và `table_detail_screen.dart` vẫn chứa nhiều widget/dialog nội
bộ và đã dài hơn 500 dòng; phần bổ sung sau nên tách khỏi screen, không tiếp tục
nhồi UI vào hai file này.

## 3. Đối chiếu theo module

| Module | Đã có | Còn thiếu | Vấn đề UI/UX/nghiệp vụ | Đề xuất |
| --- | --- | --- | --- | --- |
| 1. Dashboard | Header ca, QR/hỗ trợ, quick actions lọc đúng dữ liệu, Bar preview, metric dùng chung | Backend realtime/polling và trạng thái loading/error | Mock đồng bộ trong một process | Thay facade mock bằng API/realtime nhưng giữ selector UI |
| 2. Table Management | 30 bàn, khu vực, tìm kiếm, lọc, trạng thái trống/có khách/chờ dọn, bàn mang về | Trạng thái vận hành Waiting/Serving/Payment Pending; đồng bộ tên khu vực Trong nhà/Ngoài sân/Lầu | `TableStatus` đang trộn lifecycle bàn với mô tả order trong chuỗi `description`; card không thể hiện rõ order state | Giữ lifecycle bàn riêng, thêm `TableOperationalStatus` được suy ra từ order/bill; filter theo trạng thái dẫn xuất |
| 3. Table Detail | Thông tin phiên, thời lượng, nhiều lượt order, item/options/note, Bar/print/payment status, menu bàn/order, gọi thêm món | Lịch sử thao tác; màn/flow chuyển-ghép-tách thực; edit trực tiếp draft; phục vụ món | Screen dài; nhiều thao tác chỉ thêm chuỗi pending; bill đang gắn từng order nên chưa mô tả rõ bill chung/tách bill | Tách coordinator/controller, action history sheet và các dialog nghiệp vụ; mọi mutation đi qua repository |
| 4. Create Order | Menu, category, tìm không dấu, size/đường/đá/topping/note/quantity, món hết hàng, tính tổng, lưu/khôi phục draft theo bàn và tạo đơn mang về nhận tại quầy | Trạng thái loading/error của catalog; lưu bền qua lần tắt app | Draft hiện sống trong memory của process | Có thể thêm local persistence hoặc API draft theo table session nếu nghiệp vụ cần |
| 5. Cart & Confirmation | Xem/sửa/xóa/tăng giảm món, tổng tiền, xác nhận, loading/failure/retry/success, chống double tap | Xác nhận bỏ draft; kiểm tra lại availability trước confirm ở UI; discount nếu phạm vi cần | `MockOrderRepository` và request sequence được tạo lại theo screen; idempotency chỉ có hiệu lực trong instance | Đưa submit/draft vào repository dùng chung; test retry không tạo order trùng và phục hồi giỏ |
| 6. Order Tracking | Đã có item-level enum và các trạng thái chờ/đang pha/sẵn sàng/đang giao/đã phục vụ | Transition Bar mock và tình huống partial-ready nhiều item chi tiết hơn | Bar state hiện vẫn chỉ đọc; chưa có realtime | Bổ sung simulator Bar ở bước sau, giữ state machine hiện có |
| 7. Phục vụ món | Đã có danh sách ready/serving/served, claim/release/serve, kiểm tra assignee và đồng bộ Dashboard | Xử lý order hủy và xung đột từ Backend thật | Mock kiểm soát đồng thời trong một process | Khi tích hợp API dùng version/optimistic locking và realtime |
| 8. Bill & Payment | Đã có mock state in bill, tiền mặt/tiền thừa, QR chờ xác nhận, xác nhận/đóng bill, chống transition sai và kết thúc phiên sang chờ dọn | Discount, hoàn tiền, print failure có thể điều khiển từ UI và đối soát Backend thật | Mock chỉ hoạt động trong một process, chưa có giao dịch thật | Khi tích hợp API dùng version/idempotency và webhook QR; không tự coi quét QR là thành công |
| 9. Notifications | Đã có badge chưa đọc, filter, read state, deep-link đến bàn/đơn và mock repository có reset | Sinh event tự động từ mọi mutation và Backend realtime | Mock chưa nhận push/realtime | Tích hợp API phân trang và SSE/WebSocket; giữ deep-link theo target type/ID |

## 4. Các vấn đề xuyên suốt

1. **Nguồn dữ liệu:** Home/Bàn/Đơn hàng/Thông báo đã đồng bộ qua facade trong một
   process; đơn mang về vẫn có repository riêng đúng domain và cần Backend chung.
2. **Model trạng thái chưa đủ:** chưa phân biệt preparation, serving, table
   lifecycle và trạng thái trình bày của bàn.
3. **Mock action chưa thật sự tương tác:** nhiều nút chỉ hiện SnackBar/pending text,
   chưa thay đổi domain state để demo workflow.
4. **Thiếu reset demo:** singleton repository biến đổi xuyên suốt phiên nhưng không
   có API reset; test và demo lặp lại có thể phụ thuộc trạng thái trước đó.
5. **Navigation:** năm tab chính và auth guard tập trung đã có; chưa có secure
   token storage hoặc phục hồi token/session sau khi khởi động lại ứng dụng.
6. **Thiếu loading/error/empty đồng bộ:** Create Order có đủ nhất; các module danh
   sách khác chủ yếu chỉ có empty state.
7. **Khả năng thay Backend:** submit order, bàn và dashboard đã có repository
   interface; serving, bill, notification và session vẫn còn phụ thuộc trực tiếp
   implementation mock và cần được tách contract ở các bước tiếp theo.

## 5. Mức độ ưu tiên đề xuất

### P0 — Khép kín workflow demo

1. Hoàn thiện nền tảng vai trò `WAITER/CASHIER` và permission. Đã triển khai bản
   mock đầu tiên ngày 2026-10-21.
2. Chuẩn hóa domain state và gom mock data về repository có thể reset.
3. Hoàn thiện Order Tracking theo order item, gồm `WAITING`, `PREPARING`, `READY`,
`SERVED` và partial-ready.
4. Xây luồng phục vụ món: nhận nhiệm vụ và xác nhận đã phục vụ.
5. Hoàn thiện Bill & Payment mock: tiền mặt/QR, pending/failure/success/duplicate,
   đóng bill và kết thúc phiên bàn đúng điều kiện. Đã triển khai bản mock đầu tiên
   ngày 2026-10-21.
6. Tính lại Dashboard từ cùng nguồn dữ liệu và nối các quick action. Đã triển
   khai bản mock ngày 2026-10-22.

Kết quả P0 phải demo được:

`Chọn bàn → Tạo order → Pha chế → Nhận món → Phục vụ món → Thanh toán → Hoàn tất bàn`.

### P1 — Tình huống vận hành quan trọng

- Chuyển bàn, ghép bàn, tách bill và lịch sử thao tác bằng mock state thật. Đã
  triển khai bản mock đầu tiên ngày 2026-10-22.
- Notification center và deep link đến đúng bàn/order. Đã triển khai bản mock đầu
  tiên ngày 2026-10-22.
- Lưu/khôi phục draft cart và cảnh báo khi rời màn. Đã triển khai bản memory mock
  ngày 2026-10-22.
- Xử lý nhận phục vụ món trùng, order hủy, thanh toán trùng và bill điều chỉnh.
  Luồng sửa/hủy order mock đã triển khai ngày 2026-10-22.
- Bổ sung unit test cho state machine/repository và widget test cho workflow P0.

### P2 — Hoàn thiện UX và khả năng tích hợp

- Chuẩn hóa loading/error/empty/success cho toàn bộ danh sách.
- Accessibility, semantic label, font scale và responsive ngoài 360/393/430px.
- Gom route/session handling; chuẩn hóa dependency injection thủ công trước khi
  cân nhắc package state management.
- Chuẩn hóa DTO/repository boundary để thay mock bằng API mà không sửa widget.
  Contract Bàn/Dashboard và constructor injection thủ công đã hoàn thành bước đầu
  ngày 2026-10-22; còn serving, bill, notification và session.

## 6. Danh sách file đề xuất cho P0

Chỉ tạo/sửa sau khi đã xác nhận vai trò và thứ tự triển khai.

### File nên sửa

| File | Lý do |
| --- | --- |
| `lib/models/table_model.dart` | Chuẩn hóa table lifecycle, order/item serving và bill/payment state |
| `lib/models/home_dashboard_data.dart` | Loại dữ liệu tĩnh lệch repository; chỉ giữ DTO/selector cần thiết |
| `lib/models/demo_table_repository.dart` | Làm nguồn dữ liệu phiên bàn thống nhất, thêm reset và mutation có kiểm tra |
| `lib/screens/home_screen.dart` | Chỉ phối hợp dashboard selector và navigation thật |
| `lib/screens/table_screen.dart` | Dùng operational status dẫn xuất; tách widget nội bộ còn lớn |
| `lib/screens/table_detail_screen.dart` | Chuyển mutation sang controller/repository; giữ screen làm coordinator |
| `lib/widgets/tables/table_card.dart` | Hiển thị lifecycle bàn và trạng thái vận hành tách biệt |
| `lib/widgets/table_detail/order_round_card.dart` | Hiển thị item ready/served và partial progress |
| `lib/widgets/table_detail/cashier_bill_sheet.dart` | Nhận state/callback từ billing controller, không tự suy diễn thành công |
| `lib/widgets/app_bottom_navigation.dart` | Nối Đơn hàng và Thông báo tới màn thật |
| `test/create_order_controller_test.dart` | Bổ sung draft/idempotency/state mutation |
| `test/widget_test.dart` | Regression workflow và responsive |

### File nên tạo

| File | Trách nhiệm |
| --- | --- |
| `lib/models/order_status.dart` | Enum và transition rule cho preparation/serving |
| `lib/models/notification_model.dart` | Notification type, priority, read state và deep-link target |
| `lib/repositories/staff_operations_repository.dart` | Interface dùng chung để UI không phụ thuộc mock |
| `lib/repositories/mock_staff_operations_repository.dart` | Một nguồn mock cho bàn/order/serving/bill/notification, hỗ trợ reset |
| `lib/controllers/order_tracking_controller.dart` | Điều phối transition order/item |
| `lib/controllers/serving_controller.dart` | Claim/release/serve và chống thao tác trùng |
| `lib/controllers/billing_controller.dart` | In bill, cash/QR, duplicate guard, close bill/session |
| `lib/screens/orders_screen.dart` | Danh sách order theo trạng thái và điểm vào phục vụ món |
| `lib/screens/notifications_screen.dart` | Trung tâm thông báo và deep link |
| `lib/widgets/serving/` | Card, filter, confirmation và state UI của phục vụ món |
| `lib/widgets/billing/` | Bill detail, cash input, QR pending/failure/success |
| `test/staff_operations_repository_test.dart` | Unit test toàn bộ transition hợp lệ/không hợp lệ |

Không đề xuất đổi framework, cấu hình Gradle hoặc viết lại các màn Create Order
đang hoạt động tốt.

## 7. Baseline kiểm tra

- `flutter analyze`: không có lỗi.
- `flutter test --no-pub`: 56/56 test pass tại lần cập nhật 2026-10-22.
- Test hiện có bao phủ login, Home responsive, bảng bàn/mang về, Table Detail,
  Create Order, customization, retry và idempotency cơ bản.
- Chưa có test cho serving, notification, payment transition, reset demo, draft
  cart hoặc workflow end-to-end đến hoàn tất bàn.

## 8. Điểm dừng

Theo yêu cầu, báo cáo này chỉ phân tích source và đề xuất lộ trình. Chưa sửa code
nghiệp vụ, chưa tạo module mới, chưa đổi navigation và chưa kết nối Backend.
