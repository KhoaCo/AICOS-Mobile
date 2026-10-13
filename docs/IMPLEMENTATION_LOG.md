# AICOS-Mobile Implementation Log

File này ghi lại các thay đổi đã thực hiện trong project. Khi có thay đổi mới,
hãy thêm một mục mới theo ngày và không xóa lịch sử cũ.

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
