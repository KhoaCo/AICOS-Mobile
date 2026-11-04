# Hoàn thiện topping thật và nối bước kết thúc phiên

Ngày: 2026-11-04.

## Nguyên nhân và phần đã sửa

UI API vốn đã dùng lại thẻ Size, accordion đường/đá, danh sách topping, tìm kiếm
và footer của Demo. Nhưng dữ liệu BE chưa tương đương: chỉ trà có 3 topping,
maxSelections=2; cà phê/đồ uống khác/combo không có topping. Đường/đá cũng ít mức
hơn Demo. Không bỏ kiểm tra ở FE để gửi lựa chọn mà BE không chấp nhận.

Đã cập nhật qua API thật trong Backend main local:

- Trà: 8 topping, cà phê: 5, nước trái cây: 3; đồ uống tùy chỉnh khác/combo: 5.
- Các nhóm topping không đặt giới hạn 2 loại; được chọn nhiều loại trong danh sách
  phù hợp của từng món. Có 12 tên topping/thêm món khác nhau trong toàn menu.
- Bổ sung đường 70%, 30% và đá để riêng. Không tự gắn topping/đường/đá vào nước
  đóng chai, cà phê nóng nguyên bản, bánh hoặc món không có nhóm tương ứng.
- Giữ 28 món, giá gốc, publication 3 chi nhánh và ID option cũ. BE sửa đồng bộ
  option theo tên để PUT mở rộng dữ liệu không tạo lại ID của lựa chọn cũ.
- Dữ liệu thật sau cập nhật: 69 nhóm / 290 option, 17 đồ uống/combo có topping
  mỗi chi nhánh. Chạy lại script preview cho kết quả 0 món cần thay đổi.

Mobile giữ UI gốc và Demo Mode. Badge thể hiện số topping đã chọn và phụ thu;
mô tả nhóm hiển thị số lựa chọn từ BE. Controller chặn ID lạ, dependency sai,
vượt giới hạn của nhóm khác và không bỏ chọn một lựa chọn single bắt buộc.
Không tự bịa nhãn Khuyên dùng vì BE chưa có metadata đề xuất.

Hợp đồng Order hiện dùng danh sách optionIds: mỗi loại topping là một phần.
Chưa hỗ trợ tăng cùng một loại topping thành nhiều phần như Demo. Không lặp ID
để giả tăng số lượng hoặc tính tiền khác với server.

## Luồng tiếp theo đã nối: kết thúc phiên

Thêm action riêng trong tổng tiền Chi tiết bàn API, chỉ Cashier/Manager/Admin có
phiên mở mới thấy. Chỉ bật khi due=0; có xác nhận, trạng thái bận và thông báo lỗi.
Repository kiểm tra lại capability, phiên đúng chi nhánh, bill mới nhất rồi gọi
POST /api/v1/orders/qr/sessions/{id}/close. Server quyết định cuối cùng; 409 khi
phiên thay đổi/còn nợ không bị coi là thành công. Tải lại bàn sau khi hoàn tất.
Không đánh dấu đã thanh toán hoặc đã dọn bàn thay cho kết thúc phiên.

Files: main_operations_repository.dart, main_table_detail_repository.dart,
main_table_detail_screen.dart và widget riêng main_session_close_button.dart.

## Kiểm chứng

- Formatter PASS; flutter analyze: 0 issues.
- Full Flutter suite với AICOS_MAIN_API=false: 129 PASS. Bộ này dùng HTTP mock;
  không phải kiểm thử ứng dụng Flutter chạy với PostgreSQL.
- Test UI API chọn 4/8 topping, tính tiền, sửa giỏ/bỏ topping, giữ thiết kế tại
  360/393/430px. Test đóng phiên bao gồm dư nợ, phiên cũ, Barista, server 409,
  hộp thoại hủy/xác nhận và không gửi request khi điều kiện không đạt.
- Backend Menu: 42 test PASS, 0 skipped, dùng EF InMemory/fake clients; kiểm tra
  option IDs/dependency vẫn ổn định qua PUT lặp lại.
- API thật riêng: Trà sữa truyền thống + 4 topping, 7 option IDs, giá 67.000đ.
  Đơn ORD-20261104-EAC688 / 1d58fe4b-a735-4fec-9717-bf02f4a477a7 được hủy sau
  kiểm chứng, giữ Unpaid; không tạo payment hoặc phiên bàn. Dữ liệu lịch sử giữ lại.
- Kiểm tra cuối: có 2 đơn Pending và 2 phiên Open ngoài hai đơn có nhãn E2E
  của task. Đã giữ nguyên các đơn/phiên này; không dọn hoặc hủy thay người dùng.
- Backend đóng phiên thật đã được kiểm tra trong task Barista trước đó; lượt này
  không tạo thêm phiên thật để thử đóng. Không chứng nhận race giữa gọi thêm món
  và đóng phiên bằng bộ test Mobile này.
- adb devices không có thiết bị; chưa cài/chạy bản mới trên điện thoại. Khi thử,
  chạy lại ứng dụng và mở lại màn chọn món để tải menu mới từ BE.

## Phần thanh toán chưa mở

**Cập nhật sau task này:** Cash v1 đã được hoàn thiện và triển khai trong
[CASH_PAYMENT_MAIN_INTEGRATION.md](CASH_PAYMENT_MAIN_INTEGRATION.md). Đoạn dưới là
blocker được ghi nhận trước khi bắt đầu task Cash; QR vẫn chưa mở.

Audit tiếp cho thấy Cash API hiện đọc rồi ghi payment mà chưa có cơ chế khóa chung
theo order giữa cash và xác nhận online. Vì vậy chưa mở nút thu tiền trong Mobile.
Cần hoàn thiện chống thu trùng/retry không rõ kết quả và chạy concurrency tests trên
PostgreSQL test cô lập trước khi bật. QR cần xác minh nhận tiền thực tế; không dùng
simulate để báo thành công. Đây là phần chưa hoàn tất, không được ghi là đã nối.

Không migration, thay schema/ACL, reset DB, sửa Gradle, commit hoặc push.
Tài liệu BE: AICOS-BE/docs/MENU_OPTIONS_EXPANSION.md.
