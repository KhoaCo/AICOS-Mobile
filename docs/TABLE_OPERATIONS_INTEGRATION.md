# Chuyển bàn và phân nhóm Bill

Tiếp tục 22/11/2026: [khôi phục chuyển bàn và bảo vệ CRUD nhóm nháp](TABLE_CRUD_RECOVERY.md).

## Đã triển khai trong source

- Chi tiết bàn có Chuyển bàn, Lịch sử chuyển và mục Chuyển món đang chờ duyệt.
- Chọn bàn đích theo khu vực; kiểm tra lại phiên nguồn trước khi gửi. Backend kiểm tra quyền, phiên, bàn đích và khóa thanh toán.
- Repository giữ nguyên actor, request body và Idempotency-Key khi chưa rõ kết quả. Request đồng thời dùng chung tác vụ; không tạo key mới để thử lại một việc chưa rõ kết quả.
- Backend trả `PENDING_SYNC` khi phiên đã chuyển nhưng Kitchen chưa ACK. Mobile hiển thị chờ đồng bộ và cho kiểm tra lại, không báo thành công sớm. Đóng hộp thoại không hủy việc chuyển đã commit.
- Khi Backend xác nhận `COMPLETED`, tải bàn đích và điều hướng đến chi tiết bàn mới. Giữ nguyên SessionId, Order và Bill gốc.
- Hóa đơn phiên bàn có lối vào phân nhóm: tạo/đổi tên nhóm, chọn số lượng, gộp nhóm, xóa nhóm rỗng, lưu phân bổ và xem lịch sử.
- Tổng phân bổ do Backend tính. Tạm tính món không được trình bày như nghĩa vụ thanh toán sau giảm giá/thuế/phí. Nút thanh toán nhóm bị vô hiệu hóa có lý do.
- Bill thay đổi làm bản phân bổ cũ bị stale: chỉ để đối chiếu. Người dùng phải xác nhận lập lại phân bổ theo Bill mới; không âm thầm chuyển món hoặc thu tiền.
- Demo Mode, theme và cấu trúc giao diện cũ được giữ. Không sửa Gradle.

## API thật và trạng thái

| API | Mục đích |
| --- | --- |
| POST `/orders/qr/sessions/{id}/transfer` | Chuyển bàn với `expectedTableId`, key; 200 hoàn tất hoặc 202 chờ đồng bộ |
| GET `/orders/qr/transfers/{id}` | Kiểm tra ACK của đúng tác vụ |
| GET `/orders/qr/transfers?branchId=…&tableId=…` | Lịch sử theo bàn, phục hồi khi nguồn không còn session |
| GET `/orders/qr/sessions/{id}/transfers` | Lịch sử phiên, bàn nguồn/đích, người thực hiện, thời gian |
| GET/PUT `/payments/bills/{id}/split-plan` | Đọc/lưu bản phân bổ với version và fingerprint |
| GET `/payments/bills/{id}/split-plan/history` | Audit phân bổ; không phải lịch sử thu tiền nhóm |

Các đường dẫn trên có tiền tố `/api/v1`. API mới yêu cầu quyền Counter và branch phù hợp. Môi trường chưa bật capability/feature trả thông báo chưa hỗ trợ; Mobile không thay bằng dữ liệu giả.

## File liên quan

- `lib/repositories/main_table_transfer_repository.dart`, `main_split_bill_repository.dart`; nối từ `main_operations_repository.dart`.
- `lib/screens/main_table_detail_screen.dart`, `session_bill_detail_screen.dart`, `main_split_bill_screen.dart`.
- `lib/widgets/table_detail/main_table_action_handler.dart`, `table_target_sheet.dart`, `table_transfer_pending_dialog.dart`.
- `lib/widgets/billing/split_group_card.dart`, `split_group_items_sheet.dart`; `lib/utils/request_id.dart`.
- `test/table_transfer_split_test.dart`, `test/main_operational_completion_test.dart`.

## Chưa bật vận hành

- Backend cần ba migration additive: một bảng journal chuyển bàn, một cột version Kitchen, hai bảng phân bổ/audit Payments. Bộ SQL và runbook nằm ở `AICOS-BE/docs/migrations/table-transfer-split/`.
- Chưa áp dụng database vận hành, chưa deploy, chưa bật `TableTransfer` hoặc `SplitBill`. `MigrateOnStartup=false`.
- Chuyển bàn CupV1 vẫn bị chặn để bảo vệ immutable admission source, Claim và tem đã in.
- Chuyển món thật cần duyệt thiết kế tại `AICOS-BE/docs/ITEM_TRANSFER_DESIGN_FOR_APPROVAL.md`. Không triển khai CRUD nháp để thay thế yêu cầu chuyển thật.
- Thanh toán nhóm, phân bổ giảm giá/thuế/phí/làm tròn, refund và nhóm PAID còn BLOCKED.
- Web FE chưa clone nên chưa kiểm tra client thực tế; đặc biệt cần xử lý HTTP 202 trước khi bật tính năng.
- Test Flutter tại host không tương đương E2E trên điện thoại; máy in thật và QR ngân hàng không thuộc phạm vi kiểm chứng.

Kết quả test cuối được ghi tại `IMPLEMENTATION_LOG.md`; bằng chứng stack cô lập ở `AICOS-BE/docs/TABLE_TRANSFER_SPLIT_E2E_EVIDENCE.json`.
