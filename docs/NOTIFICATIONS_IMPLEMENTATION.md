# Trung tâm Thông báo

Ngày triển khai: 2026-10-22.

## Phạm vi UI

- Tab `Thông báo` đã mở màn hình thật thay cho SnackBar placeholder.
- Badge ở Bottom Navigation hiển thị số thông báo chưa đọc.
- Bộ lọc `Tất cả`, `Chưa đọc`, `Ưu tiên`.
- Hỗ trợ đánh dấu từng thông báo hoặc toàn bộ là đã đọc.
- Card phân biệt yêu cầu thanh toán, món sẵn sàng, order QR và yêu cầu phục vụ.
- Bấm thông báo mở đúng màn liên quan: Chi tiết bàn, Đơn hàng hoặc Home.
- Có empty state và danh sách cuộn, phù hợp màn hình Android nhỏ.

## Dữ liệu mock

`DemoNotificationRepository` là nguồn state duy nhất của module, hỗ trợ:

- `items`, `unreadCount`;
- `markRead`, `markAllRead`;
- `resetDemoData` phục vụ test/demo lặp lại.

Mock không giả lập push notification hoặc realtime từ Backend.

## File liên quan

- `lib/models/staff_notification.dart`
- `lib/repositories/demo_notification_repository.dart`
- `lib/screens/notifications_screen.dart`
- `lib/widgets/notifications/notification_filter_bar.dart`
- `lib/widgets/notifications/staff_notification_card.dart`
- `lib/widgets/app_bottom_navigation.dart`
- `lib/main.dart`
- `test/notification_repository_test.dart`
- `test/widget_test.dart`

## Chờ Backend

- API phân trang danh sách thông báo và số lượng chưa đọc.
- API đánh dấu một/tất cả thông báo đã đọc.
- `targetType`, `targetId`, `tableCode`, `orderId` để Mobile deep-link an toàn.
- SSE/WebSocket/push notification để nhận sự kiện mới; Mobile không tự tạo trạng
  thái nghiệp vụ từ nội dung thông báo.

## Kiểm tra

- `dart format`: thành công.
- `flutter analyze`: không có lỗi tại thời điểm triển khai.
