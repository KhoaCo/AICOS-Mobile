# Tài khoản Barista và kiểm tra luồng Cashier → Bar

Ngày: 2026-11-04. Backend main, tenant local `aicos-cashier-local`.

| Họ tên | Email đăng nhập | Chi nhánh |
| --- | --- | --- |
| Nguyễn Hoàng Phúc | phuc.barista@aicos-local.test | Hồ Con Rùa (Q.3) |
| Trần Ngọc Mai | mai.barista@aicos-local.test | Nguyễn Huệ (Q.1) |
| Lê Gia Bảo | bao.barista@aicos-local.test | Phan Xích Long (Phú Nhuận) |

Cả ba đã đăng nhập và đọc hàng chờ Bar thành công bằng API thật. Mật khẩu test
dùng cùng mật khẩu Cashier local đã được duyệt, không ghi vào tài liệu hoặc Git.
Không đổi tài khoản cũ. Thông tin khôi phục được mã hóa DPAPI ngoài repository.

## Kết quả thực tế

- Cashier tạo một đơn Bạc xỉu 32.000đ tại S10, Hồ Con Rùa; có session thật.
- Gửi lại cùng request key trả cùng đơn, không tạo thêm phiếu.
- Redis chuyển đơn sang Kitchen; Barista cập nhật Brewing → ReadyForPickup,
  Ordering đồng bộ Preparing → Ready.
- Size M, đường 100%, đá bình thường và ghi chú được lưu tới phiếu Bar.
- Cashier không được pha chế; Barista khác chi nhánh không được xem phiếu: 403.
- Cashier ghi nhận giao món; đơn vẫn Unpaid, không giả lập đã thu tiền.
- Hủy đơn test, xác minh dư nợ 0 rồi đóng phiên qua API: không còn phiếu trong
  hàng chờ hoặc phiên test đang mở. Giữ lịch sử đơn/phiếu đã hủy; không xóa SQL.

Đơn: `ORD-20261104-F68F64`, ID `191f386a-2d0a-4e39-a27d-4de690c8289c`.
Backend giữ một đơn Cancelled/Unpaid, một phiên Closed/Staff và một phiếu
Kitchen Cancelled; bảng payments vẫn 0 dòng.

## Sửa lỗi Backend trong quá trình kiểm tra

POST tạo đơn ban đầu trả 500 vì transaction chống trùng chưa chạy trong
Npgsql execution strategy. Đã sửa tại repository AICOS-BE, giữ endpoint/schema,
build và triển khai lại riêng Ordering với migration tắt. Lần lỗi đầu không
lưu đơn hoặc session nào. Không thay đổi UI hay code ứng dụng Mobile.

- 104 test HTTP Ordering/QR/Kitchen liên quan PASS, 0 skipped; bộ test dùng
  EF InMemory, fake service clients và token test, không phải PostgreSQL.
- Luồng API nêu trên dùng Gateway, PostgreSQL, Redis và tài khoản đăng nhập thật.
- Chưa thử thanh toán, đơn mang về đã thanh toán, lỗi transient được chủ động
  tiêm vào hệ thống hoặc E2E trên thiết bị. Không chạy lại Flutter vì lượt này
  chỉ thay đổi tài liệu Mobile; kết quả Flutter trước đó không phải test mới.
- Không migration, đổi schema/ACL, commit hoặc push.

Chi tiết Backend: `AICOS-BE/docs/LOCAL_BARISTA_FLOW.md`.
