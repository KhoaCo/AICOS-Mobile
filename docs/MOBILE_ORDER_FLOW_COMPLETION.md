# Hoàn thiện chức năng Mobile: Menu → Order → Serving

Ngày: 2026-11-07. Tiếp tục code hiện có, không audit lại Phase 1 hoặc viết lại UI. Chỉ thay Mobile; không sửa Backend, chạy migration, seed, thay dữ liệu thật, credentials, flags hoặc commit/push.

## Lỗi đã sửa

### Menu và giỏ hàng

Backend `OrderEndpoints.MaxItems=50`, `MaxQuantity=99`; repository Mobile đã kiểm tra nhưng controller trước đây cho phép cộng dồn vượt 99, đến khi submit mới thất bại. Controller cũng xóa dòng đang sửa trước khi gộp với dòng khác.

- API Mode kiểm tra giới hạn trước khi thay giỏ: tối đa 50 dòng, mỗi dòng 1–99. Không clamp hoặc tách dòng âm thầm.
- Thêm/sửa/gộp tạo giỏ dự kiến và validate rồi mới thay giỏ. Sửa/gộp không hợp lệ giữ nguyên cả hai dòng cũ, ID, số lượng và tổng giá.
- Ở 50 dòng vẫn cho gộp cấu hình đã có nếu số lượng hợp lệ; chỉ chặn dòng mới vượt giới hạn.
- Nút cộng dừng ở 99; giỏ nháp không hợp lệ vẫn xem/sửa/xóa được nhưng không xác nhận/gửi. Sheet tùy chỉnh không đóng khi lưu thất bại và có thông báo lỗi.
- Giữ quy tắc Demo cũ; giới hạn API không áp đặt vào toàn bộ dữ liệu Demo.
- Không gọi trùng HTTP khi bấm tải menu liên tiếp. Nếu danh mục đang lọc không còn sau refresh thì về Tất cả, không để bộ lọc ẩn hết menu mới.

Tái sử dụng mapping sản phẩm/món ăn/combo, groups size/đường/đá/topping, giá branch và dependent options sẵn có. Không thêm topping/món giả vào API Mode, không seed database trong lượt này. Giá server khi tạo Order vẫn là nguồn xác nhận.

### Chi tiết và theo dõi Order

- Adapter đọc Order kiểm tra ID response trước khi tải tên nhân viên. Screen kiểm tra branch trước khi hiển thị hoặc đọc dữ liệu liên quan.
- Thông tin đơn/món/người gọi được hiển thị ngay khi Order tải thành công. Lỗi tải lịch sử thanh toán không được làm mất toàn bộ chi tiết vận hành.
- Khi lịch sử không tải được, hiển thị thông báo chưa tải được, không hiển thị danh sách rỗng như bằng chứng chưa từng thanh toán. Không mở nút thu tiền khi thiếu dữ liệu; không thay Cash/QR/Bill/refund/settlement business logic hoặc endpoint.
- Làm mới có thể phục hồi phần đọc lỗi. SessionExpired vẫn chuyển về đăng nhập theo luồng hiện có, không coi là lỗi tùy chọn.

### Danh sách đơn và Quầy Bar

Hai request vẫn chạy đồng thời nhưng lưu kết quả độc lập. Kitchen lỗi không làm mất trang Order tải thành công; Ordering lỗi không làm mất phiếu Kitchen tải thành công. Hiển thị lỗi/thử lại ở đúng tab, không dùng empty-state giả khi request thất bại.

Phiếu Kitchen cũ chỉ để xem khi refresh lỗi; nút pha chế và tải thêm bị chặn theo feed lỗi/busy. Thông báo lỗi chỉ được gỡ khi feed tương ứng tải thành công. Nếu một trong hai request báo SessionExpired, xóa cả hai feed, không giữ partial success của phiên hết hạn. Version guard controller cũ vẫn giữ để loại response của branch/tab trước.

## API và ảnh hưởng

| API/nhóm | Quyết định lượt này | Mobile |
| --- | --- | --- |
| GET Menu theo branch | Giữ nguyên | Bảo vệ refresh/filter; giữ options và giá branch |
| POST Orders + capabilities | Giữ nguyên | Chặn giỏ sai giới hạn trước POST; giữ key/expectedSessionId |
| GET Orders / Orders by ID | Giữ nguyên | Tải feed độc lập; kiểm tra ID/branch |
| GET Kitchen queue | Giữ nguyên | Cảnh báo stale, retry, không pha trên dữ liệu lỗi |
| GET creators/display-names | Giữ nguyên | Không bịa tên Demo khi metadata lỗi |
| Cup GET/POST | Giữ nguyên | Giữ các chức năng/guard từ lượt trước |
| Sửa/hủy sau submit, merge, Cup transfer | Chưa bổ sung | Vẫn BLOCKED theo policy/schema, không bật menu giả |

Không xóa/đổi tên/mở rộng endpoint hoặc DTO nên Web FE không cần thay request/response từ lượt này. Không có source Web FE để test client.

## File thay đổi trong lượt này

- `lib/controllers/create_order_controller.dart`: validate/atomic cart, catalog refresh.
- `lib/screens/create_order_screen.dart`: xử lý save bị từ chối và pre-submit validation.
- `lib/widgets/create_order/cart_bottom_sheet.dart`: lỗi giỏ, giới hạn cộng/xác nhận.
- `lib/repositories/main_operations_repository.dart`: Order response ID guard.
- `lib/screens/main_order_detail_screen.dart`, `lib/widgets/serving/main_order_detail_view.dart`: cô lập lỗi đọc phần lịch sử, giữ chi tiết vận hành.
- `lib/controllers/main_staff_controller.dart`, `lib/widgets/serving/main_orders_view.dart`, `lib/screens/main_staff_screen.dart`: feed lỗi/thử lại riêng và stale guard.
- Ba file test mới: `main_cart_limits_test.dart`, `main_order_read_resilience_test.dart`, `main_order_feed_resilience_test.dart`.

## Kiểm thử

12 case mới: quantity merge 99, edit merge nguyên tử, dòng 51, phục hồi nháp sai, concurrent catalog refresh/filter, cart UI disabled, sai Order ID, lịch sử lỗi/retry, sai branch, lỗi riêng từng feed, hết phiên và Kitchen stale guard.

- Nhóm test mới + adapter/cash regression liên quan: **32 PASS**.
- `flutter analyze`: **0 issues**; formatter đã chạy.
- Regression toàn bộ: **186 PASS**, log kết thúc `All tests passed!`, xác minh khi tiếp tục ngày 2026-11-11. Tổng đã bao gồm nhóm 32 và 12 case mới, không cộng thành các bộ E2E khác nhau.
- Test dùng model/controller/widget, MockClient hoặc repository double. Không gọi API thật, không coi là PostgreSQL/Redis E2E hoặc Mobile-device E2E. Regression không xác nhận catalog/ACL của máy đang chạy.
- Lần chạy đầu có lỗi finder Tooltip trong test mới và hai lint; đã sửa finder đúng IconButton, sửa lint và chạy lại PASS. Không lấy lần lỗi làm kết quả thành công.

## Chưa thể kết luận hoàn tất toàn bộ luồng

Gọi thêm món giữ expectedSessionId/idempotency đã có, nhưng close/add-more concurrency toàn hệ thống vẫn phụ thuộc thiết kế session/financial chưa duyệt. Catalog thật/giá thay đổi, public Cup mode selection, transfer/merge/sửa-hủy sau submit và Dine-in close cần các bước riêng. Pending Cup intent vẫn chưa bền vững qua app kill/đóng panel. Chưa thay chính sách TTL/Manager hoặc Payment/Bill.

Thứ tự tiếp theo: xác minh runtime/credentials và read-only catalog theo branch; sau đó chạy Create/Add-more/Serving trong stack test cô lập có fixtures được duyệt. Không dùng database vận hành cho mutation test hoặc bật feature để vượt blocker.
