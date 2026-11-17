# Tiếp tục Cash thiết bị thật và QR — 17/11/2026

## Điện thoại và Backend local

- OPPO CPH2333 / ADB `506e58f8` đã authorized. Build debug, cài và mở app Main API thành công; foreground `com.example.aicos_mobile.MainActivity`, log Flutter/AndroidRuntime riêng PID app không có error lúc kiểm tra.
- Dùng lại `scripts/run-local.ps1 -PrepareOnly`, USB reverse `8081 → 8081`, HTTP từ Android tới Gateway **200**. Không đổi IP, Firewall, PostgreSQL security, credentials hay Gradle.
- Các container Backend local đều dừng trước bước này. Đã start lại đúng 13 container hiện có, giữ ID/image/env, kiểm tra migration/seed OFF và health từng service. Không recreate hoặc bật SessionBilling/QR/worker.
- PostgreSQL cluster **7703616372368646182**. Hash snapshot schema/data READ ONLY của cả 10 database khớp trước/sau startup; không gọi API ghi, login, mở ca hoặc thu tiền. Dữ liệu không được xuất vào log/tài liệu.
- Đây là **device startup/connectivity PASS**, chưa phải Cash E2E trên điện thoại: SessionBilling local vẫn OFF, không được tự bật hoặc tạo giao dịch vận hành để kiểm thử.

## QR Mobile

- Giữ `BillPaymentScreen` và API `MainSessionBillRepository.createQr` hiện có. Sau tạo QR thành công, mở `SessionQrPaymentScreen`; Bill Detail có nút xem lại giao dịch QR đang có.
- Trang QR dùng lại `SessionBillBackendPanel` và `OperationalRefreshScope`: GET sau khi mở, tự refresh 15 giây/lúc resume khi còn chưa PAID, refresh thủ công, phục hồi lỗi đọc. Không POST khi polling hoặc mở lại trang.
- Chỉ hiển thị PAID khi repository đọc bằng chứng SUCCEEDED/đúng tổng tiền/PaidAt hợp lệ. Trang trạng thái chỉ gửi GET, không xác nhận QR trên Mobile, không tự đóng phiên hoặc chuyển sang Cash khi chưa rõ kết quả. Retry uncertain vẫn ở Bill Detail, dùng lại key/body cũ trong repository, không nhân đôi luồng ghi ở trang QR.
- Hợp đồng QR Bill hiện chỉ cho **Mock**, cảnh báo thử nghiệm trước khi tạo và khi xem giao dịch. Checkout URL Mock chỉ là thông tin thử nghiệm, không tự tạo mã QR ngân hàng hoặc mở trang thanh toán không được xác minh.
- Không mở QR Takeaway, không thêm contract Backend hoặc schema. SERVER+CASHIER thật, global Bill counts, gross/net/refund/Manager và Item Transfer V2 vẫn cần phê duyệt/contract riêng.

## Files và kiểm thử

- Mobile: `lib/screens/session_qr_payment_screen.dart`, nối từ `session_bill_detail_screen.dart`; `SessionBillBackendPanel` nhận action xem QR và ẩn close trên trang QR.
- Widget tests: `test/session_qr_payment_screen_test.dart` — polling PENDING/PAID, không ghi/đóng phiên, offline/read retry, tạo và mở lại một QR; responsive 360/393/430px.
- Live test: `test/session_qr_live_stack_test.dart`. Mặc định SKIP. Chỉ nhận Gateway loopback port >=32768 và marker trong thư mục `aicos-bill-e2e-*` của runner; xác nhận PENDING trên UI rồi fixture Node mới gửi callback ký. Flutter không giữ webhook secret.
- Backend reviewed worktree: chỉ thêm `scripts/tests/session-qr-ui-flow.mjs` và nhánh tùy chọn trong `session-billing-stack-flow.mjs`; không sửa code service/API. Bật riêng bằng env `AICOS_QR_UI_TEST=true` trong runner cô lập. Giữ nguyên lượng tiền của fixture hiện có, không thêm khoản thu để thay đổi kỳ vọng đối soát.
- Kết quả cuối ghi tại `IMPLEMENTATION_LOG.md`; không cộng unit/widget MockClient vào số nhóm PostgreSQL E2E. Không deploy, commit/push hoặc bật feature vận hành.

## Kết quả E2E cuối

Flutter regression cuối: **373 PASS, 8 SKIP**, analyzer **0 issues**, QR widget tests riêng **5 PASS** không cộng dồn. ADB cuối không còn thiết bị: bản QR cuối chưa được cài/test trên điện thoại; device startup PASS ở đầu bước không phải bằng chứng Cash/QR trên thiết bị thật.

**58 nhóm PASS, 0 FAIL, 3 BLOCKED**, exit 0; PostgreSQL test cluster **7709090157328588841**. UI Flutter tạo đúng một PENDING, Payments restart không mất attempt, Node fixture gửi callback ký (sai chữ ký 401/duplicate hợp lệ xử lý một lần), polling đọc proof rồi hiện PAID, quay lại Bill mà không tạo Cash hoặc tự đóng phiên. Đối soát Cash/QR, ca thu ngân, Reporting/Dashboard và khôi phục offline vẫn PASS.

Trạng thái/ID/image/start time của toàn bộ container có sẵn giữ nguyên; stack test mới đã được dọn. Ba BLOCKED vẫn là gross/net/refund/Manager, Identity đa role thật và tổng Bill toàn chi nhánh. QR Mang về cần duyệt contract theo `TAKEAWAY_QR_CONTRACT_REVIEW.md`; không phải chưa có toàn bộ API payment.

Lần QR trước cluster 7708830465671856169 dừng với 36 PASS/1 FAIL ở live test sau callback. Harness đã được sửa để chờ refresh/khung hình hoàn tất và cuộn các control lazy trước khi tap. Không lấy kết quả callback Backend làm kết quả UI; fresh E2E PASS ở trên là bằng chứng mới. Stack cũ đã stopped/mất tmpfs nên không restart để giả giữ dữ liệu; chỉ dọn đúng test containers/network với guard, không xóa volume.

Evidence Backend: `docs/CASH_PRECHECK_E2E_EVIDENCE.json` và `docs/SESSION_QR_UI_E2E.md`. File JSON luôn là lần chạy mới nhất, các checkpoint cũ giữ số liệu theo thời điểm trong Implementation Log.
