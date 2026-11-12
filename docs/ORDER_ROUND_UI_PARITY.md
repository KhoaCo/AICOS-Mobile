# Đồng bộ UI Chi tiết lượt gọi món — 2026-11-12

Mẫu được người dùng chọn: **Chi tiết lượt gọi món trong Chi tiết bàn**, không phải sheet Serving hoặc đơn mang về.

## Thay đổi

Trước: MainTableDetailScreen.onViewOrder đẩy thẳng MainOrderDetailScreen với bố cục riêng.

Sau: dùng chính `OrderDetailSheet` mà Demo đang dùng, cùng bottom sheet nền surface, góc trên 22px, padding, header mã Order/nút đóng, badges Lượt/record status/Bar, metadata nền nhạt, danh sách món đánh số và phần lịch sử sửa/hủy. Không copy thành màn API thứ hai hoặc chuyển dữ liệu sang repository Demo.

Order, index lượt và Order ID lấy từ adapter MainTableDetailRepository đang tải session bill thật. Nút **Mở xử lý đơn hàng** bổ sung bên dưới để giữ lối vào các thao tác/API screen hiện có; không đẩy screen này khi người dùng chỉ muốn xem lượt. Sau đóng/xử lý vẫn refresh bàn như trước.

## Dữ liệu chưa có

`backendReadOnly` optional, mặc định false để Demo giữ hành vi cũ. Với API:

- sentToBarAt/barCompletedAt thiếu: **Chưa có dữ liệu thời điểm**, không suy ra Chưa gửi/Chưa hoàn tất từ null.
- Lịch sử chưa có: **Chưa có dữ liệu lịch sử sửa hoặc hủy cho lượt này**, không kết luận chưa từng sửa/hủy.
- DTO đang là trạng thái Order tổng hợp, không phải trạng thái thật từng món: cột món ghi **Theo trạng thái đơn**, không giả lập per-item Serving.
- Không tạo thời gian, tên nhân viên, bill hoặc audit giả. Thiếu tên vẫn theo fallback có sẵn của adapter.

Metadata và item status dùng Flexible cho giá trị dài để tránh overflow mà giữ phong cách cũ. Không thêm mutation, sửa RBAC, Payment/Bill, Backend, schema hoặc dữ liệu thật.

## File

- `lib/screens/main_table_detail_screen.dart`: tái sử dụng sheet và điều hướng xử lý riêng.
- `lib/widgets/table_detail/order_detail_sheet.dart`: optional API data availability labels + link xử lý; Demo defaults không đổi.
- `test/main_round_detail_sheet_test.dart`: 5 tests gồm HTTP-mock navigation, responsive 360/393/430px, dữ liệu unknown và Demo default labels.

## Xác minh

5 test parity PASS. Test điều hướng xác minh không gọi GET chi tiết Order khi chỉ mở sheet, không mở MainOrderDetailScreen đến khi bấm nút xử lý; các request sau đăng nhập fixture chỉ là GET. Đây là widget/MockClient, không phải thiết bị hoặc PostgreSQL E2E. Regression/analyzer cuối ghi trong IMPLEMENTATION_LOG.md.

Màn xử lý đơn độc lập ở mục Đơn hàng giữ nguyên trong lượt này. Không tuyên bố ba mẫu Demo khác nhau đã được thống nhất; chỉ sửa đúng mẫu được chọn. Không chạy máy ảo, deploy, migration, commit/push.
