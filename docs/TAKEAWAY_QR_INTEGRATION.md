# Takeaway QR — triển khai test-only

Ngày cập nhật: 17/11/2026. Không phải QR ngân hàng; chưa bật vận hành.

## Contract

- GET `/api/v1/payments/staff/takeaway/{orderId}/qr?branchId=...`: snapshot **read-only**; không expire attempt, query provider, publish hoặc SaveChanges.
- POST cùng path: body `{branchId, amount}`, header `Idempotency-Key`. Backend chỉ cho provider `Mock` trong Development khi `TakeawayQr:Enabled`, `TakeawayQr:AllowTestProvider` và collection ledger đã bật. Các flag mới mặc định OFF.
- Quyền: Cashier/BranchManager/BrandAdmin; POST kiểm tra lại account ở Identity, không yêu cầu ca OPEN cho QR. Chỉ Order mang về đúng tenant/branch, giá thật từ Ordering. Không tạo Bill entity và không sửa SessionBilling.
- Response: `version`, `orderId`, `branchId`, `amount`, `available`, `providerCode`, `providerIsTest`, `state`, `canCreate`, `reasonCode`, `attempt`, `qrPayload`.
- State: None/Pending/Confirmed/Failed/Unknown. `Confirmed` là view của Payment Succeeded có bằng chứng; không đổi enum ledger thành enum mới.
- Payload `aicos-mock://payment/{reference}?amount=...` là token test từ contract Mock, không phải lệnh chuyển tiền ngân hàng. `qr_flutter` render chính payload Backend, không tạo ảnh QR mẫu hoặc dùng API ảnh ngoài. Thư viện: https://pub.dev/packages/qr_flutter .

## Idempotency và khôi phục

- Key Mobile ổn định theo Order + actor, không chứa mật khẩu/token. Backend hash tenant/actor/key và request fingerprint trong Description của chính attempt (dưới giới hạn 200 ký tự), dùng PostgreSQL advisory lock theo Order và key. Không thêm bảng/cột/index/migration.
- Cùng key trả lại attempt cả sau FAILED/SUCCEEDED; đổi body/branch/order/actor bị kiểm tra. API legacy không được ghi prefix metadata reserved. Một nghĩa vụ đã có attempt không được tự tạo attempt mới.
- Cold start đọc theo orderId trước. Mất response chỉ chuyển UI Unknown, không tự Failed hoặc tự POST lại. Không biết kết quả thì không cho tạo mới.
- Worker test phục hồi checkout Mock còn thiếu bằng cùng reference; không tạo attempt mới. Attempt hết hạn không tự được phát QR mới hoặc giải phóng nghĩa vụ.
- Worker quét ledger Succeeded có marker theo trang, lặp lại không có age cutoff và phát lại PaymentSucceededEvent cho consumer idempotent. Restart bắt đầu quét lại từ ledger bền vững; không coi Redis reconnect là khôi phục event.
- Reporting dùng collection outbox/inbox hiện có, ghi cùng transaction với success. QR không thuộc Cash drawer/ShiftId, không tự đóng Order/session ở UI.

## UI

- `MainOrderDetailScreen` chỉ hiện nút QR Pay sau khi đọc capability của chính Order; Cash và precheck hiện tại giữ nguyên. Backend cũ/flag OFF không bị ép mở QR.
- `TakeawayQrPaymentScreen` dùng theme/header hiện có: Creating, Pending, Confirmed, Failed và Unknown/Recovering; loading, kiểm tra lại, tự refresh 15 giây/resume. Rời trang không hủy hoặc xác nhận thanh toán.
- Parser kiểm tra scope, amount, reference, provider test, proof và payload; bỏ preview QR khi mất kết nối hoặc response không hợp lệ. Sau quay lại đọc lại Order/settlement; Dashboard/Reporting theo refresh hiện có.

## Giới hạn còn cần duyệt

- **FAILED chưa cho thu lại**: giữ hold cho nghĩa vụ mang marker mới; chặn QR mới và Cash thay thế. Cần chốt chính sách xác minh finality/callback đến trễ và Manager xử lý trước khi mở retry tài chính mới. Không tự triển khai Refund.
- Provider ngân hàng thật, credentials, signed callback production và rollout riêng chưa được duyệt. Development-only guard không thể dùng làm rollout production.
- Idempotency dùng metadata có khóa theo mẫu Cash hiện có. Trước production cần review lại chiến lược metadata/index, audit và chi phí scan/replay; chưa tuyên bố production-ready.
- Kiểm thử vật lý Android/scan bằng ứng dụng ngân hàng không thay thế Mock E2E và chưa thực hiện.

## Kiểm thử

- Backend HTTP contract bước đầu: 3 PASS, dùng EF InMemory/recording bus, không phải PostgreSQL E2E.
- Flutter QR repository/widget: 5 PASS, HTTP doubles; gồm lost response, cold recovery, offline/FAILED/branch sai và 360/393/430px.
- Live test `takeaway_qr_live_stack_test.dart` mặc định SKIP. Chỉ bật từ runner với loopback port cao và marker trong thư mục test có guard; không nhận webhook secret.
- Lượt cuối E2E Takeaway tập trung: **27 nhóm PASS, 0 FAIL**, cluster **7709126715418345513**, exit 0. PostgreSQL/Redis/Gateway thật và Flutter HTTP thật: UI tạo PENDING, đóng view, callback trong lúc không lắng nghe, cold-reopen CONFIRMED; admission race, checkout fault injection/restart, callback trùng, Ordering offline, Redis restart, FAILED giữ hold và Cash/QR race.
- Ledger và Reporting tăng đúng **70.000đ** cho hai nghĩa vụ. QR chính 35.000đ; nghĩa vụ còn lại 35.000đ thuộc Cash hoặc QR tùy người thắng race, test kiểm tra đúng từng nhánh. QR chính ShiftId NULL; FAILED không được tính thu. Backup/restore so khớp Payment/webhook/outbox; container có sẵn giữ nguyên, stack test mới đã dọn.
- Backend Services integration regression tuần tự: **589 PASS, 51 SKIP, 0 FAIL**, gồm 4 test contract QR mới. Không tính SKIP như PostgreSQL PASS. Flutter full regression: **389 PASS, 9 SKIP, 0 FAIL**; analyzer **0 issues**. Live QR đã chạy riêng từ runner, mặc định vẫn SKIP trong regression.
- Evidence Backend: `TAKEAWAY_QR_E2E_EVIDENCE.json`, `TAKEAWAY_QR_IMPLEMENTATION.md`. Giữ lịch sử FAIL: health timeout khi cạnh tranh RAM, helper assertion quyền sai tham số, FakeAsync timer trong live harness (đã sửa khởi tạo HTTP ngoài FakeAsync), và assertion rollback SessionBilling không áp dụng cho suite Takeaway. Một lượt combined SessionBilling gặp durable-sync timeout; suite Takeaway PASS không đổi lượt đó thành PASS. Không sửa timeout/nghiệp vụ SessionBilling để làm test khớp.
- Chưa kiểm thử force-kill tiến trình tại mọi ranh giới commit hoặc force-close ứng dụng Android thật. Fault injection checkout trong PostgreSQL test là mô phỏng trạng thái sau crash, không phải SIGKILL thực tế.

## Phạm vi file

Mobile: `main_takeaway_qr_repository.dart`, `takeaway_qr_payment_screen.dart`, Order Detail/ActionBar, pubspec/lock và hai file test QR mới.
Backend: endpoint/worker Takeaway QR trong Payments, reserved metadata guard, marker hold trong Payment, Program; runner QR API/UI và tests. Mã Backend nằm trong worktree của repo AICOS-BE, không đặt trong Mobile.
