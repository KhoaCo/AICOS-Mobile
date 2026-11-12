# Sơ đồ bàn và Chi tiết bàn — 2026-11-13

## UI theo yêu cầu mới

- Loại khu Mang về/card đơn khỏi “Tất cả” ở cả Demo và API. Chỉ khi chọn chip khu Mang về mới hiển thị các ô MV. Tiêu đề rút gọn thành “MANG VỀ”, bỏ dòng nhận tại quầy bị lặp. Giữ tạo đơn mang về trong khu riêng.
- Chi tiết bàn tiếp tục dùng `TableDetailScreen`, `TableInformationCard`, `OrderRoundCard` và `OrderDetailSheet` của Demo. Không tạo màn hình thay thế. Giữ màu/font/spacing và guard API hiện có; không đưa các thao tác Bill/Payment mock vào chế độ thật.
- Hiển thị “Người gọi: …” trên từng card lượt gọi món, lấy cashierId và tên từ Identity display-names. Không lấy tên người đang đăng nhập thay tên người tạo lịch sử, không gán người tạo thành nhân viên phục vụ được phân công.

## Số khách từ dữ liệu đã lưu

Mobile đã gửi `Số khách thông báo: N` trong Order.Note khi tạo đơn Dine-in. TableSession và session-bill DTO runtime chưa có cột guest count/Note riêng. Không đổi schema hoặc Bill API trong bước này.

Adapter `MainTableDetailRepository` đọc GET order theo các ID thuộc bill của phiên đang mở, tối đa 5 request đồng thời, không lặp gọi resolve tên nhân viên. Chỉ chấp nhận metadata đúng table/branch. Dùng ghi chú chính xác của lượt hợp lệ mới nhất có dữ liệu, không cộng số khách qua nhiều lượt và không lấy capacity làm số khách.

- Dữ liệu kiểu “Số khách thông báo: 8” hiển thị 8 người, kể cả bàn capacity 4.
- Số 0/âm, ghi chú tự do không đúng định dạng, round bị hủy hoặc thiếu dữ liệu không tạo số khách giả.
- Ghi chú là số khách **đã khai báo lúc gọi món**, không bảo đảm số khách vật lý hiện tại. Nếu cần quản lý cập nhật số khách ở cấp phiên, cần thiết kế field/API nghiệp vụ riêng sau.
- Metadata optional lỗi không làm mất danh sách lượt/tổng tiền; hết phiên đăng nhập vẫn được truyền lên xử lý chung.

## Dữ liệu bàn thực tế

Người dùng chốt mỗi chi nhánh thêm 10 bàn. Đã thêm qua API thật trong AICOS-BE: Hồ Con Rùa, Nguyễn Huệ và Phan Xích Long đều 30 → 40 bàn, tổng 120. Không tạo bàn MV trong database. IDs/QR/status bàn cũ được readback và giữ nguyên. Script preview chạy lại xác nhận không còn bàn thiếu. Chi tiết ở Backend `docs/LOCAL_FLOOR_PLAN_40_TABLES.md`.

## Kiểm thử và giới hạn

Thêm 5 test adapter về số khách hợp lệ/không hợp lệ/thiếu metadata và tên người gọi; cập nhật test UI khu riêng và số request metadata. Nhóm liên quan trước sửa vòng đời test responsive: 57 PASS/1 FAIL (state chọn Mang về được giữ qua lần đổi width); đã tách mount mỗi width và chạy full lại. Kết quả cuối tại IMPLEMENTATION_LOG.md.

Test Flutter là widget/HTTP mock; việc thêm bàn/readback là API/PostgreSQL thật. Không tạo dữ liệu Order để kiểm thử UI trên DB, không deploy Backend hoặc tự commit/push. Đơn cũ chưa từng lưu số khách vẫn hiển thị chưa có dữ liệu.
