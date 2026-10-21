# Phân quyền AICOS Staff

Ngày triển khai: 2026-10-21.

## Phạm vi

AICOS Mobile là một ứng dụng dùng chung cho Nhân viên phục vụ và Thu ngân. Role
được tạo khi đăng nhập; widget chỉ hiển thị thao tác mà role hiện tại được phép
sử dụng.

## Tài khoản demo

| Vai trò | Tài khoản | Mật khẩu |
| --- | --- | --- |
| Thu ngân (`CASHIER`) | `NV1024` | `123456` |
| Nhân viên phục vụ (`WAITER`) | `NV2048` | `123456` |

## Quyền hiện tại

### Nhân viên phục vụ

- Xem/quản lý bàn và tạo order.
- Gửi yêu cầu sửa/hủy order theo trạng thái Bar.
- Theo dõi và thực hiện nghiệp vụ phục vụ món tại bàn.
- Gửi yêu cầu thanh toán.
- Không được phát hành/in bill, xác nhận thanh toán hoặc đóng bill.

### Thu ngân

- Có các thao tác bàn/order dùng chung.
- Phát hành và in lại bill.
- Chọn phương thức và gửi xác nhận thanh toán.
- Đóng bill đã thanh toán.

Các thao tác tài chính vẫn là mock pending, không tự chuyển trạng thái thành công
khi chưa có Backend.

## Cấu trúc code

- `lib/models/staff_session.dart`: role, permission và session model.
- `lib/models/demo_credentials.dart`: hai tài khoản demo và xác thực cục bộ.
- `lib/repositories/demo_session_repository.dart`: lưu session hiện tại.
- `lib/widgets/table_detail/bill_payment_sheet.dart`: UI bill dùng chung, thay đổi
  action theo permission.
- `lib/screens/login_screen.dart`: tạo session sau đăng nhập hợp lệ.
- `lib/screens/home_screen.dart`: nội dung Home theo role.
- `lib/screens/table_detail_screen.dart`: điều phối yêu cầu thanh toán hoặc thao
  tác Thu ngân dựa trên permission.

## Điểm chờ Backend

Sau này response đăng nhập phải trả `role` và `permissions`. Mobile dùng
`permissions` để dựng UI, nhưng Backend vẫn phải kiểm tra quyền trên mọi mutation;
không được tin việc nút đã bị ẩn ở Mobile.

## Kiểm tra

- Widget test xác nhận Waiter chỉ thấy `Gửi yêu cầu thanh toán` và không thấy
  `Phát hành & in bill`, `Xác nhận thanh toán`, `Đóng bill`.
- Widget test hiện có tiếp tục kiểm tra luồng Thu ngân.
- `flutter analyze`: không có lỗi.
- `flutter test --no-pub`: 19/19 test pass.
