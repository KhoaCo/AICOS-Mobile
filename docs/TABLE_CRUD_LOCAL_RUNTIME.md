# CRUD — bật Backend local ngày 23/11/2026

Checkpoint 24/11: Docker Engine đã tắt, ADB không có thiết bị; người dùng chọn làm Mobile độc lập trước. Không tự khởi động lại stack. Biên bản bên dưới ghi kết quả runtime ngày 23/11, không khẳng định hiện đang chạy. Xem [cập nhật UX Mobile](TABLE_CRUD_MOBILE_UX_VALIDATION.md).

**Runtime smoke PASS: 13 nhóm kiểm tra.** Người dùng duyệt tiếp tục sau Gate SQL. Đã bật API hủy cả đơn an toàn và giảm giá thủ công trên Docker local; không áp dụng SQL mới hoặc thử thay đổi đơn thật.

## Đang chạy

- PostgreSQL đúng container/cluster `7703616372368646182`, Redis.
- Identity, Menu, Table và Gateway: khởi động lại đúng container/image cũ, không recreate.
- Kitchen, Ordering và Payments: image mới từ worktree BE tích hợp đã kiểm thử. Container cũ được giữ ở trạng thái dừng, không xóa.
- Reporting, Workforce, Customer, AI và các stack khác giữ nguyên trạng thái; không tự bật toàn bộ Backend.

Ordering bật `SessionDiscount.Enabled/GuardEnabled` và `OrderCancellation.Enabled/GuardEnabled/DispatcherEnabled`. Kitchen bật cancellation guard trước khi Ordering nhận yêu cầu hủy. Đã chạy Ordering ở bước guard-only trước khi bật API ghi. Payments dùng image tương thích để giữ lỗi consistency của Ordering khi thanh toán.

Giữ nguyên mật khẩu DB/JWT, thông số SessionBilling/Cash/QR và các cổng hiện có. Machine key hủy đơn riêng được bảo vệ bằng DPAPI CurrentUser tại `%LOCALAPPDATA%/AICOS/order-cancellation-local/machine-key.dpapi`; không lưu plaintext vào Git/log. `MigrateOnStartup=false`, seed/expiry/print worker vẫn tắt, Apriori background được tắt. Không bật thêm Kitchen Admission, CupV1, Item Transfer V2 hoặc thanh toán nhóm.

## Các API đã có trên runtime

- `GET/POST /api/v1/orders/{orderId}/cancellation` và POST retry theo operation đã có.
- `GET/PUT /api/v1/orders/qr/sessions/{sessionId}/manual-discount`.
- Internal cancellation reserve/commit/abort dùng machine key riêng; Mobile không gọi trực tiếp.

Các API vẫn yêu cầu tài khoản/quyền hợp lệ, branch scope, phiên chưa khóa/PAID và fingerprint mới. Hủy chỉ áp dụng cả đơn Dine-in phù hợp, trước khi Bar nhận/pha/in/Claim; không coi mọi đơn đều có thể hủy. Quy tắc giảm giá không thay đổi: có lý do, không cộng promo, không về 0đ, phải kiểm tra/lưu lại sau thay đổi món.

## Bằng chứng và giới hạn

- Ba image Docker build PASS. Sáu service `health/live` và `health/ready` đều 200; metadata qua Gateway 200.
- Gateway `/` và `/health/live` 200. Gateway **không có `/health/ready`**: probe ban đầu trả 404, đã đối chiếu source và sửa bộ kiểm tra; không sửa/restart Gateway để làm test PASS.
- OpenAPI Ordering chứa hai route CRUD. GET hủy/giảm giá/Bill/Barista qua Gateway trả **401** với token thiếu hoặc sai.
- Billing machine GET trả 200 với key hiện có, 401 khi thiếu. Không gọi POST để thử cancellation machine auth trên dữ liệu local; luồng đó đã được E2E cô lập kiểm chứng trước đây.
- **31 bảng Ordering/Kitchen giữ nguyên schema và dữ liệu so với snapshot Gate SQL trước startup.** Sáu database Identity/Menu/Table/Ordering/Kitchen/Payment giữ nguyên fingerprint trong cửa sổ smoke GET đã hiệu chỉnh. Bốn DB còn lại không có fingerprint trước startup được lưu bởi runner đầu, nên không tuyên bố đã so sánh đủ sáu DB xuyên startup.
- Giữ nguyên 18 Bill events cũ, tất cả đã ACK; không có event pending. Ba bảng audit/journal hủy/giảm giá vẫn rỗng. Không tạo Payment, giảm giá, hủy đơn, đóng phiên, tài khoản hoặc JWT.
- Runner ban đầu dừng trước startup do lỗi truyền stdin `docker exec -i`, guard so Redis cho Gateway không dùng Redis và guard coi cả event đã ACK là pending. Đã chẩn đoán chỉ đọc, sửa runner và giữ kiểm tra cluster/quyền/JWT/fingerprint. Không bypass guard bằng xóa dữ liệu.

Kiểm thử trước rollout: Flutter **752 PASS / 10 SKIP**, analyzer 0; Backend focused **51 PASS**, exact SQL PostgreSQL **1 PASS**; CRUD E2E cô lập **26 PASS / 1 nhóm chính sách BLOCKED**. Không chạy lại full suite cho thay đổi tài liệu/runtime này, không cộng các lần test chồng lặp.

## Dùng Mobile

Gateway local: `http://127.0.0.1:8081`, Main API vẫn là mặc định. ADB hiện **không thấy thiết bị**; chưa kiểm tra màn CRUD trên điện thoại trong lượt này.

Cắm điện thoại/bật USB debugging rồi dùng runner hiện có để kiểm tra kết nối trước khi chạy app:

```powershell
powershell -ExecutionPolicy Bypass -File scripts/run-local.ps1
```

Runner thiết lập ADB reverse khi cần; không tự thay mapping đang trỏ nơi khác. Không nhập lại credentials Backend hoặc tự chạy toàn bộ Compose bằng cấu hình mặc định vì có thể bật migration/đổi image cũ.

## Còn chặn

Sửa/hủy từng ly sau submit, ghép hai phiên có khách, thu tiền nhóm và đóng phiên không thu tiền vẫn chưa được duyệt contract. Admission/transfer worker đang giữ OFF theo cấu hình cũ; không tuyên bố khôi phục offline hoặc chuyển bàn mới đã được bật bởi gate này.

Chưa gọi login hoặc GET nghiệp vụ bằng JWT hợp lệ, chưa kiểm thử UI trên điện thoại/Web FE/máy in/ngân hàng thật. Không commit/push. Biên bản BE: `%TEMP%/aicos-payment-main-integration-20261119/docs/TABLE_CRUD_LOCAL_RUNTIME_RESULT.json` và `TABLE_CRUD_LOCAL_RUNTIME.md`.
