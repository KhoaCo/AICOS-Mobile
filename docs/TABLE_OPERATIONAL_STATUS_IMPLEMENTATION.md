# Trạng thái vận hành trên Sơ đồ bàn

Ngày triển khai: 2026-10-22.

## Đã thực hiện

- Giữ `TableStatus` riêng cho vòng đời vật lý: Trống, Có khách, Chờ dọn.
- Thêm `TableOperationalStatus`: Chờ Bar, Đang pha chế, Chờ phục vụ, Chờ thanh toán, Đã thanh toán và Có yêu cầu sửa/hủy.
- Suy ra trạng thái từ order item, Bar, bill/payment và order-change request trong facade dùng chung.
- Thêm badge vận hành trên card bàn đang có khách.
- Thêm hàng filter ngang “Vận hành” và số lượng động.
- Filter vận hành tự giới hạn về bàn Có khách và vẫn kết hợp với khu vực/tìm kiếm.
- Không dùng width âm hoặc infinity không hợp lệ; có widget test cho 360, 393 và 430 px.

## Thứ tự ưu tiên hiển thị

1. Có yêu cầu sửa/hủy đang chờ.
2. Payment đang chờ xác nhận.
3. Có món sẵn sàng/đang được mang ra.
4. Có món đang pha.
5. Có món chờ Bar.
6. Tất cả bill đã thanh toán/đóng.
7. Pha chế hoàn tất nhưng còn bill chưa thanh toán.

Thứ tự chỉ phục vụ hiển thị nhanh. Nó không đổi trạng thái gốc và không giả lập Bar/Quản lý/Backend đã duyệt.

## File liên quan

- `lib/models/table_model.dart`
- `lib/repositories/demo_staff_operations_repository.dart`
- `lib/screens/table_screen.dart`
- `lib/widgets/tables/table_card.dart`
- `lib/widgets/tables/table_filters.dart`
- `test/staff_operations_repository_test.dart`
- `test/widget_test.dart`

## Trạng thái tích hợp

**Mock Only.** Backend cần trả các trạng thái nguồn độc lập hoặc summary có quy tắc được chốt. Badge dẫn xuất không phải nguồn sự thật cho mutation.
