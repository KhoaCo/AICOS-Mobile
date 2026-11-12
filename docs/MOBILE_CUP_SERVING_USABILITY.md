# Hoàn thiện Mobile phục vụ từng ly — 2026-11-07

## Phạm vi lượt này

Ưu tiên chức năng Mobile với API CupV1 đã có. Không sửa Backend, Payment/Bill, schema, credentials hoặc feature flags vận hành. Giữ UI/Theme, luồng WholeOrder và Demo Mode. Không tạo chuyển bàn/Manager override giả để vượt các blocker đang chờ duyệt.

## Đã bổ sung

- Card Order CupV1 có hướng dẫn mở chi tiết để nhận/giao ly.
- Bộ lọc: Tất cả, Sẵn sàng nhận, Ly của tôi, Đang chờ/pha, Đã giao. Số lượng từng nhóm lấy từ snapshot API; tổng số đã giao luôn tính trên cả Order, không bị đổi theo bộ lọc.
- Ly của tôi chỉ gồm custody còn hoạt động/cần xác minh của đúng nhân viên đăng nhập; không nhận thay ly của người khác. Ly Review còn chủ vẫn được giữ trong nhóm này.
- Tự tải lại khi ứng dụng trở về foreground, ngoài refresh 15 giây và nút cập nhật hiện có. Không tự gửi lại mutation khi resume.
- Lỗi thao tác được giữ riêng với lỗi tải dữ liệu: HTTP 409 không bị lần refresh thành công xóa thông báo. Sau khi tải lại, nhân viên thấy chủ/trạng thái mới và phải chủ động thao tác lại nếu còn được phép.
- Khi tải lại thất bại, giữ snapshot cũ để xem nhưng khóa nút thao tác, kèm cảnh báo dữ liệu lần trước. Chỉ mở lại khi tải thành công và các guard khác cho phép.
- Có thông báo danh sách rỗng và bộ lọc không có kết quả.
- Không hiển thị cảnh báo hết hạn cho ly Served chỉ vì lịch sử claim có thời hạn đã qua.

## Các nguyên tắc được giữ

Nhận ly → xác nhận đã lấy tại Bar → xác nhận đã giao khách. Hủy hộp thoại không gửi request. POST giữ expectedVersion/expectedCycle/claimId/fence và Idempotency-Key. Khi kết quả không rõ do mạng, giữ nguyên request/key và chặn thao tác khác; refresh chỉ đọc không được coi là ACK. Không tự release khi timeout/mất mạng. Lease policy chưa được Backend mở thì Mobile không tự bật Claim.

Pending intent hiện vẫn nằm trong State của panel; chưa có persistent offline queue qua app kill/đóng màn hình. Lượt này không tuyên bố giải quyết việc lưu intent bền vững. Backend fencing/ledger là nguồn xác nhận, không suy thành công từ UI.

## File liên quan

- `lib/models/main_cup_serving.dart`: chỉ cảnh báo hết hạn với custody đang hoạt động/Review.
- `lib/widgets/serving/main_cup_filters.dart`: tách bộ lọc và thống kê khỏi panel.
- `lib/widgets/serving/main_cup_serving_panel.dart`: điều phối filter, refresh lifecycle, lỗi tải/thao tác và empty state.
- `lib/widgets/serving/main_order_card.dart`: hướng dẫn riêng cho Order CupV1.
- `test/main_cup_serving_flow_test.dart`: 8 test mới về workflow, confirmation, version/fence, 409, offline, resume, filter responsive và hạn claim lịch sử.

API tái sử dụng, không đổi request/response: GET `/api/v1/kitchen/cups?orderId=...`, POST `/api/v1/kitchen/cups/{cupId}/{action}` và GET staff display-names hiện có. Các action start/ready/claim/renew/release/pickup/serve giữ contract cũ.

## Kiểm thử và giới hạn

- Hai file test Cup: **15 PASS**, gồm 8 case mới; kiểm tra kích thước Android 360/393/430px.
- `flutter analyze`: **0 issues**. Formatter đã chạy trên 5 file thay đổi.
- Kiểm thử là Dart/model, widget và MockClient. Không coi là Mobile-to-Backend E2E, PostgreSQL E2E hoặc test trên điện thoại thật.
- Regression toàn bộ Flutter: **174 PASS**, exit 0, với `flutter test --no-pub --dart-define=AICOS_MAIN_API=false`. Số này đã bao gồm 15 test Cup, không cộng hai nhóm thành tổng mới.
- Lần chạy đầu phát hiện lỗi trong mã test lifecycle (await API void, sau đó assertion callback cần expectSync); đã sửa và chạy lại thành công, không tính lượt lỗi là PASS.

## Còn phụ thuộc

Public Create Order hiện chưa có cơ chế chọn CupV1 được duyệt. Vì vậy không thể dùng lượt sửa Mobile này để tạo Order CupV1 trên môi trường vận hành; flags vẫn OFF. Chuyển bàn CupV1, Manager resolution, TTL mới và Dine-in close cần duyệt riêng. Không thay chúng bằng trạng thái mock trong API Mode. Web FE chưa clone nên chưa kiểm tra client Web.
