# Khu Mang về theo từng đơn — 2026-11-13

> Yêu cầu mới đã thay thế cách xếp ô: hiện dùng 10 vị trí MV01–MV10 cố định, ô trống tạo đơn, ô có đơn xem chi tiết, overflow vẫn được giữ. Xem [TAKEAWAY_FIXED_SLOTS.md](TAKEAWAY_FIXED_SLOTS.md). Nội dung dưới lưu mốc triển khai trước đó.

## Yêu cầu đã chốt

Người dùng chọn **mỗi đơn Mang về là một ô**, không phải các ô cố định để tạo đơn. Demo và API hiển thị khu Mang về riêng trên Sơ đồ bàn, có chip chọn khu và lưới card nhỏ như bàn. Nút cộng trong tiêu đề vẫn mở tạo đơn Mang về.

- Mỗi card có nhãn MV01, MV02…, mã đơn thật, giờ tạo, trạng thái và tổng tiền.
- Nhấn card mở đúng đơn theo ID (API) hoặc code (Demo), không mở danh sách chung.
- MVxx là nhãn giao diện, ổn định theo ID trong vòng đời section đang mount. Không lưu thành bàn/database hoặc dùng làm mã nhận món. Đổi chi nhánh/remount có thể đánh số lại; mã đơn thật luôn hiện để đối chiếu.
- Tìm kiếm trong khu Mang về theo nhãn MV và mã đơn. Demo giữ tìm tên khách/mã nhận. Không tạo tên/mã nhận giả cho dữ liệu API thiếu.
- API chỉ hiển thị Takeaway chưa giao, trạng thái Pending/Confirmed/Preparing/Ready. Đơn hủy/hoàn tất/đã giao không chiếm ô. CupV1 ghi “Theo dõi từng ly”, không suy diễn hoàn thành từng ly từ status tổng hợp.

## Điều hướng bàn trống

`MainStaffScreen._table` mở `CreateOrderScreen.main` ngay nếu bàn Available và chưa có session trong snapshot hiện tại. Nhãn nút là “+ Tạo đơn”. Nếu có session hoặc bàn Occupied, vẫn mở Chi tiết bàn. Ngừng phục vụ không nhận đơn. Giữ quyền canOperateCounter và validation/session guard hiện có khi submit; bấm mở màn hình không tự tạo session/order hoặc gửi POST.

## API và đồng bộ

- Dùng GET `/api/v1/orders/?branchId=...&type=Takeaway&limit=30&offset=...&includePaid=true` và capabilities hiện có; không cần endpoint mới hoặc thay schema.
- Controller giữ dữ liệu/pagination Mang về riêng, không ghi đè danh sách ở tab Đơn hàng. Tải summary và page cùng các request sơ đồ bàn; lỗi optional chỉ hiện retry ở Mang về, không làm mất bàn.
- Offset tính theo số bản ghi server trả, không theo số đơn active đang hiển thị; tải thêm có deduplicate/update theo ID. Lỗi giữ dữ liệu cũ, retry cùng offset. Hết phiên đăng nhập xử lý chung. Guard version bỏ phản hồi cũ sau đổi chi nhánh/logout/refresh.
- Không coi 30 bản ghi là tổng số đơn. Tìm kiếm áp dụng trên phần đã tải; nút tải thêm giữ lại khi còn trang. Refresh sơ đồ tải lại trang đầu. Đây là API offset hiện có, chưa phải snapshot/cursor bền vững trước thay đổi đồng thời; không tuyên bố toàn bộ đơn đã tải hoặc E2E trên Backend vận hành.
- Không sửa Backend, database, migration, Payment/Bill hoặc bật CupV1.

## Tổ chức code và kiểm thử

View model `takeaway_map_entry.dart`; shared section `takeaway_map_section.dart`; card `takeaway_map_tile.dart`. Demo adapters ở `takeaway_sections.dart`; xóa `takeaway_area_card.dart` cũ không còn được dùng. Các screen chỉ phối hợp state/điều hướng.

Test mới: 360/393/430px, ô từng đơn và ID điều hướng, bỏ đơn đóng, chọn khu/tìm MV, giữ nhãn khi refresh, text scale 1.4, bàn trống vào tạo đơn không ghi dữ liệu, phân trang/retry/dedup, phản hồi đến muộn sau logout. Cập nhật test Demo để kiểm tra card mới thay hai card tổng hợp cũ. Kết quả full/analyzer ghi tại IMPLEMENTATION_LOG.md sau khi chạy xong; tests dùng widget/HTTP mock, không phải device/DB E2E.

Không commit/push tự động trong lượt chỉnh giao diện này.
