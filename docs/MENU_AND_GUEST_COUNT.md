# Menu thật: đồ uống, thức ăn, combo và nhập số khách

> Cập nhật 2026-11-06: menu đã nâng lên **50 món**. Danh sách và kết quả API thật: [MENU_50_PRODUCTS.md](MENU_50_PRODUCTS.md). Phần 28 món bên dưới là mốc triển khai ban đầu.

Cập nhật 2026-11-04 (Asia/Saigon).

## Dữ liệu đã lưu vào Backend main

Tenant `aicos-cashier-local`, container `aicos-main-postgres`, database `aicos_menu`,
schema `menu`. Không sử dụng PostgreSQL Windows hoặc database Backend cũ.

| Danh mục | Số món |
| --- | --- |
| Cà phê | 6 |
| Trà & Trà sữa | 6 |
| Đồ uống khác | 4 |
| Đồ ăn | 5 |
| Bánh ngọt | 3 |
| Combo | 4 |

Tổng 28 món (16 đồ uống, 8 đồ ăn/bánh, 4 combo), bán tại cả 3 chi nhánh.
Menu có giá/mô tả, size M/L cho món phù hợp, đường/đá, topping trà và chọn làm nóng
cho đồ ăn. Giá mẫu 12.000–69.000đ, chưa gồm phụ thu tùy chọn.

| Combo | Giá trọn bộ |
| --- | --- |
| Bạc xỉu M + Bánh mì hotdog | 55.000đ |
| Cà phê sữa đá M + Bánh mì trứng | 49.000đ |
| Trà đào cam sả M + Croissant bơ | 59.000đ |
| Latte đá M + Tiramisu | 69.000đ |

**Phạm vi combo:** mỗi combo là một product bán theo bộ với giá riêng, tên/mô tả
ghi rõ thành phần. Backend hiện chưa có cấu trúc combo liên kết product con;
không tự tách thành nhiều dòng món, tự trừ nguyên liệu thành phần hoặc đổi món
trong combo. Không giả lập các nghiệp vụ này hoặc tạo schema mới.

Mobile dùng danh mục/món/giá/option IDs từ GET `/api/v1/menu/branches/{branchId}/menu`.
Icon đồ ăn/combo theo tags Backend, không hiển thị tất cả như cà phê.
Chưa thêm ảnh chụp món; `imageUrl` là null, dùng icon hiện có.

## Nạp lại và kiểm tra

Trong repository `AICOS-BE`:

- Fixture: `docs/fixtures/local-staff-menu.psd1` (UTF-8 BOM cho PowerShell 5.1).
- Script: `scripts/Initialize-LocalStaffMenu.ps1`.
- Mặc định chỉ preview; `-Apply` mới tạo danh mục/món còn thiếu và publish.
- Guard kiểm tra project/container main, runtime chạy, migration=false,
  connection target `postgres/aicos_menu/menu_svc`, BrandAdmin local và branch active.
- Dùng credential local DPAPI ngoài Git; không đưa password/token vào fixture/log.
- Món đã có khác giá/danh mục/mô tả thì dừng, không ghi đè. Chỉ publish fixture IDs.
- Đã chạy lại thực tế: vẫn 28 món, publication changed=0, không tạo trùng.
- Tái sử dụng API Categories/Products/Publications; không sửa service code/schema,
  không migration, xóa dữ liệu, tạo đơn/payment thật hoặc commit/push.

SQL READ ONLY xác minh: 6 category, 28 product, 84 branch-product, 58 option group,
156 product option. Cả 3 Cashier thật đọc đủ 28 món, available, giá dương và default
đúng các nhóm required. Đã logout session kiểm tra. Ordering capabilities hiện trả
`counterIdempotency=true` và `counterTableSessions=true`.

## Số khách

- Tạo đơn tại bàn trống: bấm vào số giữa nút +/- để nhập trực tiếp, hoặc tăng/giảm.
- Chỉ nhận số nguyên lớn hơn 0; chặn rỗng/0. Hủy nhập giữ giá trị cũ.
- Không giới hạn theo `seatCount`; ví dụ bàn 2 ghế nhập 12 khách và tăng tiếp được.
- Thông tin ghế ghi rõ là tham khảo; bỏ cách hiển thị `khách / sức chứa`.
- MockOrderRepository cũng bỏ giới hạn theo ghế để Demo/API nhất quán.
- Giữ luồng gọi thêm món và mang về hiện tại; không đổi quy tắc chuyển/ghép bàn
  ngoài phạm vi tạo đơn trong bước này.

**Lưu trữ:** API main hiện chưa có guestCount riêng trên TableSession; Mobile gửi
`Số khách thông báo: N` trong note của order theo contract hiện có. Demo lưu guestCount
trong state bàn. Chưa thêm cột hoặc tuyên bố số khách đã được chuẩn hóa thành field
session trên Backend. Muốn tổng hợp số khách/đổi số khách của phiên đang có khách
cần thiết kế contract/schema riêng trước.

## Files và kiểm thử

Files Mobile: `widgets/create_order/guest_count_selector.dart`, `create_order_header.dart`,
`repositories/mock_order_repository.dart`, `main_operations_repository.dart`,
`main_product_catalog_repository.dart`; `test/guest_count_input_test.dart`,
`menu_food_combo_test.dart`, `widget_test.dart` và tài liệu.

- Formatter PASS; `flutter analyze --no-pub`: 0 issues.
- Full suite `flutter test --no-pub --dart-define=AICOS_MAIN_API=false`: 118 PASS.
- Có test nhập 12 khách cho bàn 2 ghế ở 360/393/430px, tăng tiếp, rỗng/0/hủy,
  Demo submit vượt ghế, API request note=12 và combo product/option IDs,
  phân loại icon, danh mục động, tìm kiếm và giá combo không tính lại theo món con.
- Flutter tests dùng mock HTTP/fixtures. Kiểm tra API Cashier và SQL nói trên là thật;
  không coi mock là PostgreSQL E2E, không tạo order thật để chứng minh test.
- Chưa chạy build UI mới trên thiết bị trong lượt này; hot restart/chạy lại Flutter,
  giữ USB reverse 8081. Chưa chứng nhận luồng Kitchen/Payment end-to-end.
