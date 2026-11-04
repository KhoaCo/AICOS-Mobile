# Chọn chi nhánh và dữ liệu Sơ đồ bàn thật

Cập nhật: 2026-11-04 (Asia/Saigon).

**Cập nhật tiếp theo:** dữ liệu đã tăng lên **90 bàn, mỗi khu 10 bàn**, khu vực
khác nhau theo chi nhánh. Xem [bản cập nhật mới nhất](COMPACT_TABLES_AND_AREA_DATA.md).
Số lượng 36 bàn bên dưới ghi lại bước khởi tạo ban đầu.

## Dữ liệu đã lưu trong PostgreSQL main local

Container: `aicos-main-postgres`, project `aicos-main`.
Tenant: `aicos-cashier-local`.

| Chi nhánh | Khu vực | Số bàn |
| --- | --- | --- |
| Hồ Con Rùa (Q.3) | Tầng trệt, Lầu 1, Ngoài sân | 12 |
| Nguyễn Huệ (Q.1) | Tầng trệt, Lầu 1, Ngoài sân | 12 |
| Phan Xích Long (Phú Nhuận) | Tầng trệt, Lầu 1, Ngoài sân | 12 |

Tổng: 3 chi nhánh, 9 khu vực, 36 bàn. Mỗi khu có 4 bàn:

- Tầng trệt: `S01`–`S04`.
- Lầu 1: `L01`–`L04`.
- Ngoài sân: `N01`–`N04`.

Sức chứa lần lượt 2, 4, 4, 6 khách; vị trí lưới 2x2; bàn mới `Available`.
QR do Table service tạo. Không tạo đơn hàng, phiên bàn hoặc payment mẫu.

Chi nhánh cũ `Chi nhánh Local` được đổi tên thành `Hồ Con Rùa (Q.3)` qua API,
giữ nguyên ID và phân công Cashier. Thêm 2 chi nhánh còn lại. Identity lưu branch
trong `aicos_identity.identity.branches`; Table lưu khu/bàn trong
`aicos_table_reservation.table_reservation.table_areas` / `dining_tables`.

Đây là dữ liệu thật trong volume PostgreSQL local, không phải hardcode/mock Mobile.
Commit/push source không tự chuyển dữ liệu này sang database máy khác.

## API và luồng đăng nhập

- Trước đăng nhập: GET `/api/v1/identity/branches/active?tenantCode=...`.
- `AICOS_MAIN_TENANT_CODE` mặc định `aicos-cashier-local`; có thể override bằng dart-define
  khi dùng thương hiệu khác. Không chứa password/token trong cấu hình này.
- Form bắt buộc chọn chi nhánh thật theo ID; hỗ trợ loading, lỗi, rỗng và tải lại.
  Không tự thay bằng demo khi Backend lỗi.
- Giữ nguyên body Backend login `{login, password}`. Sau khi được cấp token,
  đối chiếu branch với phân công nhân viên và GET `/identity/branches/{id}` có bearer
  để xác minh branch còn active/thuộc tenant trước khi nhận phiên.
- Chọn sai chi nhánh, branch ngừng hoạt động hoặc bị từ chối: thu hồi session mới,
  ở lại màn đăng nhập và hiển thị lỗi. Không sửa JWT hoặc quyền trên Backend.
- BrandAdmin có thể chọn chi nhánh của thương hiệu; lựa chọn được chuyển vào
  `MainStaffController` khi mở Home/Sơ đồ bàn, không thay branch claim của tài khoản.
- Cashier `cashier` hiện chỉ được phân công tại Hồ Con Rùa (Q.3). Chọn chi nhánh
  khác bằng tài khoản này bị từ chối theo kiến trúc Backend hiện tại. Chưa tạo thêm
  tài khoản hay thay đổi phân công để truy cập hai chi nhánh còn lại.
- Sơ đồ bàn dùng GET `/api/v1/tables/floor-plan?branchId=...` và GET
  `/api/v1/orders/qr/sessions?branchId=...`. Không thêm dữ liệu giả trong widget.
- Demo Mode giữ nguyên với `--dart-define=AICOS_MAIN_API=false`.

## Tái sử dụng Backend và phạm vi thay đổi

Tái sử dụng PUT/POST `/identity/branches`, GET `/tables/floor-plan`,
POST `/tables/dining-tables/batch`. Kiểm tra dữ liệu tồn tại trước khi thêm;
không tạo bảng, cột, migration hoặc endpoint mới. Không sửa source server.
Không xóa dữ liệu, tạo order/payment, thay credentials/ACL hoặc commit/push.

Đã bật lại các container hiện có PostgreSQL, Redis, Identity, Table, Gateway,
Ordering; xác minh migration startup tắt trước khi bật các .NET service liên quan.
Không tuyên bố toàn bộ stack/menu/payment hoạt động trong bước này.

## Kiểm thử thực tế

- SQL `BEGIN READ ONLY`: 3 branch active, 9 area, 36 table, 0 orphan table.
- Admin GET qua Gateway đọc lại từng branch: 3 area / 12 table mỗi nơi.
- Cashier thật login qua Gateway, GET floor plan và sessions: 3 area / 12 table,
  0 phiên. GET floor plan chi nhánh khác trả 403; đã logout session kiểm tra.
- Formatter PASS; analyzer 0 issues.
- Full Flutter suite với Demo Mode: 108 PASS, 0 FAIL.
- Sau kiểm tra cuối về giữ branch của BrandAdmin khi refresh: analyzer 0 issues,
  18 test repository/controller/staff flow PASS.
- Login widget tests với cấu hình API mặc định: 5 PASS, 0 FAIL; gồm loading/error,
  retry/rỗng, bắt buộc chọn, sai branch, dispose khi HTTP pending và responsive
  360/393/430px. Các test Flutter dùng HTTP MockClient, khác với xác minh API/SQL thật.
- Chưa chạy bản app mới trên điện thoại trong lượt này. Cần hot restart hoặc chạy lại
  `flutter run`; giữ `adb reverse tcp:8081 tcp:8081` để nối Gateway local.

Files chính: `main_branch.dart`, `main_identity_repository.dart`,
`main_backend_config.dart`, `main_staff_controller.dart`, `login_screen.dart`,
`login_form_card.dart`, `login_branch_selector.dart` và các test liên quan.
