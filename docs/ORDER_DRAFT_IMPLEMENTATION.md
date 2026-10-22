# Lưu và khôi phục đơn nháp

Ngày triển khai: 2026-10-22.

## Phạm vi

- Giỏ hàng được tự động lưu riêng theo mã bàn sau mỗi thay đổi món hoặc số khách.
- Khi mở lại Tạo đơn/Gọi thêm món của cùng bàn, giỏ và số khách được khôi phục.
- Nháp của bàn này không xuất hiện ở bàn khác.
- Khi rời màn hình với giỏ chưa gửi, UI hỏi `Ở lại`, `Xóa nháp` hoặc
  `Lưu nháp & thoát`.
- Sau khi gửi order thành công, draft của bàn được xóa.
- Gửi thất bại hoặc đóng dialog lỗi không làm mất draft.

## Kiến trúc

- `OrderDraftRepository` chịu trách nhiệm lưu/xóa/reset draft trong memory.
- `CreateOrderController.restoreCart` khôi phục item và tiếp tục sequence ID an toàn.
- `CreateOrderScreen` chỉ điều phối autosave, cảnh báo rời màn và submission.

Hiện tại draft tồn tại trong vòng đời process. Chưa ghi xuống thiết bị và chưa đồng
bộ Backend.

## File liên quan

- `lib/models/order_draft.dart`
- `lib/repositories/order_draft_repository.dart`
- `lib/controllers/create_order_controller.dart`
- `lib/screens/create_order_screen.dart`
- `test/order_draft_repository_test.dart`

## Chờ Backend

Draft cục bộ không bắt buộc API. Nếu cần tiếp tục trên thiết bị khác, Backend có thể
cung cấp draft theo `staffId + branchId + tableSessionId`, kèm version và thời gian
hết hạn. Draft không được coi là order đã gửi Bar.
