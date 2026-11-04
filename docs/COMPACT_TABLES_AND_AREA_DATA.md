# Bàn gọn và 10 bàn mỗi khu vực

Cập nhật 2026-11-04 (Asia/Saigon).

## Dữ liệu PostgreSQL thực tế

| Chi nhánh | Khu vực | Số bàn |
| --- | --- | --- |
| Hồ Con Rùa (Q.3) | Tầng trệt, Lầu 1, Ngoài sân | 30 |
| Nguyễn Huệ (Q.1) | Tầng trệt, Lầu 1, Ban công | 30 |
| Phan Xích Long (Phú Nhuận) | Tầng trệt, Phòng máy lạnh, Sân vườn | 30 |

Mỗi khu vực đúng 10 bàn; tổng 9 khu vực / 90 bàn trong PostgreSQL main local.
Backend lưu tại `aicos_table_reservation.table_reservation`; Mobile đọc qua API.
Tên khu vực không hardcode vào widget hoặc lấy từ danh sách demo trong API Mode.

Đã thêm 54 bàn, đổi tên 3 khu vực qua PUT `/api/v1/tables/areas/{id}` và POST
`/api/v1/tables/dining-tables/batch`. Giữ nguyên area ID, 36 table ID/QR ban đầu,
mã bàn và dữ liệu hiện có. Mỗi khu có mã theo prefix cũ `S`, `L`, `N` đến `10`;
prefix của khu được đổi tên vẫn giữ nguyên để không đổi định danh bàn đã dùng.
Các bàn mới có sức chứa luân phiên 2/4/4/6 khách, vị trí 2 cột x 5 hàng, `Available`.
Không migration, thay đổi schema/ACL, xóa bàn hoặc tạo order/payment.

## Thu gọn UI

- Tách `CompactTableCard` và `CompactTableGrid` vào `lib/widgets/tables/`.
- `TableCard` tái sử dụng màu theo trạng thái và thêm biến thể `compact`.
- API Mode: chiều cao card thông thường từ 180 xuống 128px, 3 cột trên
  màn hình 360/393/430px với chữ mặc định, khoảng cách 8px.
- Demo Mode dùng cùng grid; có badge nghiệp vụ thì card cao 148px.
- Cỡ chữ lớn giảm số cột và tăng chiều cao. Màn 320px dùng 2 cột mặc định.
- Giữ mã bàn, trạng thái, sức chứa hoặc số khách/thời lượng phục vụ, badge và nút.
  Tên khu vực nằm ở tiêu đề nhóm, bổ sung trong semantics của card, tránh lặp lại
  trong mỗi thẻ nhỏ. Nút có vùng chạm cao 44px; bàn ngừng phục vụ vẫn bị khóa.
- Giữ tìm kiếm, lọc trạng thái/khu vực, chi tiết bàn và phần Mang về.

Files UI: `compact_table_card.dart`, `compact_table_grid.dart`, `table_card.dart`,
`main_table_map_view.dart`, `table_area_section.dart`.

## Kiểm tra

- Formatter PASS; analyzer 0 issues.
- Full Flutter suite với `--dart-define=AICOS_MAIN_API=false`: 112 PASS, 0 FAIL.
- Test mới `compact_table_grid_test.dart`: 320/360/393/430px; text scale 1/1.6/2;
  badge và các trạng thái; nút active/disabled; width=0; tìm/mở bàn thứ 10.
- Test Flutter dùng DTO fixtures/mock, không coi là kiểm thử PostgreSQL.
- API thật đọc lại cả ba chi nhánh: mỗi chi nhánh 3 khu, mỗi khu 10 bàn; xác minh
  các table ID/QR đã tồn tại không thay đổi.
- SQL `BEGIN READ ONLY` sau khi PostgreSQL khởi động lại: 9 area, 90 table,
  0 khu sai số lượng và 0 orphan/cross-scope table. Không nạp lại dữ liệu sau restart.
- Stack đã dừng giữa lượt kiểm tra (PostgreSQL exit 0, OOM false); chưa xác định
  nguyên nhân dừng. Đã bật lại container hiện có PostgreSQL/Redis/Identity/Table/
  Ordering/Gateway, kiểm tra migration flag false trước khi bật service.
- Chưa chạy bản UI mới trên điện thoại trong lượt này; hot restart/chạy lại Flutter
  để xem kích thước mới. Dữ liệu DB giữ qua restart container và không đi theo Git push.
- Không commit/push.
