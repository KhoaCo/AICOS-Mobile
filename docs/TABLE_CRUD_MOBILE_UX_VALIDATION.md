# CRUD Mobile — kiểm tra UX ngày 24/11/2026

Người dùng chọn làm phần khác trước, tạm hoãn kiểm tra Docker/điện thoại. Lượt này chỉ sửa Mobile trong phạm vi hủy cả đơn và giảm giá đã được duyệt; không bật Backend hoặc thử giao dịch thật.

## Lỗi đã sửa

### Giữ lý do hủy sau khi tải lại thất bại

Trước đây cảnh báo thoát phụ thuộc `view.canRequest`. Khi GET lỗi, repository xóa view để chặn thao tác trên trạng thái cũ; màn hình đồng thời mất cảnh báo nội dung chưa gửi, dù controller vẫn có lý do. Người dùng có thể thoát và mất bản nháp mà không được hỏi.

Cảnh báo hiện dựa trên nội dung đang nhập, độc lập với kết quả GET. Chọn ở lại rồi tải lại thành công vẫn thấy lý do. Chỉ xóa bản nháp sau khi gửi/retry và đọc lại Backend thành công, có kiểm tra mounted; không xóa lý do trong audit. Các nút gửi vẫn phụ thuộc điều kiện mới của Backend.

### Phân biệt lỗi dịch vụ với tính năng chưa bật

Hai màn từng coi mọi HTTP 503 là Backend chưa cung cấp/bật chức năng, kể cả phản hồi có `dependency_unavailable` khi Identity hoặc Kitchen tạm lỗi.

Phản hồi 404/503 không có error code vẫn dùng hướng dẫn tính năng chưa sẵn sàng hiện có. Khi có error code, dùng thông báo tiếng Việt đã được `MainBackendClient` ánh xạ an toàn. Không hiển thị raw response hoặc chi tiết kỹ thuật. Luồng chưa rõ kết quả sau gửi vẫn ưu tiên xác minh đúng yêu cầu cũ, không tạo lệnh mới.

## File sửa trong lượt này

- `lib/screens/main_order_cancellation_screen.dart`: cảnh báo bản nháp, xóa nội dung đã gửi khi thành công, phân loại lỗi có cấu trúc.
- `lib/screens/main_session_discount_screen.dart`: phân loại lỗi có cấu trúc.
- `test/table_crud_ui_safety_test.dart`: kiểm tra bản nháp khi GET timeout, không cảnh báo bản nháp sau ACK thành công, dependency 503 ở hai màn, layout chữ lớn và bàn phím.

Không đổi API/DTO, idempotency, số tiền, quyền, database hoặc theme. Các thay đổi recovery/repository có trước trong working tree được giữ nguyên.

## Kiểm thử

- 10 widget tests mới PASS; dùng MockClient/fixtures, **không phải live Backend E2E**.
- Kiểm tra 360/393/430px, chữ 200% và bàn phím 280px: control nằm trong vùng bấm được sau cuộn, không có overflow hoặc cảnh báo tap ngoài màn. Layout hiện tại đã đáp ứng các trường hợp này nên không cần đổi bố cục.
- Analyzer: **0 issues**. Formatter: 3 Dart file/0 thay đổi ở lượt kiểm tra cuối.
- Full regression `flutter test --dart-define=AICOS_MAIN_API=false --reporter expanded`: **762 PASS / 10 SKIP / 0 FAIL**, exit 0. Log ngoài Git: `%TEMP%/aicos-crud-ui-20261124-flutter-full.log`. 10 live-stack tests SKIP do không có stack test được bật, không coi là PASS; 10 test mới nằm trong full count, không cộng dồn.

Các lượt đầu tái hiện ba lỗi thật (bản nháp và hai màn 503). Lỗi finder trên danh sách dựng lười và thiếu pump sau cuộn thuộc test harness, đã sửa; không dùng lượt PASS còn cảnh báo tap ngoài viewport làm bằng chứng cuối.

## Giới hạn và việc còn lại

Docker Engine đang tắt và ADB không thấy thiết bị ở lần kiểm tra đầu ngày; không khởi động lại theo lựa chọn người dùng. Kết quả runtime ngày 23/11 là checkpoint lịch sử, không đồng nghĩa Backend đang chạy hiện tại.

Bản nháp/lệnh pending hiện giữ trong bộ nhớ; không báo đã khôi phục từ disk sau khi app bị kill. Chưa kiểm thử màn thực tế trên điện thoại hoặc Web FE. Chưa thay đổi các contract BLOCKED: sửa/hủy từng ly, ghép phiên có khách, thu tiền nhóm và đóng phiên không thu tiền. Không commit/push.
