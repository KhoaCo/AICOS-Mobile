# payOS cho Staff Mobile — 20/11/2026

Cập nhật runtime: đã thay **riêng Payments local** bằng image đã build/test, kiểm tra browser read-only PASS, giữ nguyên dữ liệu/credentials/flags. payOS creation vẫn OFF, chưa mở tunnel/nhập keys/thử tiền. Backend full mới 1.030 PASS/69 SKIP; Mobile focused mới 40 PASS và analyzer 0 issues. Chi tiết trong Backend `docs/PAYOS_LOCAL_RUNTIME_AND_GIT.md`; các mốc “chưa thay image” dưới đây là lịch sử trước gate này.

Đã tích hợp source Bill phiên bàn và đơn mang về. Backend vẫn để `StaffPaymentsEnabled=false`; chưa cấu hình khóa thật/URL công khai, thay image hoặc gửi giao dịch ngân hàng.

## Backend main hiện có gì?

`origin/main` tại `de7e011` đã có PayOsGateway, xác minh webhook và payment theo orderId. ReturnUrl mặc định vẫn là `http://localhost:8080/api/v1/payments/payos/return`, ResultPageUrl là `http://localhost:8443/thanh-toan/ket-qua`. Kiểm tra local chỉ đọc không tìm thấy provider PayOS hoặc cấu hình khóa/URL tương ứng. Có kênh liên kết ngân hàng chưa đồng nghĩa Backend đã được cấu hình.

Source Backend được hoàn thiện tại worktree `%TEMP%/aicos-payment-main-integration-20261119`, branch `be/payment-main-integration-20261119`; chưa thay Backend local bằng main đang merge. Không đưa code Backend vào Mobile.

## API và luồng

| Luồng | Contract |
|---|---|
| Bill tại bàn | GET Bill theo sessionId trả `qrAvailable`, `qrProviderCode`; POST QR hiện có gửi provider Backend chọn, fingerprint và Idempotency-Key |
| Kiểm tra Bill payOS | POST `/api/v1/payments/bills/{billId}/payments/{paymentId}/query` |
| Mang về | GET/POST `/api/v1/payments/staff/takeaway/{orderId}/payos`, V3, `providerIsTest=false` |
| Kiểm tra mang về | POST cùng path + `/{paymentId}/query?branchId=...` |

- Giữ theme/navigation. **QR ngân hàng (24/11/2026, code + test, chưa chạy với payOS thật):** khi Backend trả `bankQrPayload` + `bankQrFormat="VietQR-EMV"` cho attempt PENDING, Mobile tự kiểm lại (CRC-16, QR động, VND/VN, đúng số tiền) bằng `lib/utils/vietqr_payload.dart` rồi chỉ vẽ QR đó để app ngân hàng quét trực tiếp. Không có/không hợp lệ ⇒ quay về QR URL checkout payOS (kiểm tra HTTPS/host, quét để mở trang payOS) kèm dòng "Chưa có QR ngân hàng cho giao dịch này"; Mobile **không bao giờ** dựng payload ngân hàng từ URL checkout. Hợp đồng và gate: `REAL_PAYOS_R0_READINESS.md`, `REAL_PAYOS_ACTIVATION_RUNBOOK.md`.
- GET polling/khôi phục không tạo payment và không gọi provider. Nút kiểm tra gọi API xác minh riêng, có loading/error/retry.
- Mobile chỉ hiện thành công từ bằng chứng Backend; không suy ra PAID từ redirect/timeout hoặc tự đóng phiên.
- Mất ACK tạo QR giữ intent cũ; retry không tạo giao dịch mới. Chưa có checkout URL thì chờ xác minh. Attempt payOS thất bại/hết hạn vẫn giữ để đối soát trước khi thay Cash/QR; không tự release/refund.
- QR không yêu cầu ca Cash OPEN, không ghi ngăn kéo Cash. Không thay mô hình Session Bill hoặc tạo Bill cho Takeaway.
- Demo/Mock và consumer ZaloPay sandbox tường minh vẫn riêng biệt. Main Takeaway dùng PayOS V3, không gắn nhãn sandbox cho tiền thật.

## File liên quan

- Model/repository: `lib/models/session_backend_bill.dart`, `lib/repositories/main_session_bill_repository.dart`, `lib/repositories/main_takeaway_qr_repository.dart`.
- `lib/screens/`: `main_order_detail_screen.dart`, `session_bill_detail_screen.dart`, `session_qr_payment_screen.dart`, `takeaway_qr_payment_screen.dart`.
- Widget: `lib/widgets/billing/payment_checkout_qr.dart`, `session_bill_backend_panel.dart`; URL guard: `lib/utils/payment_checkout_urls.dart`.
- Tests mới: `test/payos_payment_test.dart`. Backend: `docs/PAYOS_STAFF_PAYMENTS.md` ghi API/file/quy trình cấu hình.

## Kết quả thực tế

- Flutter full **436 PASS, 9 SKIP**, analyzer **0 issues**; focused QR/Bill **34 PASS**, render 360/393/430px. HTTP doubles, không phải điện thoại/ngân hàng E2E.
- Backend full **1.024 PASS, 69 SKIP**; focused sau chỉnh sửa cuối **78 PASS, 0 SKIP**. Không cộng focused vào tổng regression.
- PostgreSQL scratch **25 PASS, 0 SKIP**: migration/rollback, Bill, cancellation, Takeaway sandbox và payOS. Provider/auth/service HTTP vẫn là doubles; không phải Gateway/Redis/Reporting delivery E2E.
- Lượt PostgreSQL cuối: cluster `7709937460186411043`, 8 stage PASS, exit 0, đã dọn scratch. QR vẫn PASS khi Cash yêu cầu ca OPEN nhưng không có ca mở. Checksum 26 file SQL/EF proposal PASS. Focused 78 PASS trước dòng che HTTP headers bổ sung; cấu hình này đã được build/test trong các stage PostgreSQL cuối. Lượt lặp focused thêm chưa chạy do hệ thống duyệt lệnh hết giới hạn, không phải test FAIL.
- NOT RUN: ngân hàng thật, webhook HTTPS công khai, Web FE, điện thoại và đối soát Reporting toàn stack cho payOS mới.

## Trước khi bật

Trạng thái ban đầu sau duyệt **chuẩn bị** tunnel: Backend có runbook `docs/PAYOS_LOCAL_WEBHOOK_TUNNEL.md` và cấu hình proxy chỉ webhook; Compose parse PASS với dữ liệu giả. Khi đó chưa mở tunnel/tải image/cài công cụ/bật feature. Return/result HTTPS vẫn cần review riêng; chưa thể dùng cấu hình webhook-only để tạo giao dịch thật.

Cập nhật sau kiểm thử được duyệt: Nginx thật + fake upstream đạt **6/6 nhóm PASS** trên internal network, không host port; body/header/path/method/body-size được kiểm tra. Đã tải image Nginx stable riêng do cache cũ lỗi, sửa temp paths để giữ read-only, dọn scratch và xác minh 17 container cũ không đổi. Chưa cài cloudflared/mở URL công khai/gọi ngân hàng. Return/result đang có đề xuất riêng, chưa mở route mới.

Sau phê duyệt hai GET: source đã thêm return chỉ đọc và trang kết quả HTML trung lập. Backend focused **83 PASS/0 SKIP**, Nginx HTTP **9/9 PASS**. Staff return không query ngân hàng; proxy ép readonly cho cả legacy return, không tin tham số PAID. Trang `/payos/result` không xác nhận tiền. Runtime vẫn chưa đổi; cần Payment image mới và safe capability probe không orderCode trước khi mở tunnel. Python chỉ dùng cho fixture HTTP test trong Backend, không thuộc Mobile/luồng tiền.

1. Xác minh tenant/chi nhánh, quyền sở hữu kênh và tài khoản nhận. Bản đầu pin một kênh cho một tenant.
2. Nhập Client ID/API key/Checksum key bằng prompt ẩn `scripts/Save-PayOsLocalCredentials.ps1` của Backend. Helper chỉ lưu DPAPI ngoài Git; không tự cấu hình provider/bật feature. Không gửi khóa qua chat.
3. Duyệt URL HTTPS công khai, register webhook, cấu hình provider/merchant và review cập nhật riêng Payment image. Không tự tạo tunnel hoặc bật toàn stack.
4. Sau duyệt riêng mới thử số tiền nhỏ đã thống nhất; đối chiếu ngân hàng → Payment/Bill → outbox → Reporting. payOS không có sandbox riêng.
5. Khi tắt tạo mới, giữ callback/query và khóa cũ để xử lý tiền đến trễ. Không về image không hiểu Bill payOS khi còn intent chưa đối soát.

Phiên S01 có khoản Cash cũ 208.000đ vẫn cần đối soát riêng; không dùng để thử hoặc thu lại tiền.

Không migration mới, không thay database vận hành, không bật feature, deploy/commit/push.
