# Tích hợp Backend main theo từng bước

## 2026-11-05 — Chỉ tiếp tục luồng vận hành, tạm dừng Payment

Xem [tiến độ Phase A–F](STAFF_ORDER_OPERATIONS_PROGRESS.md): thêm sự kiện giao món
độc lập thanh toán/Kitchen consumer, expectedSessionId khi gọi thêm và GET polling
foreground. Giữ API/Demo/theme, không sửa Payment/Bill/close; serving từng món,
approval/merge và durable recovery còn BLOCKED do thiếu persistence/policy.
Chưa deploy; runtime cũ chưa tự có contract mới. Mobile add-more có capability guard.

> Cập nhật: đã tiếp tục tích hợp bàn/menu/order/Kitchen và sửa contract Ordering.
> Trạng thái hiện tại, UI được tái sử dụng, giới hạn Payment và kết quả runtime:
> [MAIN_BACKEND_SYNC_STATUS.md](MAIN_BACKEND_SYNC_STATUS.md).
> Nội dung kế hoạch và bước Identity bên dưới là mốc ban đầu, không phải trạng thái mới nhất.

Ngày: 2026-11-03. Đối chiếu source AICOS-BE main và các tài liệu
`BACKEND_API_CATALOG.md`, `BACKEND_ARCHITECTURE_AUDIT.md`,
`MOBILE_MAIN_API_MAPPING.md` trong repository Backend. Không phục hồi adapter BE cũ.

## UI cần gì và Backend có gì

| Mobile | Backend main | Trạng thái tích hợp / việc tiếp theo |
| --- | --- | --- |
| Đăng nhập, tài khoản, đăng xuất | POST `/api/v1/identity/auth/login`, `/refresh`, `/logout`; GET `/me` | Đã nối adapter và form; cần tài khoản hợp lệ để kiểm thử trên stack thật |
| Sơ đồ bàn, khu vực | GET `/api/v1/tables/floor-plan`, `/areas`, `/dining-tables` | Bước 2: giữ UUID và tên khu vực thật; enum TableArea demo không đại diện mọi khu vực Backend |
| Danh mục và tùy chọn món | GET `/api/v1/menu/public/branches/{branchId}/menu` | Bước 3: map product + optionIds, không dùng variantId của BE cũ |
| Home / QR / cần xử lý | Orders, Kitchen queue, QR sessions, staff notifications | Có các API thành phần; cần phối hợp paging/filter/branch, không lấy báo cáo Management bằng Cashier |
| Đơn tại bàn / mang về | POST `/api/v1/orders`, GET danh sách và chi tiết | Có; staff order tại bàn chưa tự gắn QR table session, cần thống nhất trước khi gom lượt/bill |
| Ai gọi món, thời gian | Order có cashierId/customerId/createdAtUtc | Thiếu tên cashier trong DTO; không gán tên demo hay truy cập directory quản lý ngoài quyền |
| Chi tiết bàn, lượt gọi | GET order và QR session bill | Cần chốt session/order grouping trước khi nối chi tiết bàn |
| Trạng thái Bar | GET `/api/v1/kitchen/queue`, tickets/batches | Có; quyền xem và quyền đổi trạng thái khác nhau |
| Cash payment | POST `/api/v1/payments/transactions/cash` | Có nhưng chưa nối; cần kiểm thử đồng thời/chống thanh toán trùng |
| QR và xác nhận nhận tiền | Transaction/checkout/webhook | Provider hiện mô phỏng, chưa có luồng xác nhận thủ công bằng chứng tương đương UI; chưa bật thanh toán thật |
| In bill | Receipt API | GET receipt có ghi print counters, không chứng minh máy in thành công |
| Đóng phiên | POST QR session close | Chưa có settlement guard đầy đủ trên manual/idle close; chưa nối nút kết thúc |
| Chuyển/ghép bàn, tách/điều chỉnh bill | Không có contract tương đương trọn luồng UI | Cần bổ sung BE đúng service sở hữu trước khi bật |
| Thông báo | CustomerEngagement staff notifications | Có; nối sau order/Kitchen |
| Ca làm việc | Workforce mine/attendance | Cần employee/assignment thật; không suy ra ca từ giờ điện thoại |

Các path rút gọn ở bảng phải đối chiếu catalog Backend trước khi triển khai.
Không gọi GET receipt, stickers hoặc payment detail để smoke read-only: chúng có thể ghi dữ liệu.

## Bước 1 đã triển khai

- `MainBackendConfig`: chỉ bật bằng `AICOS_MAIN_API=true` và URL Gateway do người chạy cung cấp.
  Cờ BE cũ `AICOS_API_*` tiếp tục không có tác dụng.
- HTTP client riêng: JSON camelCase, timeout 15 giây cho request và response body,
  không follow redirect kèm credentials, không tự retry, không hiển thị raw error body.
- Repository Identity riêng: login `{login,password}`, GET me có Bearer, refresh rotation
  được chia sẻ giữa các request đồng thời, logout gửi refreshToken và xóa token cục bộ.
  Kết quả refresh/login đến muộn sau logout không được khôi phục phiên.
- Giữ nguyên role main, chỉ nhận Cashier/BranchManager/BrandAdmin có tenant.
  Không đổi Customer/Barista/SuperAdmin thành thu ngân hoặc gán quyền demo.
- Token chỉ tồn tại trong RAM, đóng/hot restart app phải đăng nhập lại. Chưa có secure
  persistence, auto-restore hoặc ghi nhớ ca ở chế độ API. Không lưu mật khẩu.
- Form online không điền tài khoản demo, không cho chọn chi nhánh giả; branchId lấy
  từ Identity. Không tạo ca làm việc hoặc tên chi nhánh giả từ thông tin thiếu.
- Sau login thật, hiển thị thông tin từ GET me trong trang tài khoản tạm thời.
  Các route nghiệp vụ đang chuyển về trang này cho đến khi adapter tương ứng được nối.
  UI demo và các nút sẵn có được giữ trong chế độ demo, chưa trộn vào phiên thật.
- UI hiển thị yêu cầu đổi mật khẩu nếu Backend trả mustChangePassword;
  API đổi mật khẩu chưa tích hợp. Chưa mở các thao tác nghiệp vụ.

## Cách chạy

Từ 2026-11-04, `flutter run` mặc định bật API main với Gateway
`http://127.0.0.1:8081`. Demo dùng
`flutter run --dart-define=AICOS_MAIN_API=false`, không cần Backend.

Để thử Identity qua Gateway local mới, dùng USB hoặc emulator và reverse cổng:

```powershell
adb devices
adb -s <DEVICE_ID> reverse tcp:8081 tcp:8081
flutter run -d <DEVICE_ID>
```

Thay `<DEVICE_ID>` bằng thiết bị đang kết nối. Reverse dùng cho cả emulator/điện thoại
qua adb, không cần mở Gateway ra LAN. Backend/Gateway phải đang chạy sẵn.
Không tự khởi động Docker hay thay firewall trong bước này. Android debug đã có
`usesCleartextTraffic=true`; không nới chính sách HTTP của bản release. Release cần HTTPS.

Phải dùng tài khoản main hợp lệ, không dùng `NV1024/123456` demo cho Backend.
Theo báo cáo deployment trước, database main mới còn trống; chưa tạo brand/branch/Cashier
trong lượt tích hợp này. Có API không đồng nghĩa đã đăng nhập E2E thành công.

## Kiểm thử và giới hạn

Unit/widget tests dùng `http.MockClient`, token chuỗi fixture không phải JWT do Identity
phát hành. Bao phủ contract login/me/logout, refresh đồng thời, 401, role không phù hợp,
logout khi mạng lỗi, refresh đến muộn, problem details và DTO sai.
Widget test kiểm tra online login ở 360/393/430px, rồi me/logout, không có credentials demo.
Đây không phải PostgreSQL integration test, không chứng minh login thật/ACL/refresh thật.

Không chạy API ghi trên Backend trong lượt này; không tạo tài khoản, JWT thật, seed,
migration hoặc sửa AICOS-BE. Kết quả formatter/analyze/test cuối được ghi trong
`IMPLEMENTATION_LOG.md`.

## Bước tiếp theo

1. Xác minh tài khoản Cashier hợp lệ (tenant + branch) trên Backend đang dùng.
2. Nối sơ đồ bàn đọc từ floor-plan, xử lý khu vực động/loading/empty/error và quyền.
3. Nối danh mục món; sau đó mới tạo đơn và theo dõi trạng thái.
4. Giải quyết các khoảng trống session/settlement/payment trước khi bật tài chính.
