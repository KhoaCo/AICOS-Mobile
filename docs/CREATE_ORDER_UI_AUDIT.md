# Audit UI Tạo đơn / Gọi thêm món

Đối chiếu được lập từ toàn bộ HTML, Tailwind classes, dữ liệu và JavaScript
trong file tham chiếu ngày 2026-10-13, trước khi thực hiện đợt hoàn thiện UI.

| Thành phần UI | Có trong HTML | Có trong Flutter trước audit | Đúng thiết kế | Cần sửa |
|---|---:|---:|---:|---|
| Header, quay lại, tiêu đề theo luồng, mã bàn | Có | Có | Một phần | Gom tiêu đề và badge, bám spacing HTML |
| Khu vực, số ghế, trạng thái bàn | Có | Có | Một phần | Điều chỉnh typography và icon |
| Số khách / lượt gọi thêm | Có | Có | Gần đúng | Làm bar compact và badge lượt rõ hơn |
| Tìm kiếm, xóa từ khóa | Có | Có | Gần đúng | Bám kích thước, border và icon HTML |
| Danh mục cuộn ngang, selected state | Có | Có | Gần đúng | Chuẩn hóa pill, màu và spacing |
| Số món hiển thị / gọi nhanh | Có | Một phần | Chưa đúng | Thêm nhãn đếm và gợi ý gọi nhanh |
| Product card, giá, mô tả, tạm hết | Có | Có | Gần đúng | Chuẩn hóa chiều cao, disabled icon và text |
| Empty state sản phẩm | Có | Có | Gần đúng | Bám nội dung HTML |
| Floating cart và badge số lượng | Có | Có | Một phần | Làm strip nổi, badge và CTA giống HTML |
| Header bottom sheet tùy chỉnh | Có | Có | Gần đúng | Chuẩn hóa 56px icon và nút đóng |
| Size theo từng sản phẩm | Có | Có | Một phần | Đổi sang grid, thể hiện border/background và +0đ |
| Accordion đường | Có | Có | Chưa đúng | Thêm icon, mô tả, badge, chevron và option có dấu check |
| Accordion đá | Có | Có | Chưa đúng | Thêm icon, mô tả, badge, chevron và option có dấu check |
| Accordion topping | Có | Có | Chưa đủ | Thêm badge số lượng/phụ thu và selected state |
| Tìm kiếm topping và nút xóa | Có | Một phần | Chưa đủ | Thêm clear button và tìm kiếm không dấu |
| Nhóm topping khuyên dùng / khác | Có | Không | Không | Chia hai nhóm theo dữ liệu gợi ý của sản phẩm |
| Empty state topping | Có | Không | Không | Bổ sung trạng thái không có kết quả |
| Ghi chú Bar / keyboard handling | Có | Có | Gần đúng | Chuẩn placeholder và padding bàn phím |
| Footer tùy chỉnh cố định | Có | Một phần | Chưa đúng | Đưa bộ đếm và CTA/tổng tiền cùng một hàng |
| Header giỏ hàng và mô tả quy trình | Có | Một phần | Chưa đủ | Thêm tiêu đề, badge, subtitle và nút đóng |
| Chi tiết món trong giỏ | Có | Có | Gần đúng | Bổ sung bố cục đơn giá, sửa/xóa và option đầy đủ |
| Summary/policy/footer giỏ | Có | Một phần | Chưa đủ | Bổ sung nhãn tổng, policy AICOS và hai CTA cùng hàng |
| Empty state giỏ | Có | Có | Gần đúng | Giữ và chuẩn hóa theo HTML |
| Bottom sheet xác nhận riêng | Có | Có | Một phần | Bổ sung header, close, badge loại đơn, option đầy đủ |
| Tạm tính / tổng cộng / policy | Có | Một phần | Chưa đủ | Hiển thị tổng riêng, không thêm VAT khi chưa cấu hình |
| Trạng thái gửi loading | Có | Chỉ ở nút | Không | Thêm modal loading riêng với spinner và mô tả |
| Trạng thái gửi thành công | Có | Dialog cơ bản | Chưa đúng | Thêm mã order/bàn, trạng thái Bar/bill và hai CTA |
| Trạng thái gửi thất bại | Có | Dialog cơ bản | Chưa đúng | Thêm retry và đóng về kiểm tra giỏ |
| Toast thêm món | Có | SnackBar | Một phần | Giữ native feedback, cập nhật nội dung theo số lượng/món |
| SafeArea, overlay, bo góc, footer cố định | Có | Có | Gần đúng | Chuẩn hóa chiều cao 85–90% và keyboard inset |
| Navigation/repository/state nghiệp vụ | Có | Có | Đúng | Giữ nguyên, không dùng switch S01/S02 demo |

## Kết luận audit

- Luồng dữ liệu, giỏ hàng, idempotency và đồng bộ bàn hiện có được giữ nguyên.
- Đợt sửa tập trung vào độ đầy đủ và độ chính xác UI của màn hình chính, ba
  bottom sheet và modal trạng thái.
- Danh sách topping tiếp tục lấy từ repository dùng chung. `suggestedToppingIds`
  quyết định nhóm Khuyên dùng; các topping hợp lệ còn lại nằm ở nhóm Khác.
