# Sơ đồ bàn — đồng bộ Demo/API, 2026-11-13

> Cập nhật tiếp theo theo yêu cầu mới: thay hai card Mang về tổng hợp bằng lưới mỗi đơn một ô MVxx; bàn Available chưa có session mở thẳng tạo đơn. Xem [TAKEAWAY_ORDER_GRID.md](TAKEAWAY_ORDER_GRID.md). Nội dung bên dưới lưu lại mốc parity trước thay đổi này.

## Đã làm

- API map dùng chung header, summary, section khu vực, card bàn, Mang về và empty state với Demo. Tách filter controls dùng lại; giữ màu/font hiện tại.
- Lọc theo ID khu vực thực tế của chi nhánh, kết hợp tìm bàn và trạng thái. Đổi chi nhánh xóa filter cũ. Session đang mở được tính là có khách; bàn ngừng phục vụ vẫn giữ trạng thái ngừng phục vụ.
- Summary đếm toàn chi nhánh, không chỉ tập đang lọc. Không tạo số khách giả. Mang về ẩn khi đang lọc bàn, giống Demo.
- Giữ layout hai card Mang về ở cỡ chữ thường; chuyển một cột khi chữ lớn. Summary cho phép xuống dòng thay vì tràn ngang.
- Controller lấy thêm GET `orders/staff/takeaway-summary`. Không lấy số lượng từ trang đầu danh sách đơn. Response sai chi nhánh bị từ chối; 404 hoặc lỗi optional không làm mất sơ đồ bàn. Lỗi hết phiên đăng nhập vẫn đi qua xử lý đăng nhập lại.

## Backend / giới hạn

- Tái sử dụng floor plan, table sessions và các callback mở bàn/tạo đơn hiện có. Không đổi public contract cũ.
- Thêm API thống kê read-only trong Ordering, không cần migration riêng cho endpoint.
- Runtime Ordering hiện dùng image hotfix trước Cup schema. **Chưa deploy source mới**: source còn phụ thuộc schema Cup pending; không được thay image toàn bộ chỉ để thêm summary.
- Khi chưa có summary: hiển thị “Chưa có số liệu”, không giả 0 đơn. Khi có Cup order, `readyOrdersKnown=false`: không suy diễn readiness từng ly từ Order.Status cũ.
- Backend chưa cung cấp đầy đủ trạng thái vận hành theo bàn. Hàng filter vận hành giữ hình thức Demo nhưng khóa với tooltip; chưa thể lọc đúng pha chế/phục vụ/thanh toán. Không suy diễn đã thanh toán từ số dư bằng 0.
- Chưa kiểm tra E2E trên runtime/điện thoại trong lượt này. Không thay đổi database, chạy migration hoặc deploy.

## File chính

`main_table_map_view.dart`, `main_table_filters.dart`, `table_filter_controls.dart`, `table_filters.dart`, `table_area_section.dart`, `table_summary.dart`, `takeaway_sections.dart`; model `main_takeaway_summary.dart`, repository/controller và `main_staff_screen.dart`.

## Kiểm thử

- 7 test mới: summary GET/404, branch mismatch/count validation/Cup unknown, 360/393/430px, kết hợp filter/search, reset chi nhánh và chữ 1.4x.
- Test Backend: 488 PASS ở suite regression không yêu cầu hạ tầng; gồm 4 test summary (đếm hơn 30 đơn, tenant/branch scope, authorization, Cup readiness unknown). Đây là TestServer/InMemory, không phải PostgreSQL/Redis E2E.
- Kết quả Flutter đầy đủ và analyzer được ghi tại `IMPLEMENTATION_LOG.md` sau khi chạy xong.
