# Đồng bộ dữ liệu Home – Bàn – Đơn hàng

## Mục tiêu

Loại bỏ state vận hành chỉ sống bên trong `HomeScreen`, để thay đổi ở Bàn,
Chi tiết bàn, Đơn hàng, Thông báo hoặc Home đều được phản ánh từ cùng nguồn mock.

## Đã thực hiện

- Thêm `DemoStaffOperationsRepository` làm facade đọc dữ liệu vận hành chung.
- Thêm `TableRepository` và `StaffOperationsRepository` làm contract ổn định
  giữa UI/controller với nguồn dữ liệu. `HomeScreen`, `TableScreen`,
  `TableDetailController` và `TableSummary` không còn khai báo phụ thuộc bằng
  kiểu concrete mock.
- Cho phép truyền repository qua constructor ở Home, Sơ đồ bàn và controller
  Chi tiết bàn. Mặc định vẫn dùng singleton demo để không thay đổi luồng hiện tại.
- QR order và yêu cầu hỗ trợ chuyển khỏi `State` của Home, nên trạng thái tiếp
  nhận không bị reset khi đổi tab.
- Các số liệu bàn có khách, khách mới, món sẵn sàng và bill chưa thanh toán được
  suy ra từ `DemoTableRepository` và `DemoServingRepository`.
- Danh sách Bar được tạo từ toàn bộ order thật trong các bàn, không còn hardcode
  riêng S02/S03 hoặc dùng bàn không tồn tại.
- Home chỉ hiển thị 2 order Bar đầu tiên; `Xem tất cả` mở danh sách cuộn riêng để
  dashboard không kéo dài trong giờ đông khách.
- Màn Đơn hàng bổ sung filter `Chờ Bar` và `Đang pha chế`. Order vừa tạo có thể
  được theo dõi ngay, ngoài ba trạng thái phục vụ đã có.
- Quick action được nối tới dữ liệu đúng mục đích:
  - `Tạo đơn mới` mở Sơ đồ bàn đã lọc bàn Trống.
  - `Món cần phục vụ` mở Đơn hàng tại trạng thái Sẵn sàng.
  - `Bill chờ thanh toán` mở danh sách bàn còn tiền chưa thanh toán.
  - `Đổi / Gộp bàn` mở Sơ đồ bàn đã lọc bàn Có khách.
- Badge thông báo trên Home đọc từ repository thông báo dùng chung.

Phạm vi vẫn chỉ là UI và mock state trong bộ nhớ. Không có API, polling,
WebSocket hoặc giả lập Bar tự duyệt/thanh toán thành công.

## Luồng dữ liệu

```text
DemoTableRepository ─┐
DemoServingRepository ├─> DemoStaffOperationsRepository
NotificationRepository┤              │
QR/Support mock state ┘               ▼
                         StaffOperationsRepository ─> Home / Sơ đồ bàn

DemoTableRepository ─> TableRepository ─> Sơ đồ bàn / Chi tiết bàn
DemoServingRepository ─────────────> Đơn hàng
```

Facade không sao chép bàn/order. Các getter tính lại từ repository gốc, nên
mutation tạo order, phục vụ món, thanh toán hoặc kết thúc phiên không cần đồng
bộ thủ công sang một danh sách Dashboard khác.

## File liên quan

- `lib/models/home_dashboard_data.dart`
- `lib/models/demo_table_repository.dart`
- `lib/repositories/demo_staff_operations_repository.dart`
- `lib/repositories/staff_operations_repository.dart`
- `lib/repositories/table_repository.dart`
- `lib/repositories/demo_serving_repository.dart`
- `lib/screens/home_screen.dart`
- `lib/screens/table_screen.dart`
- `lib/screens/orders_screen.dart`
- `lib/widgets/home/bar_order_card.dart`
- `lib/widgets/home/bar_orders_section.dart`
- `lib/widgets/home/operations_section.dart`
- `lib/widgets/home/pending_payments_sheet.dart`
- `lib/widgets/serving/serving_status_filter.dart`
- `lib/widgets/serving/serving_task_card.dart`
- `test/staff_operations_repository_test.dart`
- `test/widget_test.dart`

## Điểm chờ Backend

- Thay facade mock bằng repository gọi Dashboard/Tables/Orders API.
- Mutation cần version, idempotency và kiểm tra quyền từ Backend.
- Trạng thái Bar/thanh toán chỉ thay đổi theo response hoặc event thật.
- Khi chưa có realtime, có thể polling dữ liệu vận hành mỗi 10–15 giây.

## Kiểm tra

- Unit test trạng thái QR/hỗ trợ không phụ thuộc vòng đời Home.
- Unit test xác nhận implementation demo thỏa contract có thể thay thế.
- Unit test tạo order tại bàn cập nhật đồng thời metric, Bar, Đơn hàng và bill chờ.
- Widget test trạng thái hỗ trợ còn nguyên sau Home → Bàn → Home.
- Widget test quick action, order mới và danh sách Bar đông.
- Toàn bộ test project: 64/64 pass.
- `flutter analyze`: không có lỗi.
