# Hoàn thiện UI Chi tiết đơn hàng — 2026-11-12

## Thiết kế

Giữ theme AICOS: nâu #553722, nền kem #FCF9F4, Be Vietnam Pro, số liệu SpaceGrotesk và card Material bo góc. Chỉnh màn API hiện có, không tạo screen trùng hoặc sửa Demo.

- Header có nút cập nhật với tooltip; kéo xuống làm mới cùng callback có guard busy hiện tại.
- Card thông tin: mã Order nổi bật, bàn/mang về, badge đơn và thanh toán tách riêng, người gọi, thời gian và ghi chú. Không suy thanh toán thành hoàn tất phục vụ. Thiếu tên nhân viên vẫn giữ fallback ID thật, không lấy tên Demo.
- Danh sách món có tiêu đề/số dòng; card riêng với số lượng/tên, tùy chỉnh theo nhóm, ghi chú, đơn giá và thành tiền. Tùy chỉnh Wrap để tên dài xuống dòng trên Android hẹp.
- Tổng tiền dùng đúng finalAmount từ API; không tự cộng lại, thêm thuế/giảm giá hoặc thay số liệu Backend.
- Xác nhận giao món giữ callback và điều kiện cũ, kèm nhắc chỉ xác nhận sau khi khách nhận đủ; không xác nhận thanh toán.
- Giữ panel từng ly khi mode CupV1, không mở legacy deliver để vượt Claim.
- Gom lịch sử/đối soát hiện có trong card với tiêu đề rõ hơn; không sửa Cash/QR/Bill/settlement rules, RBAC hoặc endpoint. Lỗi history vẫn hiển thị riêng, không bịa không có giao dịch.
- Trạng thái tải đầu, rỗng, lỗi/thử lại có nội dung riêng. Card/Wrap/Expanded không dùng chiều rộng tính toán âm.

## File

- `lib/widgets/serving/main_order_item_card.dart`: widget món và tùy chỉnh mới, tách khỏi view.
- `main_order_information_card.dart`: thông tin và badges.
- `main_order_detail_view.dart`: phối hợp các section, loading/error/refresh; callback optional để không phá caller cũ.
- `lib/screens/main_order_detail_screen.dart`: tooltip và callback refresh; không thay API/business flow.
- `test/main_order_detail_layout_test.dart`: 360/393/430px, text scale 1.3, nội dung dài, giao món callback và retry khi chưa có dữ liệu.
- Điều chỉnh thao tác cuộn trong test read-resilience/cash/sync-contract vì card phía dưới nằm ngoài viewport; không thay expectation nghiệp vụ.

## Kiểm tra và giới hạn

Kết quả cuối được ghi trong IMPLEMENTATION_LOG.md. Các test là widget/mock HTTP, không phải screenshot comparison hoặc E2E thiết bị thật. Lần đầu lỗi finder do nhiều Scrollable và nội dung nằm dưới viewport; sửa test chỉ rõ vùng cuộn/thao tác cuộn, không gỡ guard để test PASS.

Kết quả cuối: full Flutter **190 PASS**, analyzer **0 issues**, formatter sạch; nhóm layout/read/cash **17 PASS** nằm trong tổng 190. Lượt full đầu còn 1 test đối soát cần scroll theo layout mới; đã chỉnh thao tác và chạy lại toàn bộ thành công. Không coi lượt lỗi là PASS.

Không Backend/database/migration, không mở tính năng production, không commit/push. Tên nhân viên còn phụ thuộc API metadata ở phiên bản Identity runtime; chỉnh UI không làm endpoint 404 thành dữ liệu thật. Chưa thêm sửa/hủy/chuyển bàn/ghép/tách bill khi nghiệp vụ còn BLOCKED.
