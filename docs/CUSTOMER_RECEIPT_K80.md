# Hóa đơn khách hàng K80

## Nội dung và dữ liệu

- Tái sử dụng các document tạm tính/đã thanh toán/Takeaway; `CustomerReceipt` chỉ là snapshot để hiển thị/in, không phải Bill entity hoặc ledger mới.
- Header dùng logo AICOS chính thức, tên/địa chỉ/hotline từ GET Identity branch. Kiểm tra branch ID trước khi hiển thị; không tự điền địa chỉ/hotline minh họa.
- Dine-in: quote theo Session Bill; hóa đơn PAID chỉ lấy `bill.lines` và bằng chứng thanh toán Backend. Không tính lại từ Menu hoặc thanh toán riêng Order.
- Takeaway: Order snapshot + Payments history + settlement theo orderId. Không gọi endpoint receipt legacy có tác dụng tăng print count.
- Món gồm STT, tên, size/đường/đá/topping từ snapshot, ghi chú, SL, đơn giá và thành tiền; tên/topping dài xuống dòng.
- Chỉ in khoản giảm giá/thuế/phí có dữ liệu. Không có dòng “Còn phải thu”.
- Tạm tính: **PHIẾU TẠM TÍNH – CHƯA THANH TOÁN**. PAID: **HÓA ĐƠN THANH TOÁN**, có phương thức, thời gian xác nhận và mã giao dịch hợp lệ.
- Cash chỉ hiện tiền khách đưa/thối nếu Backend cung cấp đủ và khớp. QR PENDING không được in như PAID. Mock có cảnh báo kiểm thử.
- Footer cảm ơn; chưa có URL đánh giá/ưu đãi thật được cấu hình nên không tạo QR minh họa.

## Preview và in

- Các preview dùng chung `CustomerReceiptPreview` / `CustomerReceiptPaper`: loading, lỗi/retry, In hóa đơn, Quay lại, sao chép HTML.
- Trước mỗi lần in/in lại/export, đọc lại bằng chứng và thông tin cửa hàng. Lỗi mạng hoặc proof không hợp lệ chặn in; không tiếp tục dùng snapshot cũ như đã được xác minh.
- Nếu đọc lại thất bại: gỡ bản preview cũ, vô hiệu hóa in/export và hiển thị nút tải lại; chỉ khôi phục preview khi đọc dữ liệu thành công. Nếu chỉ adapter/máy in lỗi sau khi đã xác minh dữ liệu, giữ preview và cho in lại. Tải lại xóa thông báo in cũ.
- HTML nhúng logo thật, escape dữ liệu, không phụ thuộc network/script; chỉ chấp nhận data URI ảnh hợp lệ.
- Android adapter `CustomerReceiptPrinter.kt` dùng PrintManager/WebView, media K80 80mm, đơn sắc, chiều dài theo nội dung, chặn mạng/JavaScript/file access và request trùng.
- “Đã mở hộp thoại in Android” chỉ xác nhận mở dialog, chưa xác nhận máy in đã in. Không đổi Payment, Session hoặc print count Backend.
- Cần Android print service/driver tương thích máy in. Chưa có ESC/POS Bluetooth/TCP trực tiếp; platform khác vẫn có export HTML nhưng chưa có adapter in native tương ứng.
- Không xác nhận hỗ trợ tiếng Việt/logo/độ dài giấy trên K80 thật khi chưa thử thiết bị. Giới hạn media dài 5080mm cần kiểm tra với driver khi bill cực dài.

## File chính

- Models/repository: `customer_receipt.dart`, `customer_receipt_repository.dart`, parser optional tendered/change trong `session_backend_bill.dart`.
- Document adapters: `session_estimate_document.dart`, `session_paid_invoice_document.dart`, `takeaway_receipt_document.dart`.
- Callers: `session_bill_detail_screen.dart`, `main_order_detail_screen.dart`, ba preview hiện có.
- Print: `customer_receipt_printer.dart`, Android MainActivity và CustomerReceiptPrinter.

## Kết quả kiểm tra 17/11/2026

- Flutter regression: **382 PASS, 8 SKIP**, Demo flag `--dart-define=AICOS_MAIN_API=false`.
- K80 targeted: **9 PASS**, gồm snapshot, Cash/QR proof, 35 món/topping dài ở 360/393/430px, retry/reprint, lỗi printer, lỗi xác minh. Các test này nằm trong regression, không cộng dồn.
- Contract/preview test bổ sung: **2 PASS**; HTTP client và printer channel giả lập. Xác minh chỉ đọc GET branch/invoice, không gọi lệnh tài chính hoặc receipt legacy. Không coi đây là PostgreSQL E2E.
- `flutter analyze`: **0 issues**; `flutter build apk --debug`: **PASS** (bản build cuối 31,3 giây); `git diff --check`: **PASS**.
- Không chạy Backend regression/E2E mới vì không sửa Backend API hoặc nghiệp vụ. Các live test SKIP không được tính PASS.
- Máy in thật, offline thực tế trên điện thoại và iOS/macOS: **NOT RUN**. Không thay đổi database, migration, secrets, feature flags; không commit/push.

## Kiểm tra bổ sung — revalidation 17/11/2026

- Sửa `customer_receipt_preview.dart`, mở rộng test `customer_receipt_k80_test.dart` để xác minh gỡ snapshot cũ, chặn in, retry vẫn lỗi, phục hồi và thử in lại.
- Suite K80 + receipt API + Session Bill screen: **22 PASS, 0 FAIL**; HTTP/printer dùng test doubles, không phải E2E PostgreSQL hoặc thiết bị thật. Không cộng số này vào regression 382 PASS ở trên.
- Lần chạy ban đầu không compile do thiếu/sai vị trí import trong test mới; đã sửa và chạy lại toàn bộ nhóm thành công.
