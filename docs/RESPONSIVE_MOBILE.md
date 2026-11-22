# Responsive AICOS Staff Mobile

Ngày cập nhật: 22/11/2026.

## Phạm vi

Layout thích ứng theo không gian thực tế của Flutter, không theo tên/model điện
thoại. Giữ theme AICOS, API, quyền và nghiệp vụ hiện có; không thêm package,
khóa xoay màn hình hoặc giới hạn cỡ chữ hệ thống.

Ma trận widget tests bao gồm 28 nhóm UI: đăng nhập Demo/API, Home Demo, Sơ đồ bàn
Demo/API, phục vụ, thông báo, cá nhân Demo/API, tạo đơn tại bàn/mang về, chi tiết
bàn, chi tiết đơn API, Session Bill, Cash, QR phiên/mang về, Home/Overview/Shift
thu ngân, Barista/chi tiết phiếu, preview K80, tùy chỉnh món Demo/API, giỏ hàng,
thanh giỏ hàng và khung điều hướng Main Staff.

## Các thay đổi

- Sơ đồ bàn Demo/API cho header, tìm kiếm và bộ lọc cuộn cùng nội dung. Tránh
  trường hợp các phần cố định chiếm hết chiều cao khi xoay ngang/tìm kiếm.
- Chọn món dùng một `CustomScrollView` và `SliverList` có dựng món theo nhu cầu.
  Header, tìm kiếm, danh mục và danh sách cùng cuộn; bàn phím không ép danh sách
  vào chiều cao âm. Giữ nguyên callback chọn món, bộ lọc, loading/error/retry.
- Quick Actions và thống kê Cash/QR chia cột theo chiều rộng **và** cỡ chữ.
  Guard chiều rộng 0/hẹp/unbounded; không tính `width` âm.
- Tiêu đề, tổng tiền lượt gọi món và các action phụ tự xuống dòng khi cần.
  Chart tăng kích thước theo chữ và chuyển chú giải xuống dưới khi thiếu chỗ.
  Dropdown hoạt động thu ngân nhận chiều rộng thực tế thay vì kích thước tự nhiên.
- `AdaptiveSheetBody` dùng chung cho tùy chỉnh món và giỏ hàng: giữ action cố
  định khi đủ chỗ, cuộn cả nội dung khi thiếu chiều cao/bàn phím mở/chữ lớn.
  Giỏ hàng chọn chế độ theo **chiều cao tối thiểu của khung kéo** để không đổi
  cây Scrollable giữa một thao tác kéo. Header/footer giỏ hàng tách file riêng.
- Thanh giỏ hàng và footer tùy chỉnh món xếp dọc khi màn hình hẹp/chữ lớn; không
  bỏ nút, che tổng tiền hoặc thu nhỏ font để né overflow.
- Không thay đổi HTML/khổ in K80, giá snapshot, thanh toán hoặc trạng thái đơn.

## Ma trận

Kích thước dưới đây là logical pixels, không phải độ phân giải vật lý thiết bị.

| Viewport | Cỡ chữ |
| --- | --- |
| 320 × 568 | 100% |
| 360 × 640 | 100%, 200% |
| 393 × 852 | 130% |
| 430 × 932 | 200% |
| 568 × 320 | 130% |
| 844 × 390 | 200% |
| 600 × 960 | 100% |
| 800 × 1280 | 130% |
| 1280 × 800 | 200% |

`test/mobile_responsive_test.dart`: 280 trường hợp, gồm cuộn nội dung dựng trễ,
kiểm tra nút lưu/xác nhận vẫn tiếp cận được, bàn phím 280px (dọc)/140px (ngang)
cho đăng nhập, tìm món, Cash và ghi chú tùy chỉnh. Safe-area trên/dưới mô phỏng
24px. Backend fixtures sử dụng `MockClient`; không gọi Backend/database thật.

`test/responsive_layout_behaviour_test.dart`: kiểm tra chuyển cột theo cỡ chữ,
Quick Actions ở chiều rộng 0/1/200/360 và xoay màn hình khi đã đổi số lượng món,
giữ dữ liệu rồi lưu từ layout ngang.

## Cách kiểm tra

```powershell
flutter analyze
flutter test --dart-define=AICOS_MAIN_API=false
flutter test --dart-define=AICOS_MAIN_API=false test/mobile_responsive_test.dart test/responsive_layout_behaviour_test.dart
```

Cờ Demo dành cho các test điều hướng Demo sẵn có. Các test UI Main dùng adapter
API với fixtures riêng, không lấy số liệu Demo để kết luận Backend E2E PASS.

Kết quả: **719 PASS, 9 SKIP, 0 FAIL**, analyzer **0 issues**. Trong đó có 280
trường hợp ma trận và 3 test hành vi responsive. Đăng nhập API với fixture đúng
contract `status=Active` kiểm tra riêng thêm 10/10 PASS; có chồng lặp, không cộng
vào tổng. 9 live-stack tests cần biến môi trường/stack test riêng vẫn SKIP, không
coi là Backend E2E hoặc thử thanh toán thật thành công.

Sau bước rút gọn danh sách widget Cash/QR, chạy lại Dashboard + responsive
behaviour: **17 PASS**, analyzer cuối **0 issues**; không cộng dồn với regression.

Lần đầu regression thiếu cờ Demo có 22 lỗi kỳ vọng dữ liệu Demo; lần kiểm tra
tiếp theo phát hiện 2 lỗi layout đăng nhập Demo và một thao tác test chạm nút
ngoài viewport. Đã sửa layout, căn vị trí thao tác test và chạy lại toàn bộ
PASS. Không tính các lượt lỗi trước đó là PASS.

Formatter trên 27 file Dart thay đổi: 0 đổi. Kiểm tra cả repo bằng `--output=none`
thấy một file cũ `cashier_shift_summary.dart` chưa đúng formatter; không sửa file
ngoài phạm vi. `git diff --check` PASS. Không thay đổi mã kiểm tra auth, dữ liệu
hay feature flag để làm tests qua.

## Giới hạn xác minh

- Widget tests không chứng minh mọi mẫu máy vật lý/iOS, font của mọi hãng,
  bàn phím tùy biến hay mọi trạng thái modal nghiệp vụ đều đã kiểm thử.
- Chưa chạy app trên điện thoại/tablet thật trong lượt này; chưa kiểm thử
  notch ngang, chia cửa sổ thực tế, Android accessibility hoặc máy in K80 thật.
- Không thay đổi Backend, dữ liệu, credentials, payOS, database hay Gradle;
  không commit/push hoặc bật tính năng vận hành trong task này.
