# Sửa Hóa đơn thu ngân và điều hướng thanh toán — 17/11/2026

## Hai nguyên nhân

1. Runtime Ordering/Payments tắt SessionBilling, GET Bill trả 503. Schema và quyền theo cột đã có; không phải lỗi USB hoặc thiếu toàn bộ API.
2. Chi tiết bàn truyền `paymentRequested=true` nhưng Session Bill chưa xử lý intent này. User vẫn thấy Bill Detail và selector cũ, thay vì trang thanh toán dùng chung với Takeaway.

## Mobile

- `SessionBillDetailScreen` xử lý payment intent đúng một lần sau đọc Bill thành công. Bill hợp lệ mở `BillPaymentScreen`; QR đang PENDING mở trang trạng thái, không tạo giao dịch mới. Bill lỗi/thiếu quyền/PAID không mở form mới.
- Main API bỏ selector Cash/QR nhúng trong Bill Detail; chọn phương thức nằm tại trang checkout dùng chung. Demo giữ UI cũ và không giả thanh toán Backend.
- Giữ precheck Cash, fresh quote/session và idempotency. Điều hướng không POST nhận tiền hoặc đóng phiên.
- Client giữ `errorCode` có cấu trúc và dùng thông báo tiếng Việt đã map. Phiên rỗng không thành hóa đơn 0đ; phiên legacy có tiền hiện cảnh báo đúng bàn, vẫn tải các Bill hợp lệ khác.
- QR chưa được bật hiển thị đúng lý do, không còn mô tả như thiếu toàn bộ Backend.

## Backend local được người dùng duyệt riêng

- Ngày 17/11 người dùng xác nhận “Duyệt bật Bill/Cash local” sau backup/preflight, giữ QR OFF và không migration/test thu tiền thật.
- Target Docker cluster 7703616372368646182: aicos_ordering.ordering, aicos_payment.payment, aicos_kitchen.kitchen, aicos_table_reservation.table_reservation.
- Preflight: năm bảng Bill đã có và rỗng; quyền SELECT/INSERT và UPDATE từng cột khớp proposal. Có 6 phiên mở, trong đó **S01 có 1 Order đã thanh toán theo luồng cũ**. Không reset, ghép tiền cũ vào Bill mới hoặc tự đóng S01; guard `billing.legacy_payment` giữ chặn thu lại.
- Dừng riêng bốn writer; backup custom-format bốn database vào thư mục private ngoài Git, ACL riêng, SHA256/PGDMP header và pg_dump exit code PASS. Chưa chạy restore drill mới trong bước này.
- Tạo machine key riêng lưu DPAPI, không log/source/Git; không đổi JWT hay mật khẩu DB. Recreate đúng Ordering/Kitchen/Table/Payments trên cùng image, giữ cấu hình khác; Billing/Cash ON, QR OFF, MigrateOnStartup=false. Barista API ON và worker in vẫn OFF.
- Machine-auth GET và health/Gateway PASS; fingerprint toàn bộ bảng bốn database và container khác giữ nguyên. Không gọi payment POST, đăng nhập hoặc đóng phiên thật để smoke.
- Evidence Backend (worktree main-sync): `docs/LOCAL_BILL_CASH_ACTIVATION_RESULT.json`, `scripts/Enable-LocalBillCash.mjs`. Script là one-shot: không chạy lại sau khi có Bill/giao dịch; sẽ dừng ở preflight để tránh tự xử lý tiền lịch sử.
- Trạng thái ON nằm trong cấu hình các container hiện có và được giữ khi docker start/restart. Không chạy Compose mặc định để thay các container này: template smoke/global vẫn OFF và tag local có thể khác image đã kiểm thử. Rollout/recreate sau phải có bước bảo toàn key/flags/image/credentials phù hợp.
- Collections dispatcher vẫn giữ cấu hình cũ OFF; chưa bật đối soát tự động Reporting hoặc thay ca. Không gọi sự sẵn sàng của Bill/Cash là đã triển khai toàn bộ Reporting/QR production.

## Kiểm thử và giới hạn

- Kết quả cuối: full Flutter **392 PASS / 9 SKIP / 0 FAIL**, analyzer **0 issues**, `git diff --check` PASS. Live/E2E bị SKIP không được tính là đã kiểm thử trên điện thoại hoặc database thật.
- Hai lượt targeted: 46 PASS và 35 PASS, có chồng lặp, không cộng thành 81. Có case intent vào checkout và chặn khi 503, Cash responsive, Dashboard bỏ phiên rỗng/giữ cảnh báo legacy.
- Analyzer 0 issues. Full regression và APK được ghi bổ sung trong Implementation Log sau khi hoàn tất.
- Regression lượt đầu: 388 PASS, 9 SKIP, 4 FAIL do test vẫn tìm selector cũ. Đã cập nhật kiểm tra Bill Main không còn selector và test QR chọn `QR Pay` tại checkout dùng chung; chạy lại hai file liên quan: 25 PASS.
- APK debug Main API đã build thành công với Gateway USB 8081. Chưa cài vào máy thật vì ADB không thấy thiết bị ở lần kiểm tra cuối. Gateway/Identity kiểm tra lại trả 200, 13 container đang chạy; không restart thêm container để xử lý lần timeout readiness đầu tiên.
- Chưa tự nhận tiền trên điện thoại; user cần đăng nhập/refresh bản mới và tự xác nhận nghiệp vụ. Không bật QR ngân hàng, Refund, Split Bill hay Item Transfer V2. Không commit/push.
