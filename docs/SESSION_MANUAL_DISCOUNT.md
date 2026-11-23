# Giảm giá thủ công hóa đơn phiên bàn — 18/11/2026

Runtime local mới nhất: **API giảm giá và guard đã bật, smoke chỉ đọc PASS**, không thử thay đổi Bill thật. [Biên bản runtime](TABLE_CRUD_LOCAL_RUNTIME.md). Các đoạn “chưa bật/cần activation” bên dưới là checkpoint lịch sử trước gate runtime được duyệt; quy tắc giảm giá giữ nguyên.

Checkpoint 23/11/2026: hai đường vào form dùng chung yêu cầu chưa xác minh theo tenant/actor/branch/session. Thoát/tải lại cần xác nhận bỏ nội dung; sau tải lại dựng lại form từ dữ liệu Backend. Không thay chính sách giảm giá. **Bảng audit/quyền local đã áp dụng theo Gate SQL; API chưa bật.** E2E cô lập đã xác minh giảm giá 7.000 trên 70.000, retry sau mất ACK không tạo audit trùng. Xem [kết quả Gate SQL](TABLE_CRUD_LOCAL_SQL_GATE.md).

## Trạng thái

Đã code Backend và Mobile; **schema/ACL local đã đủ, chưa triển khai/bật API trên Backend local**. Gate SQL không tạo giảm giá hoặc thay đổi dòng nghiệp vụ. Cần duyệt activation riêng; không tự commit/push.

## Quy tắc người dùng đã chọn

- Thu ngân/quản lý nhập **số tiền VND hoặc %**, bắt buộc lý do 5–250 ký tự; chưa tự giảm theo hạng khách thân thiết.
- Không cộng dồn khuyến mãi, không giảm Bill về 0đ/100%, không sửa Bill đã khóa thu tiền hoặc PAID.
- Giá trị mới **thay thế** mức giảm cũ; nhập 0 để gỡ, vẫn lưu audit.
- Gọi thêm/hủy món thì thu ngân kiểm tra và lưu lại giảm giá trên Bill mới; không tự áp % lên món gọi thêm. Backend chặn checkout nếu chưa duyệt lại.
- Chỉ áp dụng phiên bàn Dine-in Staff chưa thanh toán; chưa giảm giá Takeaway, chưa Refund, chưa thu từng nhóm tách bill hoặc ghép hai phiên có khách.

## Mobile

Menu ba chấm → Giảm giá/điều chỉnh bill → đọc trạng thái Backend → nhập %/VND + lý do → xác nhận → gửi đúng quote/revision và idempotency key → đọc lại Backend. Chỉ hiển thị số tiền đã xác minh; không trừ tiền cục bộ hoặc tạo Payment.

- Mất phản hồi: giữ nguyên body/key, khóa tạo yêu cầu mới, có nút **Xác minh yêu cầu cũ**.
- 409: bỏ quote cũ và yêu cầu tải lại, không retry tự động với fingerprint mới.
- Receipt retry chỉ chứng minh một lần lưu trước đó: sau ACK phải GET lại trạng thái hiện tại; không mở sửa từ receipt cũ khi Bill đã thanh toán.
- Sau crash/mở lại: luôn GET trước, giá trị là phép thay thế, không phải cộng thêm một lần giảm. Không khẳng định lưu thành công khi chưa đọc được Backend.
- Feature OFF/API cũ/thiếu quyền/mất kết nối: không có form cho phép ghi.
- Bill `quote.manualDiscountReviewRequired=true`: khóa thu tiền **trước form Cash**, hiển thị cảnh báo và nút **Kiểm tra giảm giá**. Backend Freeze vẫn kiểm tra lại, kể cả Web/client cũ.

## API

GET/PUT `/api/v1/orders/qr/sessions/{sessionId}/manual-discount`.

PUT: `expectedFingerprint`, `expectedRevision`, `mode: AMOUNT|PERCENT`, `value`, `reason`; header `Idempotency-Key`. GET trả `canEdit`, `reasonCode`, `reviewRequired`, revision/fingerprint, subtotal/discount/total và operationId. Kiểm tra session/branch, đơn vị VND và tổng tiền trước khi hiển thị.

Shared Bill Quote thêm `manualDiscountReviewRequired` theo hướng additive, chỉ serialize khi true; payload cũ không có field này vẫn được hỗ trợ. Flag sai kiểu bị chặn, không tự coi là được phép thu.

## File Mobile

- `lib/models/session_discount.dart`, `lib/repositories/main_session_discount_repository.dart`.
- `lib/screens/main_session_discount_screen.dart`, `lib/widgets/billing/session_discount_form.dart`.
- `main_table_action_handler.dart`, `main_table_detail_screen.dart`: nối menu, refresh phiên sau quay lại.
- `main_backend_client.dart`: thông báo mã lỗi đã allowlist.
- `session_backend_bill.dart`, `session_bill_detail_screen.dart`, `session_bill_backend_panel.dart`: chặn form Cash và lối vào kiểm tra giảm giá.
- `test/session_discount_test.dart`, `test/main_table_menu_test.dart`, `test/session_bill_backend_integration_test.dart`.

## Backend và schema

Worktree Backend `be/cashier-dashboard-main-sync`: `docs/SESSION_MANUAL_DISCOUNT_IMPLEMENTATION.md` và `docs/proposals/session-discount/README.md`.

- Reuse `orders.discount_amount`, thêm **một bảng** `ordering.session_discount_events` (13 cột); không thêm cột Order hoặc sửa migration cũ.
- Khóa PostgreSQL cùng Add Order/Transfer/Freeze; audit và cập nhật số tiền cùng transaction; không ghi trực tiếp bảng service khác.
- Phân bổ số đồng bằng số nguyên chính xác, không cập nhật Menu hoặc snapshot món/Cup/Sticker/Claim.
- API kiểm tra lại Identity hiện tại, cả role Cashier bổ sung bên cạnh Server; không chỉ tin quyền cũ trong JWT.
- `SessionDiscount:Enabled=false`, `SessionDiscount:GuardEnabled=false` mặc định. Sau activation có audit, tạm dừng mutation phải giữ guard ON và image mới; không rollback image bỏ qua guard.
- Rollback schema từ chối khi audit không rỗng. SQL proposal có guard database/cluster, timeout, GRANT tối thiểu, readonly verify và checksum; chưa thực thi trên database vận hành.

## Kiểm thử và giới hạn

- Backend regression: **620 PASS, 57 SKIP**. PostgreSQL cần runner riêng, không tính SKIP thành PASS.
- Scratch PostgreSQL gần nhất: **13 PASS** (7 Bill có sẵn + 6 giảm giá), gồm race, replay/lost ACK, Cash, review, rollback và ACL. Identity/Menu/JWT/transport trong harness là doubles có ghi rõ; không gọi đây là E2E Gateway/điện thoại.
- Targeted Flutter sau guard Cash: **36 PASS**; full regression cuối **413 PASS / 9 SKIP / 0 FAIL**, analyzer **0 issues**, formatter và diff check PASS. Các lượt có chồng lặp, không cộng số test.
- Chưa test thiết bị thật, Web FE thực tế hoặc real Identity/Gateway full-stack cho tính năng này. Chưa kiểm tra/quyết định thay đổi quyền owner/inherited trên database vận hành. Không dùng QR Mock để xác nhận ngân hàng thật.

Các phần **sửa/hủy riêng món đã gửi Bar, ghép phiên có khách, thanh toán nhóm tách bill** vẫn cần contract Kitchen/Cup/Bill riêng; task này không tuyên bố đã hoàn tất toàn bộ CRUD.
