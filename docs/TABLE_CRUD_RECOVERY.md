# CRUD Chi tiết bàn — tiếp tục 22/11/2026

Cập nhật tiếp theo 23/11: [TABLE_CRUD_COMPLETION.md](TABLE_CRUD_COMPLETION.md) bổ sung phục hồi hủy đơn/giảm giá, kiểm thử mới và bằng chứng các schema runtime còn thiếu. Các số test bên dưới là checkpoint 22/11.

## Phạm vi hoàn thành trong lượt này

Tái sử dụng contract Backend đã có, đối chiếu source Ordering/Payments tại
worktree tích hợp `aicos-payment-main-integration-20261119`. Không sửa Backend,
public API, database, feature flags, Payment Ledger hoặc chính sách thu tiền.
Giữ nguyên WIP responsive trước task này.

### Chuyển bàn: tiếp tục đúng tác vụ cũ

Lỗi trước đây: repository giữ key/body khi timeout nhưng màn chọn bàn lại chỉ
hiện bàn trống. Nếu Backend đã chuyển phiên, bàn đích có khách và bàn nguồn
không còn session; người dùng không còn đường thuận tiện để retry đúng tác vụ.

- `PendingTableTransfer` giữ metadata nguồn/đích của yêu cầu đã được xác nhận.
  Repository giữ nguyên idempotency key, body và actor trong bộ nhớ.
- Chi tiết bàn hiển thị **Xác minh chuyển bàn** kể cả khi bàn nguồn đã trống.
  Chưa có ACK thì không hiển thị “đã lưu vị trí”; đã có mã tác vụ mới hiển thị
  đang chờ Kitchen đồng bộ. Không tự release/đổi sang bàn khác khi timeout.
- Mất ACK: gửi lại đúng POST ban đầu, cùng key/body/nguồn/đích, không mở lại màn
  chọn bàn và không tạo lại Order. Đã nhận operation ID: chỉ GET trạng thái.
- Chặn thao tác đồng thời; đối chiếu ID tác vụ, session, branch, bàn nguồn/đích,
  mã bàn, trạng thái trước khi gỡ pending. Kết quả lạ hoặc retry 409 không được
  xóa một yêu cầu cũ chưa rõ kết quả.
- Không cho tài khoản/chi nhánh khác nhận lại intent của người trước. Không
  cho gọi thêm món từ màn đang giữ yêu cầu chuyển chưa xác minh.
- Lịch sử lấy theo **bàn + chi nhánh**, dùng được khi bàn không còn session.
  Chọn một lượt chuyển để GET xác minh rồi mở bàn đích; kiểm tra session vẫn
  nằm tại đúng bàn đó. Nếu phiên đóng/chuyển tiếp, báo tải lại lịch sử.
- Cold start: đọc journal Backend đã commit, không POST lại một yêu cầu mới
  để “tìm” tác vụ. Lịch sử Backend giới hạn 100 bản ghi; không có journal intent
  mới lưu trên disk Mobile. Không có bản ghi không chứng minh POST cũ thất bại.

### CRUD nhóm tách bill **nháp**

Giữ tạo/đổi tên/chọn số lượng/gộp/xóa nhóm rỗng qua split-plan API. Không mở
thu tiền từng nhóm, không thay quyền sở hữu món hoặc tách Bill gốc.

- Hiển thị **Có thay đổi chưa lưu**. Back yêu cầu xác nhận bỏ bản nháp; chọn
  “Ở lại” giữ nguyên nhóm. Không gọi PUT/Payment khi bỏ thay đổi hoặc thoát.
- Sau timeout, khóa chỉnh sửa mới và giữ yêu cầu cũ. Nếu vẫn thoát thì giải
  thích rõ đóng màn hình không hủy tác vụ; khi mở lại phải GET dữ liệu thật.
- Sau 409, có thể tải lại và đối chiếu ngay tại màn hình. Nếu còn bản nháp,
  phải xác nhận bỏ nó trước khi thay bằng dữ liệu Backend.
- Sau PUT/receipt idempotent hợp lệ, GET lại trạng thái mới nhất. Không mở sửa
  từ receipt cũ nếu một thu ngân khác đã chỉnh hoặc Bill đã khóa/PAID.
- GET lỗi làm `repository.plan = null`; không dùng snapshot cũ để lưu tiếp.
  PUT đã ACK nhưng GET lỗi: chỉ tải lại bằng GET, không thu tiền/gửi PUT lần hai
  như một thao tác phục hồi đọc. Mất ACK PUT vẫn giữ key/body để retry đúng cũ.
- Session hết hạn đưa về đăng nhập; kiểm tra role/branch và validation Backend
  vẫn được giữ nguyên. Không tính tiền nhóm thành nghĩa vụ thanh toán đã duyệt.

## API được tái sử dụng

| Method | Path sau `/api/v1` | Mục đích |
| --- | --- | --- |
| GET | `/orders/staff/capabilities` | Xác nhận hỗ trợ durable transfer trước POST |
| POST | `/orders/qr/sessions/{id}/transfer` | Tác vụ đã xác nhận; retry cùng key/body |
| GET | `/orders/qr/transfers/{id}` | Kiểm tra journal/ACK Kitchen |
| GET | `/orders/qr/transfers?branchId=…&tableId=…` | Lịch sử khi không còn session nguồn |
| GET | `/orders/qr/sessions?branchId=…` | Xác minh vị trí hiện tại của phiên |
| GET | `/tables/dining-tables/{id}` | Đọc đúng bàn đích/chi nhánh trước mở chi tiết |
| GET/PUT | `/payments/bills/{id}/split-plan` | CRUD nháp; version/fingerprint/idempotency |

Không thêm endpoint, đổi tên DTO hoặc gọi trực tiếp bảng service khác.

## File chính

- `lib/models/pending_table_transfer.dart`.
- `lib/repositories/main_table_transfer_repository.dart`,
  `main_split_bill_repository.dart`.
- `lib/screens/main_table_detail_screen.dart`, `main_split_bill_screen.dart`.
- `lib/widgets/table_detail/main_table_action_handler.dart`,
  `table_transfer_pending_dialog.dart`, `table_transfer_recovery_card.dart`,
  `table_transfer_history_sheet.dart`.
- `lib/widgets/billing/split_plan_leave_dialog.dart`.
- `test/table_transfer_recovery_test.dart`, `split_bill_crud_safety_test.dart`;
  cập nhật fixture `table_transfer_split_test.dart` để GET trả đúng bản đã lưu.

## Kiểm thử

- Targeted Flutter: **47 PASS**, gồm hủy cả đơn hiện có, menu, transfer, split.
  Đây là unit/widget tests với MockClient, không phải PostgreSQL/Gateway E2E.
- Case mới: lost ACK/cùng key-body; known-operation GET-only; single flight;
  sai ID/session/branch/nguồn/đích/code/state; đổi người đăng nhập; 409 giữ intent;
  cold-start đọc journal rồi chuyển tới đúng phiên; nhóm nháp tạo/đổi/xóa/lưu;
  discard/cancel-discard; mở lại sau timeout; receipt cũ, Bill lock, GET lỗi sau
  ACK và stale-save/reload có xác nhận.
- Màn phục hồi chuyển bàn kiểm tra 360/393/430px. Bộ responsive và các luồng
  Demo/Main cũ được kiểm tra lại bằng full regression:
  `flutter test --dart-define=AICOS_MAIN_API=false` **742 PASS, 9 SKIP, 0 FAIL**.
  47 tests targeted có chồng lặp, không cộng thêm vào tổng.
- `flutter analyze`: **0 issues**. Formatter và `git diff --check` PASS.
  Hai lỗi ban đầu trong test mới (kiểu exception đã được HTTP client bọc lại,
  nút retry nằm dưới phần nội dung cuộn) và 5 góp ý dấu ngoặc đã sửa trước khi
  chốt kết quả. Không tính các lượt lỗi ban đầu là PASS.
- Chưa chạy live PostgreSQL/Redis/Gateway/điện thoại cho các thay đổi này.
  Không coi MockClient là bằng chứng thao tác dữ liệu thật thành công.

## Những phần vẫn cần xử lý riêng

| Thao tác | Trạng thái |
| --- | --- |
| Chuyển nguyên phiên sang bàn trống | Có adapter + khôi phục; vẫn cần runtime schema/capability phù hợp và live E2E |
| CRUD nhóm phân bổ nháp | Có adapter + bảo vệ state/retry; không phải thanh toán nhóm |
| Hủy cả đơn trước Bar | Source có sẵn, đã regression; không viết lại. Xem `SAFE_ORDER_CANCELLATION.md` |
| Giảm giá thủ công | Source có sẵn; không bật hoặc apply migration trong task này |
| Sửa/hủy từng món sau submit hoặc CupV1 | Cần contract/handoff/compensation được duyệt; không đi đường hủy legacy |
| Ghép hai phiên đang có khách | Cần chốt session/Bill/custody ownership; chưa triển khai giả bằng Demo |
| Thanh toán riêng các nhóm | BLOCKED theo chính sách hiện tại, nút vẫn khóa |

Không chạy migration, deploy, commit/push hoặc chỉnh credentials trong task này.
