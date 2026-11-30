# Customer đặt trước — Tiến độ triển khai

Cập nhật: 2026-11-30. Nhánh: worktree riêng `aicos-mobile-pickup-20261130` từ `main` 083b7f6 (chưa commit/push). Backend không đổi.
Liên quan: `CUSTOMER_PICKUP_PREORDER_PLAN.md`, `CUSTOMER_PICKUP_API_MAPPING.md`.

## 1. Đã làm

| Hạng mục | Trạng thái |
|---|---|
| R0 audit Backend (Ordering, Payment, Kitchen, thông báo) và Mobile, bảng REUSE/GAP | Xong |
| Quyết định chính sách P1–P6 | **Đã duyệt theo khuyến nghị** |
| Adapter Main tạo đơn (`POST /orders/pickup`), thanh toán theo orderId (`POST /payments/transactions`, số tiền lấy từ đơn trên server), hủy đơn chưa trả; **tắt mặc định**, bật bằng `--dart-define=AICOS_PICKUP_ORDERING=true` (+ `AICOS_PICKUP_PROVIDER`) | Xong, test bằng fake; chưa chạy với Backend thật |
| Backend: khóa sức chứa slot ổn định giữa các instance (GAP-4) | Xong trên nhánh `feature/pickup-slot-lock-20261130` (chưa commit) |
| Backend: GAP-3 (khóa idempotency gắn nội dung), GAP-6 (cổng giờ pha), GAP-5 (mã thanh toán không quá hạn giữ chỗ) | Xong trên nhánh `feature/pickup-idempotency-kitchen-gate-20261130` (2 migration additive, SQL xem trước, 842 test PASS); chưa commit, chưa áp dụng |
| Backend: GAP-7 (API phương thức thanh toán cho khách) | Đề xuất, chờ duyệt |
| Mô hình `pickup_models.dart` (slot, đơn, giai đoạn, thanh toán, khả năng) | Xong |
| `PickupRepository` + `DemoPickupRepository` (slot lưới 15 phút, cut-off, sức chứa, giữ chỗ 15 phút, idempotency theo payload, lỗi mất ACK, thanh toán thử, hết hạn, giao/no-show do "quán") | Xong |
| `MainPickupRepository` **chỉ đọc** (slot thật, đơn của tôi) + ánh xạ trạng thái | Xong |
| `PickupController` (giỏ riêng, chi nhánh, slot, submit idempotent, khôi phục, đơn, thanh toán) | Xong |
| Màn hình: thẻ "Đặt trước đến lấy" ở Trang chủ, chọn chi nhánh, menu/tùy chọn, giỏ + chọn giờ + xác nhận, chi tiết đơn (mã đơn, hai dòng trạng thái, đếm ngược, QR thử), nhóm "Đặt trước / Mang về" ở tab Đơn hàng, danh sách đơn đã đóng | Xong |
| Demo: bảng giả lập "ngân hàng và quán" ngay trong màn đơn (xác nhận thanh toán thử, lỗi, hết hạn, chuyển bước, không đến) | Xong |
| Main API khi cờ ordering tắt: tạo đơn, thanh toán, hủy báo "chưa mở", không giả thành công | Xong |
| Backend GAP-1…6 | **Chưa làm**, chờ duyệt (xem mapping mục 3) |

## 2. Hành vi quan trọng đã chốt trong code

- Hai chế độ tách biệt: giỏ đặt trước nằm trong `PickupController`, không đọc/ghi giỏ bàn; vào đặt trước khi đang có giỏ hoặc đơn ở bàn thì hỏi xác nhận và giữ nguyên giỏ bàn. Đổi chi nhánh khi giỏ đặt trước có món thì hỏi trước, chỉ xóa khi đồng ý.
- Đăng nhập: duyệt menu và chọn món không cần đăng nhập; bấm tiếp tục thì mở form đăng nhập, giỏ nháp được giữ và **không tự tạo đơn**. Đăng xuất xóa danh sách đơn, giữ giỏ nháp chưa gửi.
- Idempotency: một khóa cho một payload; giỏ đổi thì khóa mới; thử lại giỏ không đổi dùng lại khóa. Lỗi mất ACK: đóng băng giỏ, tra theo khóa trước khi cho gửi lại, không bao giờ tạo hai đơn. Demo trả lỗi khi cùng khóa khác payload (Backend hiện trả đơn cũ im lặng, xem GAP-3).
- Slot đầy/khóa lúc gửi: tải lại khung giờ, bỏ lựa chọn cũ, giữ giỏ, báo rõ. Slot do Backend quyết định `available`, app không tự tính.
- Thanh toán: chỉ coi là đã trả khi một lần đọc từ máy chủ nói vậy. Không có đường "tôi đã trả", chuyển hướng hay hết giờ nào làm đơn thành PAID. QR Demo ghi rõ "THỬ NGHIỆM".
- Hết hạn: đơn chưa trả quá hạn giữ chỗ thành "Hết hạn giữ chỗ"; xác nhận thanh toán đến muộn **không** hồi sinh đơn (Demo trả false, UI giải thích).
- Đơn đã trả: app không cho hủy (sinh luồng hoàn tiền), hướng dẫn liên hệ chi nhánh. Không có nút nào cho khách tự đánh dấu "đã nhận".
- Mã nhận: chỉ hiện `OrderCode`, không JWT hay dữ liệu nhạy cảm.

## 3. Kiểm thử (PASS/FAIL/SKIP/NOT RUN/BLOCKED)

| Nhóm | Kết quả |
|---|---|
| `flutter analyze` toàn dự án | PASS (0 issue) — xem bản ghi chạy cuối bên dưới |
| `pickup_demo_flow_test.dart` (25 test): slot/cut-off/khóa, giành chỗ cuối giữa hai khách, bấm đúp, cùng khóa khác payload, thử lại cùng khóa, mất ACK + khôi phục, offline, đăng nhập giữ giỏ, đổi chi nhánh, giỏ bàn không trộn, thanh toán (không tự PAID, lỗi, hết hạn, muộn, hủy đơn đã trả bị từ chối), quán chuyển bước, no-show, đăng xuất | PASS |
| `pickup_main_readonly_test.dart` (15 test): ánh xạ trạng thái, lọc đơn mang về, slot thật qua MockClient có token thành viên, không có request khi chưa đăng nhập, 404 đơn người khác, tạo/trả/hủy tắt và không gửi gì, không dùng route Staff/Cashier | PASS (mock, **không phải bằng chứng về Backend thật**) |
| `pickup_main_ordering_test.dart` (8 test, cờ ordering bật, fake có trạng thái): khóa idempotency và body không chứa giá, mất ACK rồi gửi lại cùng khóa chỉ có một đơn, slot đầy, thanh toán gửi đúng số tiền của đơn trên server, chỉ PAID khi server nói, đơn của người khác/không tồn tại, đơn đã hủy, hủy đơn đã trả bị từ chối, không dùng route Staff/Cashier/simulate | PASS (fake) |
| Backend `PickupSlotLockTests` (3) + 38 test Pickup hiện có | PASS (InMemory); khóa thật trên PostgreSQL NOT RUN |
| `pickup_ui_test.dart` (4 test): luồng Demo từ thẻ Trang chủ đến đơn, tab Đơn hàng (đăng nhập/trống/có đơn/offline), Main chỉ đọc | PASS |
| Toàn bộ test Mobile (xem dưới) | xem bản ghi chạy cuối |
| Kịch bản Backend: hai instance Ordering tranh slot, advisory lock, webhook trùng/muộn, Kitchen offline/recovery, hai nhân viên giao một đơn, Reporting/điểm không đếm đôi | NOT RUN (cần môi trường cô lập đã xác minh; GAP-4 đã chỉ ra lỗi thiết kế bằng đọc source, chưa tái hiện) |
| Thanh toán thật bằng nhà cung cấp, PostgreSQL/Redis/Gateway thật | NOT RUN (không có môi trường cô lập; không chạm `aicos-main`) |
| Màn hình Staff/Cashier tìm đơn theo mã và giao | NOT RUN — chỉ đọc source: app Staff có gọi `POST /orders/{id}/deliver` cho đơn mang về; chưa kiểm hiển thị đơn đặt trước hẹn giờ trong UI Staff |

## 4. Việc còn lại và chặn

1. Duyệt Backend riêng (xem `CUSTOMER_PICKUP_BACKEND_PROPOSAL.md` mục 6): commit nhánh khóa slot; viết migration vân tay idempotency và cổng giờ pha; chọn hướng xử lý QR đang chờ lúc hết hạn.
2. Không bật `AICOS_PICKUP_ORDERING` trên bản dùng thật cho đến khi: GAP-3/5/6 đóng (hoặc chấp nhận rủi ro), nhà cung cấp thanh toán đã xác minh trên môi trường cô lập, và các kịch bản NOT RUN ở mục 3 đã chạy.
3. Kiểm tra UI Staff/Cashier với đơn đặt trước hẹn giờ và kế hoạch Windows Cashier/Barista.
4. Môi trường cô lập để chạy các kịch bản NOT RUN ở trên.
5. Sau khi duyệt: bật `PickupCapabilities` tạo/thanh toán cho Main, thêm adapter `POST /orders/pickup` + `POST /payments/transactions`, test hợp đồng với fake và chạy trên môi trường cô lập.
