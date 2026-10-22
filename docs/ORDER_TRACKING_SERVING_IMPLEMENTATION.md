# Order Tracking và Phục vụ món

Ngày triển khai: 2026-10-21.

## Phạm vi

- Chuẩn hóa trạng thái từng món bằng enum thay cho chuỗi tự do.
- Nối tab `Đơn hàng` tới màn `Theo dõi & phục vụ món`.
- Dùng trực tiếp order item trong `DemoTableRepository`, không tạo danh sách phục vụ
  món độc lập gây lệch dữ liệu với Home và Chi tiết bàn.
- Nhân viên phục vụ có thể nhận nhiệm vụ, trả nhiệm vụ khi chưa thể phục vụ và xác
  nhận đã phục vụ.
- Thu ngân có thể theo dõi nhưng không có quyền thay đổi trạng thái phục vụ món.

## State machine

```text
WAITING → PREPARING → READY → SERVING → SERVED
                                  └──────→ READY (trả nhiệm vụ)
```

Trong module hiện tại, UI thao tác trực tiếp trên đoạn `READY → SERVING →
SERVED`. Trạng thái Bar trước đó vẫn được hiển thị độc lập.

Repository kiểm tra `expectedStatus` trước khi mutation. Một món đã được nhận sẽ
không thể được người khác nhận lại; chỉ đúng người đang giữ nhiệm vụ mới có thể
trả hoặc xác nhận đã phục vụ.

## UI

- Năm filter ngang: `Chờ Bar`, `Đang pha chế`, `Sẵn sàng phục vụ`,
  `Đang phục vụ`, `Đã phục vụ`.
- Card hiển thị bàn, order, món, số lượng, tùy chỉnh, ghi chú và người nhận.
- `Nhận phục vụ món` là CTA chính cho món sẵn sàng.
- `Không thể phục vụ` trả món về danh sách sẵn sàng.
- `Đã phục vụ` bắt buộc có dialog xác nhận.
- Có empty state cho từng filter và chế độ chỉ theo dõi cho role không có quyền.

## Đồng bộ Dashboard

Card món sẵn sàng và metric món/order đã xong trên Home được lấy từ cùng serving
repository. Dữ liệu tĩnh bàn `N04` trước đây đã được loại bỏ.

Order vừa tạo ở màn Tạo đơn được lưu vào `DemoTableRepository`; màn Đơn hàng đọc
cùng danh sách item nên order xuất hiện ngay trong filter `Chờ Bar`.

## File liên quan

- `lib/models/table_model.dart`
- `lib/models/serving_task.dart`
- `lib/models/demo_table_repository.dart`
- `lib/models/home_dashboard_data.dart`
- `lib/repositories/demo_serving_repository.dart`
- `lib/repositories/demo_staff_operations_repository.dart`
- `lib/repositories/mock_order_repository.dart`
- `lib/screens/orders_screen.dart`
- `lib/screens/home_screen.dart`
- `lib/screens/table_screen.dart`
- `lib/widgets/serving/serving_status_filter.dart`
- `lib/widgets/serving/serving_task_card.dart`
- `lib/widgets/home/operations_section.dart`
- `lib/widgets/table_detail/order_round_card.dart`
- `test/widget_test.dart`
- `test/serving_repository_test.dart`

## Điểm chờ Backend

- Claim/release/complete cần optimistic locking hoặc version ở server.
- Backend phải bảo đảm một task chỉ có một assignee tại một thời điểm.
- Realtime sau này cập nhật danh sách; mock hiện dùng `ChangeNotifier`.
- Trạng thái Bar không được Mobile tự chuyển sang Ready nếu chưa có sự kiện từ Bar.

## Phân biệt đơn tại bàn và mang về

- Luồng phục vụ món chỉ dùng cho order tại bàn: Bar hoàn tất, nhân viên nhận món và
  mang món tới đúng bàn.
- Đơn `TAKEAWAY` là khách mua mang về và nhận tại quầy; không có địa chỉ giao hàng,
  phí giao hàng, tài xế hoặc trạng thái vận chuyển.

## Kiểm tra

- `flutter analyze`: không có lỗi sau bước compile đầu tiên.
- Widget test nhận nhiệm vụ và xác nhận đã phục vụ: pass.
- `flutter test --no-pub`: 56/56 test pass sau khi bổ sung đồng bộ order mới.
