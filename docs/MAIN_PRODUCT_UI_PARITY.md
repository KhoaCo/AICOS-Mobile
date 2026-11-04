# Khôi phục UI chọn/tùy chỉnh món khi dùng Backend

Cập nhật 2026-11-04 (Asia/Saigon).

## Nguyên nhân khác giao diện trước khi nối BE

Danh sách món vẫn dùng chung `ProductCatalog`, `ProductCard` và `CreateOrderScreen`.
Khác biệt chính nằm trong `ProductCustomizationSheet`: khi `backendOptions=true`,
widget chuyển sang `MainProductOptionsSheet`, trước đây render tất cả nhóm bằng
`FilterChip` chung thay cho thẻ Size và accordion Đường/Đá/Topping của UI demo.

Adapter API cũng chưa giữ metadata `kind` của option group; mọi nhóm nhận giá trị
mặc định `other`, nên không biết phải trình bày nhóm nào như Size/Đường/Đá/Topping.

## Thay đổi

- `MainProductCatalogRepository` ánh xạ `Size`, `Sugar`, `Ice`, `Topping`, `Other`
  từ Backend vào model; thêm kind `size`, không đoán loại theo tên dịch.
- Tách `MainOptionGroupSection` để phối hợp UI cho từng nhóm theo dữ liệu thật.
- Dùng lại các thành phần thiết kế ban đầu: thẻ Size, `CustomizationOptionAccordion`,
  `CustomizationSelectionRow`, `ProductToppingSelector`, header/footer cũ.
- `CustomizationSizeSelector` dùng chung cho Demo/API; thẻ tự xuống dòng khi nhiều
  size, giữ kiểu bo góc, màu và giá phụ thu. Chọn bằng ID nếu Backend cung cấp ID.
- Đường/Đá dạng accordion; topping có tìm kiếm, checkbox, nút chọn/bỏ và badge.
  Giữ trạng thái mở/tìm kiếm khi cuộn giữa các nhóm.
- Khôi phục kiểu tiêu đề/hint ghi chú cho Bar và nút giảm số lượng bị khóa ở 1.
- Không tự thêm size, đường/đá hoặc topping cho đồ ăn/combo nếu API không có.
  Không tạo lựa chọn/demo fallback hay gắn nhãn gợi ý topping giả khi BE chưa cung cấp.
- Danh mục, tên món, giá và số lượng món của menu thật có thể khác demo; layout
  danh sách món không bị thay bằng một màn hình khác.

## Giữ đúng nghiệp vụ API

- `MainOptionSelection` vẫn quyết định mặc định, số lượng chọn và dependency bằng ID.
- UI khóa lựa chọn không đáp ứng dependency/đã đạt maxSelections; cho phép bỏ lựa chọn
  đã chọn. Radio bắt buộc không tự bỏ khi bấm lại lựa chọn hiện tại.
- Backend topping dùng mỗi option ID tối đa một lần theo contract hiện tại; không
  giả lập số lượng topping 2–5 như demo khi API không hỗ trợ.
- Đổi size làm topping phụ thuộc không còn hợp lệ thì engine bỏ topping đó.
- Giá size/option tính một lần qua `backendOptionIds`; size UI không bị cộng lần nữa
  vào `CartItem.size.extraPrice`. Sửa món giữ ID, note, số lượng và options của giỏ.
- Body tạo đơn và giá do Backend xác định không đổi. Không sửa service/DTO API/DB,
  chạy migration, tạo account/order/payment, restart Backend hoặc commit/push.

## Files

- `lib/models/order_creation_models.dart`
- `lib/repositories/main_product_catalog_repository.dart`
- `lib/widgets/create_order/main_product_options_sheet.dart`
- `lib/widgets/create_order/main_option_group_section.dart`
- `lib/widgets/create_order/customization_options.dart`
- `lib/widgets/create_order/topping_selector.dart`
- `test/main_product_options_ui_test.dart`, `test/main_staff_flow_widget_test.dart`

## Kiểm thử

- Formatter PASS; analyzer 0 issues; `git diff --check` PASS.
- Full Flutter suite với `--dart-define=AICOS_MAIN_API=false`: 122 PASS, 0 FAIL.
- Chạy riêng UI API với cấu hình mặc định bật: 7 PASS, 0 FAIL.
- Kiểm tra ở 360/393/430px, dùng đúng widget chung của UI cũ; chọn đường/đá/topping,
  không cộng size hai lần, dependency/max selection, cuộn giữa nhóm, sửa món đã chọn,
  đồ ăn/combo không có tùy chọn giả và giỏ hàng không gửi order khi chỉ thêm món.
- Các test dùng HTTP MockClient/DTO fixtures; không phải PostgreSQL E2E hoặc ảnh
  chụp thực tế trên điện thoại. Chưa chạy bản build mới trên thiết bị trong lượt này.
- Hot restart/chạy lại Mobile để xem UI cập nhật; không cần restart BE do thay đổi này.
