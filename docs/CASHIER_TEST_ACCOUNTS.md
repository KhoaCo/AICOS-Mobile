# Tài khoản thu ngân local và tên người đăng nhập

Cập nhật 2026-11-04 (Asia/Saigon).

## Tài khoản thật trên Backend main local

| Họ tên | Email đăng nhập | Chi nhánh |
| --- | --- | --- |
| Nguyễn Thùy Linh | linh.cashier@aicos-local.test | Hồ Con Rùa (Q.3) |
| Trần Minh Anh | anh.cashier@aicos-local.test | Nguyễn Huệ (Q.1) |
| Lê Hoàng Nam | nam.cashier@aicos-local.test | Phan Xích Long (Phú Nhuận) |

Các tài khoản thuộc tenant `aicos-cashier-local`, role `Cashier`, trạng thái active.
Mỗi người chỉ được làm việc tại chi nhánh tương ứng. Tài khoản `cashier` cũ vẫn giữ
nguyên, không đổi tên hoặc mật khẩu.

Mật khẩu test được người dùng chọn và thông báo riêng, không lưu vào tài liệu/source.
Mật khẩu gợi ý đầu tiên không đạt quy tắc hiện tại; người dùng đã chọn mật khẩu khác
đủ 8 ký tự và có chữ/số. Không sửa hoặc nới quy tắc mật khẩu Backend.

Đã tạo bằng POST `/identity/users` với mật khẩu tạm ngẫu nhiên, sau đó đăng nhập
và POST `/identity/auth/change-password` theo quy trình có sẵn. `MustChangePassword`
hiện false. Các checkpoint credentials local được mã hóa bằng DPAPI ngoài repository.
Đã xác minh từng email qua Gateway login + GET me + GET floor plan (3 khu/30 bàn),
kiểm tra họ tên, role, tenant, branch và logout session kiểm tra.

Backend hiện nhận email hoặc username. Bước này sử dụng email; **chưa bổ sung đăng
nhập bằng số điện thoại**. Không lấy số điện thoại giả làm username hoặc mở rộng quyền.

## Hiển thị trên Mobile

- Trang chủ: `Xin chào, <họ tên>` lấy từ `GET /api/v1/identity/auth/me` sau đăng nhập.
- Giữ tên thương hiệu, vai trò và chi nhánh trên header; tên dài có ellipsis/tooltip.
- Trang Cá nhân tiếp tục hiển thị họ tên và email từ Backend.
- Không hardcode tên thu ngân trong widget; không dùng tên demo cho phiên API.
- `HomeHeader.staffName` là tùy chọn nên không đổi dữ liệu/luồng Demo Mode.

Files: `lib/widgets/home/home_header.dart`, `lib/screens/main_staff_screen.dart`,
`test/main_staff_flow_widget_test.dart`.

## Kiểm tra

- API thật: ba email đăng nhập thành công, đúng tên/người/chi nhánh, mỗi người đọc
  được 30 bàn; session kiểm tra được logout.
- Test widget xác minh tên lấy từ GET me (không phải tên cũ trong login response),
  hiển thị trên Home/Cá nhân, responsive 360/393/430px.
- Formatter/analyzer PASS (0 issues); full Flutter suite với
  `--dart-define=AICOS_MAIN_API=false`: 113 PASS, 0 FAIL. Widget tests dùng mock HTTP.
- Chưa chạy bản app mới trên điện thoại trong lượt này; cần hot restart.
- Không migration/schema/ACL, sửa service code, tạo order/payment hoặc commit/push.
