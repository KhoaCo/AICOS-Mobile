# Giao diện Khách hàng / Khách vãng lai (Mobile)

Nhánh `feature/mobile-customer-guest`, tách từ `main`. Phần này **chỉ có giao diện + dữ liệu demo**, chưa gọi Backend.
Một app chung cho nhân viên và khách: màn đăng nhập tự đưa tài khoản khách sang khu vực khách, tài khoản nhân viên giữ luồng cũ.
Không đổi Gradle, port 8081, tenant code hay theme hiện có.

## Cách vào thử (không cần Backend)

Ở màn đăng nhập, khung **"Dành cho khách"**:

- **Gọi món tại bàn / Xem thực đơn**: khách vãng lai. Quét QR (bản demo chọn bàn A01, A02, B05, VIP1 hoặc gõ mã) hoặc chỉ xem thực đơn.
- **Vào thử bằng tài khoản khách (demo)**: thành viên `khach@aicos.vn` / `123456`. Gõ email này vào ô đăng nhập cũng được.
- **Đăng ký**: tạo tài khoản demo. Mã đặt lại mật khẩu demo là `123456`.
- Voucher demo: `CHAOBAN20` (giảm 20.000đ cho đơn từ 50.000đ) và `GIAM10` (giảm 10%). Mỗi mã chỉ dùng được một lần.

## Màn hình

| Vai trò | Màn hình | File |
|---|---|---|
| Khách vãng lai | Chào bạn: quét QR, xem thực đơn, đăng ký để đặt mang đi | `screens/customer/guest_entry_screen.dart` |
| Khách vãng lai | Thực đơn tại bàn, giỏ hàng, thanh toán, gọi nhân viên thu tiền | `screens/customer/customer_menu_screen.dart` (mode `table`) |
| Khách vãng lai | Chỉ xem thực đơn; bấm thêm món sẽ mời đăng ký hoặc quét QR | `customer_menu_screen.dart` (mode `browse`) |
| Cả hai | Món đã gọi tại bàn, tiến trình pha chế | `screens/customer/table_orders_screen.dart` |
| Cả hai | Hóa đơn sau khi thanh toán (giả lập) | `screens/customer/payment_receipt_screen.dart` |
| Thành viên | Đăng ký, quên mật khẩu | `customer_register_screen.dart`, `customer_forgot_password_screen.dart` |
| Thành viên | Chọn quán, rồi 5 tab: Đặt món (mang đi + giờ lấy), Đơn hàng, Tích điểm, Thông báo, Tài khoản | `customer_shell_screen.dart` + các `customer_*_screen.dart` |

Widget dùng lại nằm trong `lib/widgets/customer/`. Món và tùy chọn dùng lại `Product` và `ProductCustomizationSheet` có sẵn.

Ảnh chụp: `docs/screenshots/customer-guest/` (01–13 luồng khách vãng lai, 14–22 luồng thành viên).

## Chỗ nối Backend

Mọi dữ liệu đi qua interface `lib/repositories/customer_repository.dart`. Bản demo là `demo_customer_repository.dart`.
Để nối API, viết `MainCustomerRepository` theo đúng interface rồi đổi một dòng trong `lib/services/app_dependencies.dart`
(`static final CustomerRepository customers = ...`). Màn hình không cần sửa.

| Hàm repository | API (giống web FE, tiền tố `/api/v1`; doc comment trong interface ghi đủ body) |
|---|---|
| `signIn` / `register` / `requestPasswordReset` / `resetPassword` | `POST /identity/auth/login`, `/register`, `/forgot-password`, `/reset-password` |
| `brands` / `selectBrand` | `GET /identity/public/brands`, `POST /identity/auth/select-brand` |
| `branches(tenantCode)` | `GET /identity/branches/active?tenantCode=` |
| `menu(branchId)` | `GET /menu/public/branches/{id}/menu` |
| `bestSellers` | `GET /orders/recommendations` |
| `scanTable` | `POST /orders/qr/scan`, sau đó gửi header `X-Table-Session` |
| `placeTableOrder` | `/orders/qr/cart/items` + `/orders/qr/checkout` |
| `tableOrders` / `callStaff` | `GET /orders/qr/orders`, `POST /orders/qr/session/bill-request` |
| `pickupSlots` / `placeTakeaway` | `GET /orders/pickup-slots/available`, `POST /orders/pickup` |
| `payMethods` | `GET /payments/merchant-settings/available` |
| `pay` | `POST /payments/transactions`, rồi `/payments/transactions/{id}/query` khi khách quay lại app |
| `myOrders` / `cancel` | `GET /orders/mine`, `POST /orders/{id}/cancel` (kèm tài khoản ngân hàng nếu đơn đã trả tiền) |
| `rate` | `POST /customers/feedback` |
| `validateVoucher` | `POST /customers/vouchers/validate` |
| `loyalty` / `myVouchers` / `redeem` / `hunts` / `claimHunt` | `/customers/me/loyalty`, `/me/vouchers`, `/me/redemptions`, `/customers/vouchers/hunt/{id}/claim` |
| `notifications` / `markAllRead` | `/customers/me/notifications` |
| `updateProfile` / `eraseMyData` | hồ sơ khách (taste dùng cho gợi ý), `POST /customers/me/erase` |

Quy tắc demo bám theo Backend để màn hình hiển thị đúng khi nối API: 10.000đ = 1 điểm khi đã thanh toán; mỗi voucher dùng một lần;
chỉ hủy được khi đơn chờ thanh toán hoặc chờ pha chế; hủy đơn đã thanh toán phải nhập tài khoản nhận hoàn tiền và chờ quản lý chi nhánh duyệt.

## Thanh toán giả lập

`pay()` trả về `PaymentReceipt` (`simulated = true`, mã giao dịch `SIM-...`). Màn hóa đơn ghi rõ
"Hóa đơn giả lập của bản demo, chưa gửi lên Backend". Khi nối API, `pay()` mở trang của payOS/MoMo/ZaloPay
rồi query giao dịch và trả về cùng kiểu `PaymentReceipt` (`simulated = false`).

## Còn lại khi nối thật

- Quét QR bằng camera: cần thêm package scanner, có thể phải chỉnh quyền camera và Gradle. Bản này chưa đụng tới.
- Đăng nhập Google: nút đang tắt, chờ Backend.
- Mở trang thanh toán (url_launcher hoặc WebView) và deep link quay lại app.
- Xóa dữ liệu cá nhân: nút có sẵn ở tab Tài khoản (`eraseMyData` → `POST /customers/me/erase`).
