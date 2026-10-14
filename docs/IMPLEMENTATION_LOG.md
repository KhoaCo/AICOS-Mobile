# AICOS-Mobile Implementation Log

File này ghi lại các thay đổi đã thực hiện trong project. Khi có thay đổi mới,
hãy thêm một mục mới theo ngày và không xóa lịch sử cũ.

## 2026-10-14 — Bắt buộc đăng nhập khi khởi động ứng dụng

### Đã thực hiện

- Đổi route khởi động mặc định của `AicosApp` từ `/home` sang `/login`.
- Trang chủ chỉ được mở sau khi thông tin demo được xác thực thành công và màn
  đăng nhập gọi `pushReplacementNamed('/home')`.
- Cho phép truyền `initialRoute` vào `AicosApp` để widget test có thể kiểm tra
  độc lập các màn sau đăng nhập mà không thay đổi hành vi production.
- Bổ sung regression test xác nhận lần mở app đầu tiên thấy Đăng nhập và chưa
  render dữ liệu Home/Sơ đồ bàn.

### File liên quan

- `lib/main.dart`
- `test/widget_test.dart`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- `dart format lib/main.dart test/widget_test.dart`: thành công.
- `flutter analyze`: không có lỗi.
- `flutter test --no-pub test/widget_test.dart`: 12/12 tests pass, gồm kiểm tra
  app khởi động ở Login và đăng nhập demo thành công mới hiển thị Home.

## 2026-10-14 — Đặc tả API Backend theo UI hiện có

### Đã thực hiện

- Thêm tài liệu riêng liệt kê API BE cần cho các màn đã code: Đăng nhập, Home,
  Sơ đồ bàn, Chi tiết bàn và Tạo đơn / Gọi thêm món.
- Chia roadmap P0–P4, nêu rõ API nào có thể triển khai song song, dependency và
  thứ tự bàn giao để Mobile tích hợp sớm.
- Chuẩn hóa enum bàn, Bar, in bill, thanh toán; quy ước tiền, thời gian,
  idempotency, phân quyền Waiter và response lỗi.
- Thêm mẫu request/response JSON cho Auth, Bàn, Chi tiết bàn, Menu, Tạo order,
  Hoàn tất dọn bàn, Dashboard và Tiếp nhận yêu cầu hỗ trợ.
- Ghi rõ realtime có thể làm sau và các API chưa cần cho phạm vi UI hiện tại.

### File liên quan

- `docs/BACKEND_API_REQUIREMENTS.md`
- `docs/README.md`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- Đối chiếu contract với model và mock repository Flutter hiện tại.
- Không thay đổi code Flutter, cấu hình Gradle, commit hoặc push.

## 2026-10-14 — Sửa thanh giỏ hàng che toàn màn Tạo đơn

### Đã thực hiện

- Xác định `Column` hiển thị tạm tính trong `FloatingCartBar` dùng
  `MainAxisSize.max`, khiến `Scaffold.bottomNavigationBar` giãn theo chiều cao
  khả dụng và container màu nâu che gần toàn bộ màn hình.
- Đổi cột nội dung sang `MainAxisSize.min` để thanh giỏ hàng chỉ cao theo nội
  dung, giữ nguyên số lượng, tổng tiền và nút `Xem giỏ hàng`.
- Bổ sung regression test xác nhận thanh giỏ hàng cao dưới 120px sau khi thêm
  món.

### File liên quan

- `lib/widgets/create_order/floating_cart_bar.dart`
- `test/widget_test.dart`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- `dart format`: thành công.
- `flutter analyze`: không có lỗi.
- Regression test luồng tạo đơn và chiều cao `FloatingCartBar`: pass 1/1.
- `flutter build apk --debug --no-pub`: build APK thành công.
- Dừng kiểm tra emulator theo yêu cầu; không thao tác trên thiết bị thật đang
  kết nối.

## 2026-10-14 — Sửa lỗi chiều rộng âm tại Quick Actions

### Đã thực hiện

- Xác định nguyên nhân lỗi tại phép tính `(constraints.maxWidth - 10) / 2`:
  khi `LayoutBuilder` nhận chiều rộng tạm thời bằng `0`, kết quả trở thành
  `-5` và được truyền vào `SizedBox`.
- Tách `ResponsiveTwoColumnWrap` để tính layout hai cột an toàn theo chiều rộng
  hữu hạn; tự chuyển về một cột khi không đủ chỗ và không tạo width âm/infinity.
- Áp dụng helper cho Quick Actions và Operations vì cả hai section dùng cùng
  phép tính không an toàn; giữ nguyên toàn bộ nút và giao diện hai cột trên các
  kích thước Android mục tiêu.
- Bổ sung widget test cho viewport 360px, 393px, 430px và regression test với
  constraint rộng 0px.

### File liên quan

- `lib/widgets/home/quick_actions_section.dart`
- `lib/widgets/home/operations_section.dart`
- `lib/widgets/home/responsive_two_column_wrap.dart`
- `test/widget_test.dart`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- `dart format lib test`: thành công.
- `flutter analyze`: không có lỗi.
- `flutter test`: 14/14 tests pass.
- Build và cài debug APK thành công trên Pixel 4a emulator (Android 17/API 37).
- Khởi chạy app bằng Android Activity, process vẫn hoạt động; log thiết bị không
  có `BoxConstraints`, `RenderBox was not laid out`, assertion `LayoutBuilder`,
  `FATAL EXCEPTION` hoặc lỗi rendering Flutter.
- Phiên `flutter run` đầu tiên mất kết nối debug service protocol sau khi app đã
  được cài và Flutter engine khởi động; việc kiểm tra runtime sau đó được thực
  hiện trực tiếp bằng log Android.

## 2026-10-13 — Audit và hoàn thiện toàn bộ UI Tạo đơn

### Đã thực hiện

- Đọc lại toàn bộ HTML/Tailwind/JavaScript và lập bảng đối chiếu trước khi sửa
  tại `CREATE_ORDER_UI_AUDIT.md`.
- Hoàn thiện màn hình chính theo thiết kế: nhãn số món, gọi nhanh, product card,
  disabled state và floating cart có badge/CTA riêng.
- Làm lại bottom sheet tùy chỉnh với size grid theo món; accordion đường/đá có
  icon, mô tả, badge, chevron, selected background/border và dấu check.
- Hoàn thiện topping: tìm kiếm không dấu, clear search, badge số lượng/phụ thu,
  Khuyên dùng, Các topping khác, checkbox, bộ đếm tối đa 5 và empty state.
- Làm lại footer cố định gồm bộ đếm món, CTA và giá cập nhật tức thời; giữ xử lý
  keyboard, SafeArea và chiều cao 88%.
- Hoàn thiện giỏ hàng với header/subtitle/badge bàn, chi tiết cấu hình, sửa/xóa,
  tổng số lượng, tạm tính, ghi chú quy trình và hai CTA.
- Hoàn thiện bottom sheet xác nhận với badge loại đơn, đầy đủ option món, tổng
  cộng và card lưu ý nghiệp vụ; không thêm VAT/phí chưa được cấu hình.
- Tách modal gửi thành ba trạng thái riêng: loading, success và failure. Failure
  cho phép retry cùng request id hoặc quay lại giỏ; chỉ xóa giỏ sau khi lưu đơn.
- Giữ nguyên navigation/repository và các trạng thái Chờ Bar, chưa phát hành bill,
  chưa thanh toán.
- Tách code theo trách nhiệm thành header, option/accordion, topping, footer,
  sheet phối hợp và dialog trạng thái để dễ đọc, kiểm thử và debug.

### File liên quan

- `lib/screens/create_order_screen.dart`
- `lib/repositories/mock_product_repository.dart`
- `lib/widgets/create_order/product_customization_sheet.dart`
- `lib/widgets/create_order/product_catalog.dart`
- `lib/widgets/create_order/customization_header.dart`
- `lib/widgets/create_order/customization_options.dart`
- `lib/widgets/create_order/topping_selector.dart`
- `lib/widgets/create_order/customization_footer.dart`
- `lib/widgets/create_order/cart_bottom_sheet.dart`
- `lib/widgets/create_order/order_confirmation_sheet.dart`
- `lib/widgets/create_order/order_submission_dialog.dart`
- `lib/widgets/create_order/floating_cart_bar.dart`
- `lib/widgets/create_order/product_card.dart`
- `test/widget_test.dart`
- `docs/CREATE_ORDER_UI_AUDIT.md`
- `docs/CREATE_ORDER_IMPLEMENTATION.md`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- `dart format lib test`: thành công.
- `flutter analyze`: không có lỗi.
- `flutter test`: 12/12 tests pass.
- Test UI chạy ở 360px, 393px và 430px; bao phủ accordion/topping và modal
  loading/failure/retry/success, không ghi nhận overflow.
- Không chạy Android Emulator trong phiên này.

## 2026-10-13 — Tạo đơn / Gọi thêm món

### Đã thực hiện

- Thêm màn hình Flutter native dùng chung cho tạo đơn bàn Trống và gọi thêm món
  ở bàn Có khách, giữ theme AICOS và tối ưu viewport 360–412px.
- Thêm tìm kiếm món không dấu, bộ lọc danh mục và khóa chọn món Tạm hết.
- Thêm tùy chỉnh size, đường, đá, topping, ghi chú, số lượng; giỏ hàng hỗ trợ
  sửa, xóa, tăng giảm và gộp món cùng cấu hình.
- Thêm bước xác nhận, loading chống bấm lặp, kết quả thành công/thất bại và giữ
  giỏ hàng khi gửi lỗi.
- Thêm mock product/order repository; mã order tuần tự và idempotency theo
  `requestId`.
- Đồng bộ đơn mới vào `DemoTableRepository`: trạng thái Bar là Chờ Bar, bill
  chưa phát hành và chưa thanh toán; không giả lập bill thành công.
- Nối luồng từ Sơ đồ bàn và Chi tiết bàn; chặn bàn Chờ dọn.
- Ghi nhận project chưa có màn hình Danh sách đơn nên chưa thể nối UI đó.
- Sửa overflow hàng điều chỉnh số lượng trong giỏ ở chiều rộng 360px.

### File liên quan

- `lib/screens/create_order_screen.dart`
- `lib/controllers/create_order_controller.dart`
- `lib/models/order_creation_models.dart`
- `lib/repositories/mock_product_repository.dart`
- `lib/repositories/mock_order_repository.dart`
- `lib/models/demo_table_repository.dart`
- `lib/widgets/create_order/`
- `lib/screens/table_screen.dart`
- `lib/screens/table_detail_screen.dart`
- `test/create_order_controller_test.dart`
- `test/widget_test.dart`
- `docs/CREATE_ORDER_IMPLEMENTATION.md`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- `dart format lib test`: thành công.
- `flutter analyze`: không có lỗi.
- `flutter test`: 10/10 tests pass.
- Test mới bao phủ tìm kiếm không dấu, lọc danh mục, gộp cấu hình, chống gửi
  trùng và luồng tạo đơn đến dữ liệu Chi tiết bàn ở viewport 360px.
- Không chạy Android Emulator trong phiên này.

## 2026-10-12 — Màn hình đăng nhập AICOS STAFF

### Đã thực hiện

- Chuyển thiết kế Google Stitch từ HTML/Tailwind CSS sang Flutter Widgets thuần.
- Khôi phục toàn bộ nội dung tiếng Việt bị lỗi encoding trong source HTML.
- Áp dụng các màu, khoảng cách, bo góc và shadow theo Tailwind config gốc.
- Thêm font local `Be Vietnam Pro` và `Space Grotesk`.
- Tải và sử dụng logo AICOS Staff dưới dạng local asset.
- Thêm nhập tài khoản, mật khẩu và chức năng hiện/ẩn mật khẩu.
- Thêm chọn hoặc nhập chi nhánh và tùy chọn ghi nhớ ca.
- Thêm dialog hướng dẫn khi quên mật khẩu.
- Thêm trạng thái loading và thông báo đăng nhập thất bại.
- Không tích hợp backend và không giả lập đăng nhập thành công.
- Dùng nội dung cuộn và `SafeArea` để tránh overflow khi bàn phím mở.
- Thêm widget tests cho render, hiện/ẩn mật khẩu, loading và lỗi đăng nhập.

### Cấu trúc liên quan

```text
lib/
├── main.dart
├── screens/
│   └── login_screen.dart
├── theme/
│   └── app_theme.dart
└── widgets/login/
    ├── login_brand_header.dart
    ├── login_error_alert.dart
    ├── login_footer.dart
    ├── login_form_card.dart
    └── login_input_field.dart
```

### Kiểm tra

- `flutter pub get`: thành công.
- `flutter analyze`: không có lỗi tại thời điểm triển khai ban đầu.
- `flutter test`: 2 tests pass tại thời điểm triển khai ban đầu.
- Không chạy `flutter run` vì không có Android Emulator đang hoạt động.

## 2026-10-12 — Refactor cấu trúc màn hình đăng nhập

### Đã thực hiện

- Rút gọn `login_screen.dart` để file chỉ quản lý state và hành vi màn hình.
- Tách brand header, form card, input field, error alert và footer thành các widget riêng.
- Giữ các widget chi tiết chỉ dùng nội bộ ở chế độ private để API thư mục widget gọn.
- Tạo file nhật ký này để lưu lại các thay đổi của project.
- Thêm `AGENTS.md` để duy trì quy tắc tách code và cập nhật nhật ký cho các lần làm việc sau.

### Kiểm tra sau refactor

- `dart format lib test`: thành công.
- `flutter analyze`: không có lỗi.
- `flutter test`: 2/2 tests pass.

## 2026-10-13 — Home Dashboard cho AICOS Staff

### Đã thực hiện

- Chuyển giao diện Home Dashboard từ HTML Google Stitch sang Flutter Widgets thuần.
- Thêm header, thông tin ca làm, banner Bar hoàn thành món, danh sách cần xử lý,
  thao tác một chạm, theo dõi order tại Bar, thống kê vận hành, lưu ý ca và
  bottom navigation.
- Loại bỏ các section trùng lặp trong HTML và giữ đúng một section cho từng
  nhóm nội dung nghiệp vụ.
- Tách dữ liệu demo vào `HomeDashboardData`; số yêu cầu hỗ trợ trên thống kê
  được tính từ trạng thái danh sách thay vì hardcode riêng.
- Nút `Tiếp nhận` cập nhật yêu cầu S03 sang trạng thái đã tiếp nhận và cập nhật
  số liệu vận hành tương ứng.
- Thêm bottom sheet chi tiết món đã hoàn thành, gồm trạng thái in bill và thanh
  toán độc lập; không thêm quyền xác nhận thanh toán hoặc xuống bill cho Waiter.
- Phạm vi triển khai chỉ gồm UI và tương tác demo cục bộ; không gọi API, không
  thêm backend và không triển khai logic nghiệp vụ thanh toán.
- Cho phép mở bottom sheet chỉ đọc cho order đang được Bar xử lý.
- Các thao tác chưa có màn hình đích trong project hiển thị `SnackBar` phù hợp,
  không tạo màn hình nghiệp vụ giả.
- Giữ màn hình đăng nhập hiện có tại route `/login` và dùng Home Dashboard làm
  màn hình khởi chạy để phục vụ kiểm tra giao diện mới.
- Bổ sung widget tests cho render dashboard, tiếp nhận yêu cầu và bottom sheet.

### File liên quan

- `lib/main.dart`
- `lib/theme/app_theme.dart`
- `lib/models/home_dashboard_data.dart`
- `lib/screens/home_screen.dart`
- `lib/widgets/home/*.dart`
- `test/widget_test.dart`
- `docs/IMPLEMENTATION_LOG.md`

### Dữ liệu demo và phần chờ tích hợp

- Banner bàn N04, yêu cầu S03/L02, order Bar S03/S02, số bàn và số món hiện là
  dữ liệu demo tập trung, sẵn sàng thay bằng API.
- Tạo đơn, sơ đồ bàn, món đã xong, đổi/gộp bàn, danh sách đơn, thông báo và cá
  nhân đang chờ các màn hình/route nghiệp vụ tương ứng.

### Kiểm tra

- `dart format lib test`: thành công.
- `flutter analyze`: không có lỗi.
- `flutter test`: 3/3 widget tests pass, gồm kiểm tra layout rộng 360px.
- Không chạy `flutter run` vì chưa có Android Emulator hoạt động trong phiên này.

## 2026-10-13 — Hoàn thiện giao diện Chi tiết bàn

### Đã thực hiện

- Thay chi tiết dạng bottom sheet bằng màn hình toàn trang theo HTML mới.
- Đồng bộ S02 về Tầng trệt, 3 khách, bắt đầu 14:15 và nhân viên Thùy Linh.
- Thời lượng phục vụ được tính động từ `startedAt`.
- Đồng bộ hai lượt order `#BK-881` và `#BK-885` với dữ liệu Sơ đồ bàn.
- Hiển thị độc lập trạng thái Bar, in bill và thanh toán trên từng lượt.
- Thêm danh sách món, tổng 165.000đ và còn chưa thanh toán 55.000đ.
- Giữ quyền Waiter ở chế độ xem, không có xác nhận thanh toán hoặc đóng bill.
- Các nút Xem bill, Đổi bàn và Gọi thêm món chỉ là điểm tích hợp UI.
- Thêm `TABLE_DETAIL_IMPLEMENTATION.md` và cập nhật mục lục tài liệu.

### File liên quan

- `lib/screens/table_detail_screen.dart`
- `lib/screens/table_screen.dart`
- `lib/models/table_model.dart`
- `lib/models/demo_table_repository.dart`
- `lib/widgets/table_detail/`
- `test/widget_test.dart`
- `docs/TABLE_DETAIL_IMPLEMENTATION.md`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- `dart format lib test`: thành công.
- `flutter analyze`: không có lỗi.
- `flutter test`: 6/6 widget tests pass.
- Test Chi tiết bàn chạy ở viewport 360px và xác nhận không có RenderFlex
  overflow sau khi điều chỉnh card bàn và nhãn thông tin.
- Không chạy `flutter run` vì chưa có Android Emulator hoạt động trong phiên này.

## 2026-10-13 — Tài khoản đăng nhập demo

### Đã thực hiện

- Thêm tài khoản cố định `NV1024` với mật khẩu `123456`.
- Hiển thị thông tin tài khoản demo ngay dưới nút đăng nhập.
- Xác thực cục bộ sau trạng thái loading; đúng thông tin sẽ chuyển sang `/home`,
  sai thông tin sẽ hiển thị thông báo lỗi hiện có.
- Không gọi API và không bổ sung backend hoặc lưu trữ thông tin đăng nhập.

### File liên quan

- `lib/models/demo_credentials.dart`
- `lib/screens/login_screen.dart`
- `lib/widgets/login/login_form_card.dart`
- `test/widget_test.dart`
- `docs/LOGIN_IMPLEMENTATION.md`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- `dart format lib test`: thành công.
- `flutter analyze`: không có lỗi.
- `flutter test`: 6/6 widget tests pass, gồm đăng nhập bằng tài khoản demo và
  điều hướng thành công đến Home.
- Không chạy `flutter run` vì chưa có Android Emulator hoạt động trong phiên này.

## 2026-10-13 — Sơ đồ bàn và tách tài liệu theo màn hình

### Đã thực hiện

- Thêm UI Sơ đồ bàn gồm 30 bàn, ba khu vực và ba trạng thái.
- Thêm tìm kiếm, bộ lọc kết hợp, empty state và số liệu tính từ mock data.
- Thêm bottom sheet chi tiết theo từng bàn với order, bill, tổng tiền và tiền
  chưa thanh toán.
- Tách riêng trạng thái Bar, trạng thái phát hành/in bill và trạng thái thanh toán.
- Thêm dialog xác nhận `Dọn xong` và cập nhật state demo cho bàn hợp lệ.
- Nối Bottom Navigation và thao tác nhanh giữa Home với Sơ đồ bàn.
- Dùng `DemoTableRepository` chung cho số liệu bàn và order S02/S03 trên Home.
- Giữ nguyên N04 trên banner Home và ghi nhận mâu thuẫn với danh mục S/L/B.
- Ghi nhận tổng hợp 17/10/3 trong HTML không khớp 30 card thực tế 14/13/3; UI
  dùng số đếm tính từ danh sách card.
- Chỉ triển khai UI và mock state cục bộ, không gọi API hoặc thêm backend.
- Chia tài liệu chi tiết thành `LOGIN_IMPLEMENTATION.md`,
  `HOME_DASHBOARD_IMPLEMENTATION.md` và `TABLE_MANAGEMENT_IMPLEMENTATION.md`;
  thêm `docs/README.md` làm mục lục.

### File liên quan

- `lib/main.dart`
- `lib/models/table_model.dart`
- `lib/models/demo_table_repository.dart`
- `lib/models/home_dashboard_data.dart`
- `lib/screens/home_screen.dart`
- `lib/screens/table_screen.dart`
- `lib/widgets/app_bottom_navigation.dart`
- `lib/widgets/tables/`
- `lib/widgets/home/operations_section.dart`
- `test/widget_test.dart`
- `docs/*.md`

### Kiểm tra

- `dart format lib test`: thành công.
- `flutter analyze`: không có lỗi.
- `flutter test`: 5/5 widget tests pass.
- Widget tests bao phủ viewport 360px, điều hướng Home ↔ Bàn, tìm kiếm và bộ lọc
  kết hợp, bottom sheet S02, trạng thái bill chưa phát hành và `Dọn xong`.
- Không chạy `flutter run` vì chưa có Android Emulator hoạt động trong phiên này.
