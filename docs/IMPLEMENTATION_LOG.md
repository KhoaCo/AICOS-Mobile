# AICOS-Mobile Implementation Log

File này ghi lại các thay đổi đã thực hiện trong project. Khi có thay đổi mới,
hãy thêm một mục mới theo ngày và không xóa lịch sử cũ.

## 2026-10-24 — Home đọc hàng đợi Bar từ Kitchen API

- Thêm `ApiStaffOperationsRepository` và nối qua `AppDependencies` để Home API
  Mode đọc `GET /api/v1/kitchen/queue` cùng Table Map thật.
- Ánh xạ mã order, loại phục vụ, món, size, số lượng, trạng thái và thời gian;
  trạng thái `PREPARING` được phân biệt với `PENDING`.
- Thêm loading, lỗi/thử lại và xử lý phiên hết hạn trên Home.
- API Mode ẩn QR, hỗ trợ, payment queue, ready queue và thao tác bàn chưa có
  contract Backend; không hiển thị dữ liệu demo dưới dạng dữ liệu thật.
- Kitchen chưa trả bàn/session nên UI ghi `Phục vụ tại bàn` thay vì tự đoán mã
  bàn; order `TAKEAWAY` ghi `Mang về · Nhận tại quầy`.
- Xác minh Billing hiện chưa đủ để bật an toàn: thiếu query theo session/order,
  in bill, thanh toán và đóng bill. Xác minh Takeaway còn thiếu tên khách, mã
  nhận món và API danh sách.
- Thêm tài liệu `docs/KITCHEN_QUEUE_API_INTEGRATION.md`, cập nhật API gap và
  thêm unit test mapping Kitchen Queue.
- Không thay đổi schema, migration hoặc dữ liệu PostgreSQL.
- `flutter analyze --no-pub`: không có issue; toàn bộ 86/86 Flutter test pass.

## 2026-10-23 — Chi tiết bàn đọc dữ liệu Ordering thật

- Tách `TableDetailRepository` với implementation Demo/API để tái sử dụng đúng
  màn Chi tiết bàn hiện có, không tạo screen trùng.
- API Mode đọc order theo session từ `GET /api/v1/orders/?sessionId=...` và ánh
  xạ món, variant, option, giá, ghi chú cùng trạng thái pha chế.
- Tự refresh chi tiết sau khi quay lại từ Gọi thêm món.
- Thêm loading, lỗi/thử lại và xử lý session hết hạn.
- Ẩn toàn bộ mutation, bill và thanh toán mock trong API Mode; chỉ giữ xem chi
  tiết và Gọi thêm món bằng API thật.
- Không gắn nhãn chưa thanh toán khi chưa đọc Billing API; dùng `Tổng Ordering`
  và thông báo trạng thái Billing đang chờ tích hợp.
- Thêm test mapping session orders sang Table Detail read-only.
- Không thay đổi schema hoặc dữ liệu PostgreSQL.
- `flutter analyze --no-pub`: không có issue; toàn bộ 85/85 Flutter test pass.

## 2026-10-23 — Tạo order tại bàn bằng API thật

- Thêm `ApiOrderRepository`; API Mode mở Table Session rồi tạo order `DINE_IN`
  bằng các endpoint Table và Ordering thật.
- Thêm UUID v4 request ID để giữ idempotency khi người dùng retry cùng request.
- Gửi đúng `variantId` và `optionIds` từ Catalog, kiểm tra `minSelect/maxSelect`
  trước khi gửi.
- Giữ option ID cho Đường/Đá và giới hạn topping API về một lựa chọn đúng với
  contract tập `optionIds` của Backend.
- Xử lý conflict mở phiên bằng refresh và tái sử dụng session đang mở; response
  session được dùng ngay cả khi refresh map tạm lỗi.
- Bật Tạo đơn thật từ bàn Trống trong API Mode; chưa mở Chi tiết order hoặc đơn
  mang về API để tránh trộn dữ liệu mock.
- Ghi rõ số khách hiện chỉ là state UI vì Backend chưa có trường lưu tương ứng.
- Thêm test UUID và integration repository mở phiên → refresh map → tạo order.
- Không thay đổi schema hoặc dữ liệu PostgreSQL.
- `flutter analyze --no-pub`: không có issue; toàn bộ 84/84 Flutter test pass.

## 2026-10-23 — Kết nối Mobile với Catalog API

- Thêm `ProductCatalogRepository` và `ApiProductCatalogRepository` để API Mode
  đọc menu thật từ `GET /api/v1/menu/catalog`.
- Giữ `MockProductRepository` cho Demo Mode qua cùng một abstraction.
- Ánh xạ category, sản phẩm, variant ID, giá, option group và option; quy đổi
  variant rẻ nhất thành giá cơ sở và các size còn lại thành phần chênh lệch.
- Không trộn nhóm Đường/Đá vào topping; giữ metadata option group cho bước nối
  payload Ordering tiếp theo.
- Thêm loading, lỗi, thử lại và xử lý session hết hạn trên màn Tạo đơn.
- Thêm 2 test contract cho mapping Catalog và lỗi API có nội dung từ Backend.
- Không thay đổi schema hoặc dữ liệu PostgreSQL.
- `flutter analyze --no-pub`: không có issue; toàn bộ 82/82 Flutter test pass.

## 2026-10-23 — Kết nối Mobile với Table API

- Tách `TableMapRepository` khỏi các mutation order demo để API Mode không dùng
  nhầm dữ liệu giả cho workflow chưa tích hợp.
- Thêm `ApiTableRepository` đọc `GET /api/v1/tables/map`, ánh xạ ID bàn, ID phiên,
  khu vực, sức chứa và ba trạng thái bàn từ Backend.
- Nối thao tác `Dọn xong` với `POST /api/v1/tables/{tableId}/cleaned` và refresh
  map sau khi Backend xác nhận.
- Thêm loading, lỗi tải, thử lại và xử lý session hết hạn tập trung về Login.
- API Mode ẩn đơn mang về mock và không mở Tạo đơn/Chi tiết order mock; Demo Mode
  giữ nguyên toàn bộ luồng UI hiện tại.
- Không giả số khách khi Backend chưa trả trường này; UI dùng nhãn `Đang phục vụ`.
- Thêm 3 test cho mapping map thật, dọn bàn + refresh và giữ dữ liệu cũ khi API lỗi.
- Không thay đổi schema hoặc dữ liệu PostgreSQL.
- `flutter analyze --no-pub`: không có issue; toàn bộ 80/80 Flutter test pass.

## 2026-10-23 — HTTP client xác thực dùng chung

- Thêm `AuthenticatedApiClient` làm hạ tầng chung cho các repository API tiếp theo.
- Tự gắn Bearer token, refresh trước hạn 30 giây và retry đúng một lần sau `401`.
- Gom request refresh đang chạy để tránh nhiều API đồng thời rotate token lặp.
- Phiên hết hạn/bị từ chối sẽ xóa secure token và trả lỗi session rõ ràng.
- `AppDependencies` dùng chung một `TokenStore` cho Identity và API client, tránh
  mỗi repository giữ một nguồn token khác nhau.
- Thêm tài liệu riêng và 4 test cho Bearer, proactive refresh, retry 401 và token
  hết hạn. Không thay đổi UI hoặc schema database.
- `flutter analyze`: không có issue; toàn bộ 77/77 Flutter test pass.

## 2026-10-23 — Sửa crash khi khởi động API Mode trên máy thật

- Sửa lỗi `Null check operator used on a null value` tại `MaterialApp` khi app
  chuyển từ trạng thái khôi phục session sang router đăng nhập.
- Nguyên nhân là hai `MaterialApp` có cấu hình navigation khác nhau bị Flutter
  tái sử dụng cùng element/state; gán key riêng để vòng đời navigation tách biệt.
- Cho phép inject chế độ API và `AuthenticationRepository` vào `AicosApp` phục
  vụ test, không thay đổi cấu hình production.
- Thêm widget test tái hiện startup API không có session và xác nhận chuyển tới
  Login mà không phát sinh exception.
- Xác nhận trực tiếp trên điện thoại Android thật: màn Login hiển thị bình thường,
  không còn màn lỗi đỏ sau hot restart.
- Build/chạy lại với `AICOS_API_MODE=true` và Backend URL mạng LAN trên thiết bị
  CPH2333 thành công; Login hiển thị chế độ tự chọn chi nhánh, không lộ tài khoản demo.
- `flutter analyze`: không có issue; toàn bộ 73/73 Flutter test pass.

## 2026-10-23 — Tạo tài khoản development cho Identity Backend

- Seed idempotent trực tiếp vào `aicos_db` một tenant `AICOS-DEV`, chi nhánh
  `HCR`, role `MANAGER`/`CASHIER` và hai tài khoản development tương ứng.
- Dữ liệu được ghi trong transaction, tái sử dụng cấu trúc `public` hiện có;
  không tạo migration, không đổi schema và không xóa dữ liệu nghiệp vụ.
- Password được hash theo định dạng ASP.NET Core Identity V3; không lưu mật khẩu
  plaintext trong source code hoặc tài liệu repository.
- Kiểm thử bằng Identity service thật: Cashier/Manager login `200`, `/auth/me`
  trả đúng Cashier tại HCR và logout revoke refresh session trả `204`.
- Không thêm mã Backend hoặc công cụ C# vào repository Flutter Mobile.

## 2026-10-23 — Hoàn thiện vòng đời phiên Identity trên Flutter

- API Mode khôi phục phiên lúc mở app bằng token trong secure storage và
  `GET /api/v1/identity/auth/me`; có màn hình chờ, lỗi kết nối và nút thử lại.
- Tự gọi `POST /api/v1/identity/auth/refresh` khi access token sắp hết hạn hoặc
  `/auth/me` trả 401; refresh token mới được thay thế an toàn trong secure storage.
- Refresh token hết hạn, bị từ chối hoặc tài khoản mất quyền sẽ xóa session cục
  bộ và đưa người dùng về Login, không cho đi thẳng vào màn hình protected.
- Đăng xuất/đổi tài khoản gọi `POST /api/v1/identity/auth/logout` để Backend thu
  hồi refresh token. Nếu mất mạng, ứng dụng vẫn xóa token cục bộ và thông báo rõ.
- Khóa các nút đổi tài khoản/đăng xuất trong lúc xử lý để tránh gửi yêu cầu lặp.
- Bổ sung 5 test repository cho `/auth/me`, refresh chủ động, refresh sau 401,
  token hết hạn và logout revoke token.
- `flutter analyze`: không có issue; toàn bộ 72/72 Flutter test pass.

## 2026-10-23 — Flutter Identity API Mode

- Giữ nguyên Login UI và Demo Mode mặc định; thêm API Mode qua `--dart-define`.
- Tách `AuthenticationRepository` thành implementation demo/API, không để screen
  xử lý HTTP hoặc parse JSON.
- Nối `POST /api/v1/identity/auth/login`, gồm luồng tài khoản thuộc nhiều chi nhánh.
- Lưu access/refresh token và hạn dùng bằng `flutter_secure_storage`; không hiển
  thị tài khoản demo khi chạy API Mode.
- Thêm Internet permission production và chỉ cho HTTP nội bộ ở Android debug;
  không thay đổi Gradle.
- Thêm 3 test cho mapping Cashier, chọn branch và lỗi 401.
- `flutter analyze`: không có issue; toàn bộ 67/67 Flutter test pass.

## 2026-10-23 — Bắt đầu Backend Billing

- Ánh xạ `bills`, `bill_items`, `payments`, `refunds` có sẵn trong `aicos_db.public`;
  không tạo migration hay sửa Flutter UI.
- Thêm Ordering REST contract liệt kê order theo session và API tạo/đọc bill cho
  tại bàn hoặc mang về; tổng tiền luôn lấy từ Backend.
- Dùng `requestId` chống bill trùng và transaction `SERIALIZABLE` cho thao tác ghi.
- 4 test foundation và PostgreSQL HTTP create → retry → read đạt; dữ liệu bill/order
  thử nghiệm được cleanup. Chưa giả lập thanh toán/in thành công vì schema thiếu
  actor audit và trạng thái in độc lập; thay đổi DB phải trình SQL trước.
- Đã tạo bản xem trước `AICOS-BE/docs/PENDING_PAYMENT_AUDIT_MIGRATION.sql`; chưa
  chạy SQL, chưa apply migration và chưa thay đổi dữ liệu thật.
- Toàn Backend hiện đạt 59/59 test: 6 BuildingBlocks và 53 smoke/integration.

## 2026-10-23 — Hoàn thành Backend Preparation

- Thêm hàng đợi pha chế theo branch và state machine `PENDING → PREPARING → READY`.
- Cashier/Waiter chỉ xem; Manager/SystemAdmin mới được đổi trạng thái do database
  và role hiện chưa có Barista. Backend không giả lập Bar đã duyệt.
- Tái sử dụng `orders`, `order_items`, `order_item_events`; không tạo migration.
- Thêm transaction `SERIALIZABLE` chống hai thiết bị cập nhật cùng item; conflict
  không làm mất event hoặc ghi sai trạng thái.
- Thêm 4 unit/HTTP test và 1 PostgreSQL integration test cho queue, branch scope,
  state machine, actor event và cleanup dữ liệu.
- PostgreSQL thật đạt queue → `PREPARING` → `READY`; không còn dữ liệu test sau chạy.
- Toàn Backend đạt 54/54 test: 6 BuildingBlocks và 48 smoke/integration.

## 2026-10-23 — Bắt đầu Backend Ordering

- Audit `orders`, `order_items`, `order_item_options`, `order_item_events` trong
  `aicos_db.public`; cả bốn bảng hiện có 0 row.
- Xác nhận Staff Mobile chỉ dùng `DINE_IN` và `TAKEAWAY`, không triển khai giao hàng.
- Bổ sung Table session read contract để Ordering kiểm tra phiên qua REST thay vì
  đọc chéo bảng của Table service.
- Test contract Table liên quan đạt 5/5; không tạo migration và không sửa UI Mobile.
- Đã ánh xạ bước đầu bốn entity Ordering và quan hệ `NO ACTION` trong Backend;
  build toàn solution 16 project đạt 0 warning/error.
- Đã thêm API Create/Add Order và GET Tracking; chỉ hỗ trợ tại bàn/mang về, tính
  giá phía Backend, chống request trùng và lưu người gọi món qua item event.
- Ordering HTTP PostgreSQL integration đạt create → retry idempotent → tracking;
  actor và tổng tiền đúng, dữ liệu test cleanup về 0.
- Toàn Backend đạt 49/49 test; cross-service E2E được dành cho Phase 6.

## 2026-10-23 — Backend Catalog read API

### Đã thực hiện

- Tiếp tục Phase 3 master plan tại `AICOS-BE`; không tạo UI Mobile mới.
- Ánh xạ sáu bảng Catalog trong `aicos_db.public`, không tạo migration.
- Thêm API menu theo branch JWT, category và tìm kiếm; response gồm products,
  variants, option groups và options đang active/available.
- Tách Domain, Persistence, Contracts, Query Service và Endpoints theo service boundary.

### Kiểm tra

- Build Backend: 16 project, 0 warning/error.
- PostgreSQL HTTP integration với branch/category/search thành công.
- Sau cleanup, sáu bảng Catalog cùng tenant/branch test đều có 0 row.
- Không thay đổi source Flutter ngoài nhật ký này.

## 2026-10-23 — Backend Table map và session lifecycle

### Đã thực hiện

- Tiếp tục Phase 3 master plan trong repository `AICOS-BE`; không tạo UI Mobile mới.
- Ánh xạ `table_areas`, `cafe_tables`, `table_sessions`, `table_session_tables`
  hiện có trong `aicos_db.public`; không tạo migration.
- Thêm API lấy sơ đồ theo branch JWT, mở phiên bàn, đóng phiên và xác nhận dọn xong.
- Áp dụng state machine `AVAILABLE → OCCUPIED → CLEANING → AVAILABLE` và transaction
  `SERIALIZABLE` cho thao tác thay đổi trạng thái.
- Không giả lập số khách/người mở phiên vì schema hiện chưa có hai trường này.

### File Backend liên quan

- `src/Services/TableReservation/AICOS.TableReservation.Api/Domain/TableModels.cs`
- `src/Services/TableReservation/AICOS.TableReservation.Api/Features/TableOperations/`
- `src/Services/TableReservation/AICOS.TableReservation.Api/Persistence/`
- `src/Services/TableReservation/AICOS.TableReservation.Api/Program.cs`
- `tests/AICOS.Services.SmokeTests/TableOperationsServiceTests.cs`
- `tests/AICOS.Services.SmokeTests/PostgresTableOperationsIntegrationTests.cs`
- Các tài liệu Markdown Backend liên quan.

### Kiểm tra

- Build Backend: 16 project, 0 warning/error.
- Smoke tests tại thời điểm triển khai: 37/37 pass.
- PostgreSQL HTTP integration: map (`200`) → mở phiên (`201`) → đóng phiên (`200`)
  → dọn xong (`200`).
- Sau cleanup, `tenants`, `branches`, `table_areas`, `cafe_tables`,
  `table_sessions`, `table_session_tables` đều có 0 row như trước test.
- Không thay đổi source Flutter ngoài nhật ký này.

## 2026-10-23 — Backend Identity staff provisioning

### Đã thực hiện

- Tiếp tục Phase 3 của master plan tại repository `AICOS-BE`; không tạo UI Mobile mới.
- Thêm API Management để tạo tài khoản nhân viên, membership và assignment thật
  trong `aicos_db.public`.
- Giới hạn Manager theo branch, chỉ SystemAdmin được tạo Manager; không mở đăng
  ký công khai và không hardcode credential.
- Không tạo migration vì sáu bảng Identity cần dùng đã tồn tại.

### File Backend liên quan

- `Features/StaffProvisioning/StaffProvisioningContracts.cs`
- `Features/StaffProvisioning/StaffProvisioningService.cs`
- `Features/StaffProvisioning/StaffProvisioningEndpoints.cs`
- `Program.cs`
- `tests/AICOS.Services.SmokeTests/AuthenticationServiceTests.cs`
- `tests/AICOS.Services.SmokeTests/PostgresStaffProvisioningIntegrationTests.cs`
- Các tài liệu Markdown API/workflow/status/changelog/TODO.

### Kiểm tra

- Build Backend: 16 project, 0 warning/error.
- Smoke tests: 31/31 pass.
- PostgreSQL HTTP integration: Manager login → tạo Cashier (`201`) → email trùng
  (`409`) → Cashier login thành công.
- Sau cleanup, `tenants`, `branches`, `users`, `roles`, `tenant_users`,
  `staff_assignments`, `refresh_sessions` đều có 0 row như trước test.
- Không thay đổi source Flutter ngoài nhật ký này.

## 2026-10-23 — Apply Identity migration vào `aicos_db`

### Đã thực hiện

- Sau khi người dùng duyệt SQL, apply baseline public và refresh session vào
  database chính thức.
- Giữ nguyên 35 bảng gốc; thêm EF history và `refresh_sessions`.
- Xác minh hai migration đã applied, không còn pending.

### Kiểm tra

- `aicos_db`: 37 bảng, trong đó 35 bảng gốc.
- EF history: 2 migration.
- `refresh_sessions`: 3/3 FK `NO ACTION`, 5 index, 0 bản ghi ban đầu.
- Sáu bảng Identity gốc vẫn có 0 bản ghi như trước migration.
- HTTP integration trên `aicos_db`: login 200, me 200, refresh 200, logout 204.
- Dữ liệu test dùng ID ngẫu nhiên đã cleanup; 7 bảng Identity/refresh
  trở về 0 bản ghi.

## 2026-10-23 — Map Backend trực tiếp vào `aicos_db.public`

### Đã thực hiện

- Xác nhận `aicos_db` là database chính thức, có 35 bảng trong `public`.
- Chuyển Identity DbContext sang dùng trực tiếp sáu bảng có sẵn; không
  tạo bảng trùng trong schema `identity`.
- Hai migration cũ chưa apply đã được thay bằng baseline không DDL và
  migration chỉ thêm `public.refresh_sessions`.
- Sinh SQL chờ duyệt; chưa apply vào database chính thức.

### File liên quan

- Backend `IdentityOrganizationService.cs`
- Backend `Domain/IdentityModels.cs`
- Backend `Persistence/IdentityOrganizationDbContext.cs`
- Backend `Persistence/IdentityModelConfiguration.cs`
- Backend `Persistence/Migrations/20261023040204_BaselineExistingIdentityTables.cs`
- Backend `Persistence/Migrations/20261023040310_AddRefreshSessions.cs`
- Backend `docs/PENDING_IDENTITY_PUBLIC_MIGRATION.sql`
- Backend `docs/DATABASE_ANALYSIS.md`, `MICROSERVICES_ARCHITECTURE.md`,
  `API_INTEGRATION.md`, `FEATURES_STATUS.md`, `CHANGELOG.md`, `TODO.md`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- Connection read-only: `aicos_db@localhost:5432`, 35 bảng `public`.
- SQL review: không create/alter/drop sáu bảng gốc; không delete/truncate.
- Migration test trên bản sao schema-only: đạt; database tạm đã xóa.
- Backend build: 16 project, 0 warning, 0 error.
- Backend tests: 32/32 đạt.
- `aicos_db` chính thức chưa bị thay đổi.

## 2026-10-23 — Refresh session Identity Backend

### Đã thực hiện

- Bổ sung refresh-token rotation, revoke/logout idempotent và `/auth/me`.
- Raw refresh token không lưu database; chỉ lưu SHA-256 hash.
- Bổ sung concurrency token và migration `AddRefreshSessions` có 3 FK
  `NO ACTION`.
- Review SQL và apply thử hai migration trên PostgreSQL tạm; không apply
  vào `aicos_db`.

### File liên quan

- Backend `Domain/IdentityModels.cs`
- Backend `Features/Authentication/AuthenticationService.cs`
- Backend `Features/Authentication/SessionService.cs`
- Backend `Features/Authentication/RefreshTokenFactory.cs`
- Backend `Features/Authentication/AuthenticationEndpoints.cs`
- Backend `Persistence/IdentityModelConfiguration.cs`
- Backend `Persistence/Migrations/20261023034706_AddRefreshSessions.cs`
- Backend `tests/AICOS.Services.SmokeTests/AuthenticationServiceTests.cs`
- Backend `docs/API_DOCUMENTATION.md`, `BUSINESS_WORKFLOWS.md`,
  `DATABASE_ANALYSIS.md`, `FEATURES_STATUS.md`, `CHANGELOG.md`, `TODO.md`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- Backend build: 16 project, 0 warning, 0 error.
- Backend tests: 32/32 đạt.
- Migration test DB: 8 table trong schema `identity` gồm history, 2 migration
  recorded, 3/3 FK của refresh session là `NO ACTION`.
- `aicos_db` thật không thay đổi.

## 2026-10-23 — Harden migration Identity Backend

### Đã thực hiện

- Backup `aicos_db` bằng custom-format và schema-only trước thay đổi.
- Regenerate migration Identity pending sau khi sửa FK `NO ACTION`, branch mặc
  định `INACTIVE` và quy tắc chuẩn hóa email.
- Review SQL idempotent và test migration trên database PostgreSQL tạm.
- Không apply migration vào `aicos_db`; database thật không thay đổi.

### File liên quan

- Backend `Domain/IdentityModels.cs`
- Backend `Persistence/IdentityModelConfiguration.cs`
- Backend `Persistence/Migrations/20261023032947_InitialIdentitySchema.cs`
- Backend `tests/AICOS.Services.SmokeTests/AuthenticationServiceTests.cs`
- Backend `docs/DATABASE_ANALYSIS.md`, `CHANGELOG.md`, `FEATURES_STATUS.md`, `TODO.md`
- `docs/BACKEND_MIGRATION_AUDIT.md`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- Backend build: 16 project, 0 warning, 0 error.
- Backend tests: 27/27 đạt.
- Migration test DB: 6/6 FK `NO ACTION`, check/default/history đầy đủ.
- `aicos_db`: 35 bảng, chỉ schema `public`, 0 bảng lịch sử EF.

## 2026-10-23 — Đối chiếu lịch sử migration Backend

### Đã thực hiện

- Kiểm tra mọi schema và xác nhận `aicos_db` không có bảng
  `__EFMigrationsHistory`.
- Chạy `dotnet ef migrations list` với database thực tế; migration duy nhất
  `20261022161359_InitialIdentitySchema` đang `Pending`.
- Đối chiếu 33 cột, PK, FK, unique và index của sáu bảng Identity giữa
  schema `public` và migration `identity`.
- Xác định migration trùng chức năng nhưng không tương đương cấu trúc;
  vì vậy không xóa, không sửa và không apply trong lần audit này.
- Lập danh sách migration cần giữ, migration có thể regenerate và các
  điều kiện backup/review bắt buộc trước thay đổi.

### File liên quan

- `docs/BACKEND_MIGRATION_AUDIT.md`
- `docs/README.md`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- `dotnet ef migrations list`: 1 migration pending, 0 migration applied.
- PostgreSQL metadata: 35 bảng, 208 cột; không có lịch sử EF.
- Database và migration Backend không bị thay đổi.
- `flutter analyze`: không có lỗi.
- Toàn bộ test suite: 64/64 đạt.

## 2026-10-23 — Audit toàn bộ PostgreSQL và migration

### Đã thực hiện

- Audit read-only toàn bộ 35 bảng/208 cột trong `aicos_db`.
- Kiểm tra 35 PK, 50 FK, 16 unique constraint/index và trạng thái validation.
- Xác nhận tất cả bảng đều rỗng nên chưa có duplicate, orphan hoặc quan hệ cần
  remap ID.
- Xác nhận runtime khớp `Database.sql` và chưa có bảng/cột ngoài thiết kế.
- Phát hiện 41 FK chưa có index hỗ trợ và toàn database chưa có check constraint.
- Đối chiếu migration Identity, phát hiện trùng chức năng với bảng `public` và
  khác biệt về timezone, nullability, default branch, email uniqueness, cascade.
- Lập phương án backup, service-owned migration và cutover an toàn.
- Không tạo/apply migration, không xóa/gộp bảng và không thay đổi dữ liệu.

### File liên quan

- `docs/DATABASE_ANALYSIS.md`
- `docs/SYSTEM_AUDIT.md`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- Mọi truy vấn audit chạy read-only; 35/35 bảng có PK, 50/50 FK validated.
- `git diff --check`: đạt.

## 2026-10-23 — Xác minh PostgreSQL cho Backend

### Đã thực hiện

- Kết nối read-only thành công tới PostgreSQL 18.4, database `aicos_db`.
- Xác nhận database có 35 bảng trong schema `public`, chưa có schema `identity`.
- Xác nhận sáu bảng Identity đang trống; chưa chạy migration hay sửa dữ liệu.
- Không lưu password Database vào source Mobile hoặc Backend.
- Sửa tài liệu audit từ số đếm 31 chưa chính xác thành 35 bảng thực tế.

### File liên quan

- `docs/DATABASE_ANALYSIS.md`
- `docs/SYSTEM_AUDIT.md`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- `SELECT current_database(), current_user, version()`: kết nối đạt.
- Truy vấn metadata và row count: đạt, chỉ đọc.

## 2026-10-22 — Repository boundary cho Bàn và Dashboard

### Đã thực hiện

- Thêm contract `TableRepository` cho dữ liệu và mutation phiên bàn.
- Thêm contract `StaffOperationsRepository` cho dữ liệu vận hành Home/Sơ đồ bàn.
- Cho phép inject repository vào `HomeScreen`, `TableScreen` và
  `TableDetailController`; mặc định vẫn dùng demo singleton.
- Loại truy cập trực tiếp `DemoTableRepository` khỏi Home và chuyển lookup bàn
  qua facade vận hành.
- Chuyển `TableSummary` sang phụ thuộc abstraction, giữ nguyên UI/mock state.
- Chưa gọi API và không giả lập Backend, Bar hoặc thanh toán thành công.

### File liên quan

- `lib/repositories/table_repository.dart`
- `lib/repositories/staff_operations_repository.dart`
- `lib/repositories/demo_staff_operations_repository.dart`
- `lib/models/demo_table_repository.dart`
- `lib/screens/home_screen.dart`
- `lib/screens/table_screen.dart`
- `lib/controllers/table_detail_controller.dart`
- `lib/widgets/tables/table_summary.dart`
- `test/staff_operations_repository_test.dart`
- `test/table_detail_controller_test.dart`
- `docs/SHARED_OPERATIONS_DATA_IMPLEMENTATION.md`
- `docs/SOURCE_AUDIT_AND_ROADMAP.md`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- `dart format lib test`: đạt.
- `flutter analyze`: không có lỗi.
- Toàn bộ test suite: 64/64 đạt.

## 2026-10-22 — Router và auth guard tập trung

### Đã thực hiện

- Gom route chính và tên route vào `AppRouter`/`AppRoutes`.
- Chặn năm màn Staff khi chưa có mock session và chuyển về Login.
- Thêm fallback an toàn cho route không tồn tại.
- Bổ sung `hasActiveSession` trong session repository.
- Chỉnh test để mọi màn protected phải khởi tạo WAITER/CASHIER session rõ ràng.
- Không giả lập token storage, refresh token hoặc token expiration khi Backend
  Identity chưa có API.

### File liên quan

- `lib/navigation/app_router.dart`
- `lib/repositories/demo_session_repository.dart`
- `lib/main.dart`
- `test/widget_test.dart`
- `docs/LOGIN_IMPLEMENTATION.md`
- `docs/SOURCE_AUDIT_AND_ROADMAP.md`
- `docs/SYSTEM_AUDIT.md`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- `dart format lib test`: đạt.
- `flutter analyze`: không có lỗi.
- Widget test: 31/31 đạt.
- Toàn bộ test suite: 63/63 đạt.

## 2026-10-22 — Refactor clean code màn Chi tiết bàn

### Đã thực hiện

- Thêm `TableDetailController` để tập trung permission và mutation mock của bàn,
  order-change, bill/payment.
- Screen không còn gọi trực tiếp nhiều singleton repository cho từng thao tác.
- Tách AppBar/menu bàn và danh sách lượt gọi món thành widget riêng.
- Controller lắng nghe dữ liệu bàn/yêu cầu sửa-hủy và tự cập nhật screen.
- Giảm `table_detail_screen.dart` từ 740 xuống 556 dòng, giữ nguyên UI và rule.

### File liên quan

- `lib/controllers/table_detail_controller.dart`
- `lib/screens/table_detail_screen.dart`
- `lib/widgets/table_detail/table_detail_app_bar.dart`
- `lib/widgets/table_detail/table_orders_section.dart`
- `test/table_detail_controller_test.dart`
- `docs/TABLE_DETAIL_IMPLEMENTATION.md`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- `dart format lib test`: đạt.
- `flutter analyze`: không có lỗi.
- Test controller/UI liên quan: 32/32 đạt.
- Toàn bộ test suite: 63/63 đạt.

## 2026-10-22 — Refactor clean code màn Sơ đồ bàn

### Đã thực hiện

- Giữ `TableScreen` làm coordinator cho state, lọc dữ liệu và điều hướng.
- Tách header, summary, grid khu vực, khu vực mang về và empty state thành widget
  riêng trong `lib/widgets/tables/`.
- Giảm `table_screen.dart` từ 694 xuống 327 dòng.
- Không thay đổi UI, mock state, nghiệp vụ hoặc navigation hiện có.

### File liên quan

- `lib/screens/table_screen.dart`
- `lib/widgets/tables/table_screen_header.dart`
- `lib/widgets/tables/table_summary.dart`
- `lib/widgets/tables/table_area_section.dart`
- `lib/widgets/tables/table_empty_state.dart`
- `lib/widgets/tables/takeaway_sections.dart`
- `docs/TABLE_MANAGEMENT_IMPLEMENTATION.md`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- `dart format lib test`: đạt.
- `flutter analyze`: không có lỗi.
- `flutter test --no-pub`: 59/59 đạt.

## 2026-10-22 — Audit hệ thống và trạng thái vận hành bàn

### Đã thực hiện

- Audit Flutter Mobile, Backend microservices skeleton và `Database.sql` thực tế.
- Xác nhận Mobile Mock Only và Backend chưa có endpoint nghiệp vụ ngoài `_info`.
- Phân tích API gap, service ownership và độ phù hợp của schema SQL.
- Tách trạng thái vật lý của bàn khỏi trạng thái vận hành dẫn xuất.
- Thêm badge/filter Chờ Bar, Đang pha, Chờ phục vụ, Chờ thanh toán, Đã thanh toán và Có yêu cầu sửa/hủy.
- Giữ nguyên luồng bàn, order, bill và mang về; không sửa Backend/Database/Gradle.

### File liên quan

- `lib/models/table_model.dart`
- `lib/repositories/demo_staff_operations_repository.dart`
- `lib/screens/table_screen.dart`
- `lib/widgets/tables/table_card.dart`
- `lib/widgets/tables/table_filters.dart`
- `test/staff_operations_repository_test.dart`
- `test/widget_test.dart`
- `docs/SYSTEM_AUDIT.md`
- `docs/DATABASE_ANALYSIS.md`
- `docs/BACKEND_API_GAP.md`
- `docs/TABLE_OPERATIONAL_STATUS_IMPLEMENTATION.md`
- `docs/README.md`

### Kiểm tra

- `dart format lib test`: đạt.
- `flutter analyze`: không có lỗi.
- Test liên quan: 33/33 đạt.
- Toàn bộ test suite: 59/59 đạt.

## 2026-10-22 — Đồng bộ dữ liệu Home – Bàn – Đơn hàng

### Đã thực hiện

- Thêm facade repository cho dữ liệu vận hành Dashboard.
- Chuyển QR order và yêu cầu hỗ trợ khỏi state cục bộ của Home; giữ trạng thái
  tiếp nhận khi đổi màn hình.
- Tính metric Home, order Bar, món sẵn sàng, bill chờ và badge thông báo từ các
  repository dùng chung.
- Loại dữ liệu Bar hardcode theo vài bàn; danh sách được suy ra từ order thật.
- Giới hạn preview Bar còn 2 card và thêm danh sách `Xem tất cả` cuộn độc lập.
- Bổ sung `Chờ Bar`, `Đang pha chế` vào màn Đơn hàng để order mới tạo xuất hiện.
- Nối quick action tới bàn Trống, bàn Có khách, món Sẵn sàng và bill chờ thanh toán.
- Thêm test repository và widget test đồng bộ chéo màn hình.

### File liên quan

- `lib/models/home_dashboard_data.dart`
- `lib/repositories/demo_staff_operations_repository.dart`
- `lib/repositories/demo_serving_repository.dart`
- `lib/screens/home_screen.dart`
- `lib/screens/table_screen.dart`
- `lib/screens/orders_screen.dart`
- `lib/widgets/home/`
- `lib/widgets/serving/`
- `test/staff_operations_repository_test.dart`
- `test/widget_test.dart`
- `docs/SHARED_OPERATIONS_DATA_IMPLEMENTATION.md`
- `docs/HOME_DASHBOARD_IMPLEMENTATION.md`
- `docs/ORDER_TRACKING_SERVING_IMPLEMENTATION.md`
- `docs/SOURCE_AUDIT_AND_ROADMAP.md`
- `docs/README.md`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- Formatter: thành công.
- `flutter analyze`: không có lỗi.
- Unit test facade repository: 2/2 pass.
- Widget test: 28/28 pass.
- Toàn bộ test project: 56/56 pass.
- Không chạy máy ảo theo yêu cầu; người dùng kiểm tra ứng dụng trên máy thật.

## 2026-10-22 — Cá nhân và Ca làm việc

### Đã thực hiện

- Thêm route và màn Cá nhân, hoàn thiện destination cuối của Bottom Navigation.
- Hiển thị danh tính nhân viên, vai trò, chi nhánh và quyền từ session hiện tại.
- Mô hình hóa ca Sáng/Chiều/Tối; tính thời gian đã làm, còn lại và tiến độ theo
  thời gian thực thay vì hardcode số giờ.
- Thêm xác nhận đổi tài khoản/đăng xuất, xóa session local và quay về Đăng nhập.
- Nối icon Cá nhân và Thông báo trên Home tới màn hình thật.
- Sửa responsive màn Đăng nhập 360px được phát hiện từ luồng đăng xuất: tiêu đề,
  tùy chọn, nội dung nút và footer không còn overflow ngang.

### File liên quan

- `lib/main.dart`
- `lib/models/staff_session.dart`
- `lib/models/demo_credentials.dart`
- `lib/screens/login_screen.dart`
- `lib/screens/profile_screen.dart`
- `lib/screens/home_screen.dart`
- `lib/screens/table_screen.dart`
- `lib/screens/orders_screen.dart`
- `lib/screens/notifications_screen.dart`
- `lib/widgets/app_bottom_navigation.dart`
- `lib/widgets/home/home_header.dart`
- `lib/widgets/login/`
- `lib/widgets/profile/`
- `test/widget_test.dart`
- `docs/PROFILE_SHIFT_IMPLEMENTATION.md`
- `docs/README.md`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- Formatter: thành công.
- `flutter analyze`: không có lỗi.
- Widget test: 25/25 pass, gồm responsive Cá nhân và luồng đăng xuất.
- Toàn bộ test project: 51/51 pass, gồm unit test ca qua mốc ngày mới.
- Không chạy máy ảo theo yêu cầu; người dùng kiểm tra ứng dụng trên máy thật.

## 2026-10-22 — Khu vực Mang về trên Sơ đồ bàn

### Đã thực hiện

- Hiển thị `Mang về (nhận tại quầy)` ngay đầu Sơ đồ bàn như một khu vực riêng,
  không còn phụ thuộc vào việc cuộn tới chip lọc mới tìm thấy.
- Bổ sung hai card cùng lưới, kích thước và phong cách với card bàn: một card
  theo dõi danh sách/mã nhận món và một card tạo đơn mới.
- Card danh sách hiển thị số đơn đang hoạt động và số đơn Bar đã hoàn thành.
- Giữ nguyên chip lọc Mang về, danh sách chi tiết và toàn bộ luồng tạo đơn cũ.
- Dùng vùng nội dung co giãn để card không overflow khi font hiển thị thay đổi.

### File liên quan

- `lib/screens/table_screen.dart`
- `lib/widgets/tables/takeaway_area_card.dart`
- `test/widget_test.dart`
- `docs/TAKEAWAY_ORDER_IMPLEMENTATION.md`
- `docs/TABLE_MANAGEMENT_IMPLEMENTATION.md`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- `dart format lib test`: thành công.
- `flutter analyze`: không có lỗi.
- Widget test màn hình Sơ đồ bàn: 23/23 pass.
- Toàn bộ test project: 47/47 pass.
- Responsive card Mang về: pass tại 360px, 393px và 430px; không có overflow.
- Không chạy máy ảo theo yêu cầu; người dùng kiểm tra ứng dụng trên máy thật.

## 2026-10-22 — Tạo đơn mang về nhận tại quầy

### Đã thực hiện

- Bổ sung nút tạo đơn và FAB trong tab Mang về của Sơ đồ bàn.
- Dùng lại menu, tùy chỉnh món, giỏ hàng và xác nhận gửi Bar hiện có.
- Thêm chế độ Create Order không phụ thuộc bàn, số khách hoặc phiên bàn.
- Thu thập tên khách tùy chọn; không thu thập địa chỉ hay thông tin giao hàng.
- Sinh mock mã order `MV-*`, mã nhận `A*` và thêm đơn mới ngay vào danh sách.
- Lưu draft mang về riêng, không trộn draft của các bàn.
- Cập nhật yêu cầu API POST takeaway với `TAKEAWAY_COUNTER_PICKUP`.

### File liên quan

- `lib/models/takeaway_order.dart`
- `lib/repositories/demo_takeaway_order_repository.dart`
- `lib/screens/table_screen.dart`
- `lib/screens/create_order_screen.dart`
- `lib/widgets/create_order/`
- `test/takeaway_order_repository_test.dart`
- `test/widget_test.dart`
- `docs/TAKEAWAY_ORDER_IMPLEMENTATION.md`
- `docs/TABLE_MANAGEMENT_IMPLEMENTATION.md`
- `docs/BACKEND_API_REQUIREMENTS.md`
- `docs/SOURCE_AUDIT_AND_ROADMAP.md`
- `docs/README.md`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- Formatter: thành công.
- `flutter analyze`: không có lỗi.
- Toàn bộ test project: 44/44 pass, gồm unit test repository và widget test trọn
  luồng tạo đơn mang về nhận tại quầy.
- Không chạy máy ảo theo yêu cầu; người dùng kiểm tra ứng dụng trên máy thật.

## 2026-10-22 — Sửa và hủy order theo trạng thái Bar

### Đã thực hiện

- Thay thao tác pending dạng chuỗi bằng repository và model request có cấu trúc.
- Sửa số lượng/ghi chú, hủy món và hủy toàn order trực tiếp khi chưa gửi Bar.
- Tính lại số món, tổng order và tổng bàn sau direct mutation; giữ order hủy để audit.
- Sau khi gửi Bar chỉ tạo yêu cầu chờ Bar hoặc Bar/Quản lý duyệt, không tự thay đổi
  order hay bill.
- Khóa order đã thanh toán/đóng bill/đã hủy và chống gửi request trùng.
- Bổ sung bottom sheet chi tiết order cùng lịch sử người thao tác, thời gian và lý do.
- Sửa dropdown chọn món để không overflow ở màn hình Android nhỏ.

### File liên quan

- `lib/models/order_change_request.dart`
- `lib/models/table_model.dart`
- `lib/models/demo_table_repository.dart`
- `lib/repositories/demo_order_change_repository.dart`
- `lib/screens/table_detail_screen.dart`
- `lib/widgets/table_detail/order_*.dart`
- `test/order_change_repository_test.dart`
- `test/order_change_widget_test.dart`
- `test/widget_test.dart`
- `docs/ORDER_CHANGE_IMPLEMENTATION.md`
- `docs/SOURCE_AUDIT_AND_ROADMAP.md`
- `docs/README.md`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- Formatter: thành công.
- `flutter analyze`: không có lỗi.
- Toàn bộ test project: 42/42 pass, gồm responsive 360/393/430px cho chi tiết
  order và luồng request sửa món trên Chi tiết bàn.
- Không chạy máy ảo theo yêu cầu; người dùng kiểm tra ứng dụng trên máy thật.

## 2026-10-22 — Chuyển/Ghép bàn, Tách/Điều chỉnh bill

### Đã thực hiện

- Thay bốn menu placeholder ở Chi tiết bàn bằng UI và mock state có kiểm tra.
- Chuyển phiên khách sang bàn trống đủ chỗ, giữ order/bill và đưa bàn nguồn sang
  `Chờ dọn`.
- Ghép hai phiên bàn khi bàn đích đủ ghế, cộng khách và gộp danh sách order.
- Tách bill theo món/số lượng thành bản nháp, không tự thay đổi bill hiện tại.
- Gửi yêu cầu tăng/giảm tiền bill với lý do; giữ trạng thái chờ quản lý duyệt.
- Thêm lịch sử người thao tác, mã nhân viên, thời gian, nội dung và trạng thái.
- Bổ sung permission thao tác bàn cho role Thu ngân và unit test repository.
- Ghi rõ contract API Backend cho move/merge/split/adjust/audit history.
- Sửa danh sách notification demo thành mutable để `markRead/resetDemoData` không
  còn ném `Unsupported operation`; chuẩn hóa reset mock state giữa widget tests.

### File liên quan

- `lib/models/table_operation.dart`
- `lib/models/demo_table_repository.dart`
- `lib/models/staff_session.dart`
- `lib/repositories/demo_table_operations_repository.dart`
- `lib/repositories/demo_notification_repository.dart`
- `lib/screens/table_detail_screen.dart`
- `lib/widgets/table_detail/`
- `test/table_operations_repository_test.dart`
- `test/table_operations_widget_test.dart`
- `docs/TABLE_OPERATIONS_IMPLEMENTATION.md`
- `docs/BACKEND_API_REQUIREMENTS.md`
- `docs/SOURCE_AUDIT_AND_ROADMAP.md`
- `docs/README.md`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- `dart format`: thành công.
- `flutter analyze`: không có lỗi.
- 6/6 unit/widget test riêng của module pass: chuyển bàn, thiếu chỗ, ghép bàn, tách
  bill, điều chỉnh bill và responsive màn Chi tiết bàn ở 360/393/430px.
- Toàn bộ test project: 35/35 pass.
- Không chạy máy ảo theo yêu cầu; người dùng kiểm tra ứng dụng trên máy thật.

## 2026-10-22 — Lưu và khôi phục đơn nháp theo bàn

### Đã thực hiện

- Thêm `OrderDraftRepository` lưu giỏ và số khách riêng theo mã bàn.
- Tự động lưu draft khi thêm/sửa/xóa món, đổi số lượng hoặc số khách.
- Khôi phục draft khi mở lại màn Tạo đơn/Gọi thêm món và thông báo số món đã khôi phục.
- Cảnh báo khi rời màn với ba lựa chọn: ở lại, xóa nháp, lưu nháp và thoát.
- Xóa draft sau khi gửi order thành công; giữ draft khi submit thất bại.
- Khôi phục sequence ID cart để món mới không trùng ID với món trong draft.
- Thêm unit test kiểm tra draft tách biệt theo bàn và xóa khi giỏ rỗng.

### File liên quan

- `lib/models/order_draft.dart`
- `lib/repositories/order_draft_repository.dart`
- `lib/controllers/create_order_controller.dart`
- `lib/screens/create_order_screen.dart`
- `test/order_draft_repository_test.dart`
- `docs/ORDER_DRAFT_IMPLEMENTATION.md`
- `docs/SOURCE_AUDIT_AND_ROADMAP.md`
- `docs/README.md`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- `dart format`: thành công.
- `flutter analyze`: không có lỗi.
- Unit test draft đã được viết. Flutter test runner bị kẹt ở bước khởi tạo và chưa
  xuất test case/assertion nên tiến trình đã được dừng; không ghi nhận sai là test
  pass.

## 2026-10-22 — Trung tâm Thông báo

### Đã thực hiện

- Thay tab Thông báo placeholder bằng màn hình danh sách thật dùng mock state.
- Thêm badge chưa đọc trên Bottom Navigation và bộ lọc Tất cả/Chưa đọc/Ưu tiên.
- Cho phép đánh dấu từng thông báo hoặc toàn bộ là đã đọc.
- Phân loại yêu cầu thanh toán, món sẵn sàng, order QR và yêu cầu phục vụ bằng icon,
  màu ưu tiên và nội dung riêng.
- Deep-link thông báo đến Chi tiết bàn, màn Đơn hàng hoặc Home theo loại target.
- Thêm repository có reset demo, unit test read state và widget test mở màn/đọc tất cả.
- Bổ sung yêu cầu API phân trang, read state và target ID cho Backend.

### File liên quan

- `lib/models/staff_notification.dart`
- `lib/repositories/demo_notification_repository.dart`
- `lib/screens/notifications_screen.dart`
- `lib/widgets/notifications/`
- `lib/widgets/app_bottom_navigation.dart`
- `lib/screens/home_screen.dart`
- `lib/screens/table_screen.dart`
- `lib/screens/orders_screen.dart`
- `lib/main.dart`
- `test/notification_repository_test.dart`
- `test/widget_test.dart`
- `docs/NOTIFICATIONS_IMPLEMENTATION.md`
- `docs/BACKEND_API_REQUIREMENTS.md`
- `docs/SOURCE_AUDIT_AND_ROADMAP.md`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- `dart format`: thành công.
- `flutter analyze`: không có lỗi.
- Unit/widget test đã được bổ sung. Test đích bị kẹt ở bước khởi tạo Flutter test
  runner, chưa xuất test case/assertion nên tiến trình đã được dừng; không ghi nhận
  sai là test pass.

## 2026-10-21 — Hoàn thiện Bill và Thanh toán mock

### Đã thực hiện

- Thêm `DemoBillingRepository` kiểm soát transition in bill, yêu cầu thanh toán,
  xác nhận thanh toán, đóng bill và chống thao tác sai/trùng trạng thái.
- Phát hành/in bill cập nhật mock từ `Đang in` sang `In thành công`.
- Thêm sheet chọn Tiền mặt/QR: tiền mặt kiểm tra tiền khách đưa và tính tiền thừa;
  QR chỉ chuyển sang `Chờ xác nhận`, không tự coi giao dịch thành công.
- Thu ngân phải bấm `Xác nhận tiền đã vào` cho QR trước khi bill chuyển sang đã thanh
  toán; nhân viên phục vụ vẫn chỉ có quyền gửi yêu cầu.
- Bill đã thanh toán có thể đóng; khi toàn bộ order không còn dư nợ, kết thúc phiên
  chuyển bàn từ `Có khách` sang `Chờ dọn`.
- Thêm unit test cho QR pending, xác nhận trùng, in/đóng bill và điều kiện kết thúc
  phiên; cập nhật widget test thanh toán theo UI mới.

### File liên quan

- `lib/models/table_model.dart`
- `lib/models/demo_table_repository.dart`
- `lib/repositories/demo_billing_repository.dart`
- `lib/screens/table_detail_screen.dart`
- `lib/widgets/billing/payment_method_sheet.dart`
- `lib/widgets/table_detail/bill_payment_sheet.dart`
- `test/billing_repository_test.dart`
- `test/widget_test.dart`
- `docs/BILLING_PAYMENT_IMPLEMENTATION.md`
- `docs/README.md`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- `dart format`: thành công.
- `flutter analyze`: không có lỗi.
- Unit test Billing đã được viết nhưng Flutter test runner tiếp tục kẹt ở bước khởi
  tạo, chưa xuất test case/assertion; đã dừng tiến trình treo và không ghi nhận sai
  là test pass.

## 2026-10-21 — Giới hạn danh sách đông khách trên Home

### Đã thực hiện

- Giới hạn khối `Đơn QR mới` và `Cần xử lý ngay` còn tối đa 2 card xem trước.
- Khi tổng số lớn hơn 2, hiển thị `Xem tất cả (n)` và mở bottom sheet cao 82% màn
  hình với danh sách cuộn riêng.
- Giữ đầy đủ thao tác xem/tiếp nhận order QR và xử lý yêu cầu ngay trong danh sách
  đầy đủ; bottom sheet tự đóng trước khi chuyển luồng.
- Bổ sung dữ liệu mock 3 order QR và 3 yêu cầu hỗ trợ để kiểm tra trạng thái đông.

### File liên quan

- `lib/models/qr_order_request.dart`
- `lib/models/home_dashboard_data.dart`
- `lib/screens/home_screen.dart`
- `lib/widgets/home/dashboard_queue_sheet.dart`
- `lib/widgets/home/qr_orders_section.dart`
- `lib/widgets/home/support_requests_section.dart`
- `test/widget_test.dart`
- `docs/HOME_DASHBOARD_IMPLEMENTATION.md`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- `dart format`: thành công.
- `flutter analyze`: không có lỗi.
- Widget test Home đã được cập nhật để kiểm tra giới hạn 2 card và mở đủ 3 order
  QR. Test runner tiếp tục kẹt ở bước khởi tạo, chưa xuất test case/assertion nên
  tiến trình đã được dừng và không ghi nhận sai là test pass.

## 2026-10-21 — Sửa tràn pixel trên card Đơn QR

### Đã thực hiện

- Xác định hàng tổng tiền, `Xem đơn` và `Tiếp nhận` có nguy cơ tràn ngang trên máy
  360px hoặc khi người dùng tăng cỡ chữ hệ thống.
- Dùng `LayoutBuilder` với breakpoint theo chiều rộng thực tế của card: màn hẹp xếp
  tổng tiền phía trên và hai nút co giãn đều phía dưới; màn rộng giữ bố cục ngang.
- Dùng `FittedBox` cho nhãn trạng thái dài `Đã tiếp nhận` và cho giá trị timeline
  được co/wrap trong không gian còn lại.

### File liên quan

- `lib/widgets/home/qr_orders_section.dart`
- `lib/widgets/serving/serving_task_detail_sheet.dart`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- `dart format`: thành công.
- `flutter analyze`: không có lỗi.
- Bố cục dùng trực tiếp `constraints.maxWidth`, không tạo width âm hoặc truyền
  infinity cho các nút.

## 2026-10-21 — Hiển thị order do khách tạo qua QR trên Home

### Đã thực hiện

- Thêm khối `Đơn QR mới` nổi bật trên Home và nhãn nguồn `Khách order qua QR`.
- Card hiển thị bàn, mã order, thời gian gửi, số món, tóm tắt món và tổng tiền.
- Thêm bottom sheet xem đầy đủ món, tùy chọn và ghi chú của khách.
- Cho phép nhân viên tiếp nhận order bằng mock state; thao tác này không giả lập Bar
  đã duyệt, không phát hành bill và không xác nhận thanh toán.
- UI dùng `Wrap`, `Expanded` và nội dung cuộn để thích ứng màn hình Android nhỏ.

### File liên quan

- `lib/models/qr_order_request.dart`
- `lib/screens/home_screen.dart`
- `lib/widgets/home/qr_orders_section.dart`
- `lib/widgets/home/qr_order_detail_sheet.dart`
- `docs/HOME_DASHBOARD_IMPLEMENTATION.md`
- `docs/BACKEND_API_REQUIREMENTS.md`
- `test/widget_test.dart`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- Bổ sung widget test kiểm tra khối QR và mở bottom sheet chi tiết.
- `dart format`: thành công.
- `flutter analyze`: không có lỗi.
- Test đích bị kẹt khi khởi tạo Flutter test runner và chưa xuất test case hoặc
  assertion; đã dừng tiến trình treo và không ghi nhận sai là test đã pass.

## 2026-10-21 — Mở chi tiết đơn hàng ở chế độ theo dõi

### Đã thực hiện

- Sửa biểu tượng mắt/chế độ theo dõi vốn chỉ là nhãn tĩnh thành thao tác có thể bấm.
- Thêm nút `Xem chi tiết` cho Thu ngân và nút mắt trên mọi card phục vụ món.
- Thêm bottom sheet chỉ đọc hiển thị bàn, mã order, trạng thái, món, số lượng,
  tùy chọn, ghi chú và nhân viên nhận món.
- Bổ sung người tạo order, giờ gọi món/gửi Bar/Bar hoàn tất, giờ nhận/hoàn tất phục
  vụ cùng thông tin mã bill, trạng thái in và thanh toán.
- Mock repository lưu mốc nhận và hoàn tất phục vụ; order mới lấy người tạo từ
  phiên nhân viên đang đăng nhập.
- Giữ nguyên phân quyền: Thu ngân được xem nhưng không thể nhận món, trả nhiệm vụ
  hoặc xác nhận đã phục vụ.
- Cập nhật widget test theo thuật ngữ `phục vụ món` và bổ sung test mở chi tiết ở
  chế độ Thu ngân.

### File liên quan

- `lib/screens/orders_screen.dart`
- `lib/models/table_model.dart`
- `lib/models/serving_task.dart`
- `lib/models/demo_table_repository.dart`
- `lib/repositories/demo_serving_repository.dart`
- `lib/repositories/mock_order_repository.dart`
- `lib/widgets/serving/serving_task_card.dart`
- `lib/widgets/serving/serving_task_detail_sheet.dart`
- `test/widget_test.dart`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- `dart format`: thành công.
- `flutter analyze`: không có lỗi.
- Widget test mới đã được khai báo cho luồng Thu ngân mở chi tiết. Test runner bị
  kẹt ở bước khởi tạo và không xuất test case/assertion nên tiến trình đã được dừng;
  không ghi nhận sai là test đã pass.

## 2026-10-21 — Order Tracking và Phục vụ món tại bàn

### Đã thực hiện

- Thay trạng thái món dạng chuỗi bằng `OrderItemStatus` có state rõ ràng.
- Thêm `DemoServingRepository` dùng chung dữ liệu với bàn/order, kiểm tra
  `expectedStatus` và assignee trước khi mutation.
- Nối tab Đơn hàng đến màn Theo dõi & phục vụ món với filter Sẵn sàng phục vụ/Đang
  phục vụ/Đã phục vụ, empty state và UI responsive.
- Cho Waiter nhận nhiệm vụ, trả nhiệm vụ và xác nhận đã phục vụ; Cashier chỉ theo
  dõi theo permission.
- Đồng bộ card món sẵn sàng và metric Home từ repository; loại dữ liệu tĩnh bàn
  `N04` không tồn tại.
- Thêm reset demo data để test/workflow không phụ thuộc trạng thái phiên trước.
- Chuẩn hóa toàn bộ tên code và API từ `delivery` sang `serving`, tránh hiểu nhầm
  thành tính năng giao hàng.
- Xác định đơn mang về là khách nhận tại quầy; không triển khai địa chỉ giao hàng,
  phí giao hàng, tài xế hoặc trạng thái vận chuyển.

### File liên quan

- `lib/models/table_model.dart`
- `lib/models/serving_task.dart`
- `lib/models/demo_table_repository.dart`
- `lib/models/home_dashboard_data.dart`
- `lib/repositories/demo_serving_repository.dart`
- `lib/repositories/mock_order_repository.dart`
- `lib/screens/orders_screen.dart`
- `lib/screens/home_screen.dart`
- `lib/screens/table_screen.dart`
- `lib/widgets/serving/`
- `lib/widgets/home/operations_section.dart`
- `lib/widgets/table_detail/order_round_card.dart`
- `test/widget_test.dart`
- `test/serving_repository_test.dart`
- `docs/ORDER_TRACKING_SERVING_IMPLEMENTATION.md`
- `docs/SOURCE_AUDIT_AND_ROADMAP.md`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- `dart format`: thành công.
- `flutter analyze`: không có lỗi.
- Widget test nhận và phục vụ món: pass.
- `flutter test --no-pub`: 21/21 test pass, gồm kiểm tra chống hai nhân viên nhận
  cùng một serving task.
- Sau bước chuẩn hóa thuật ngữ, `flutter analyze` tiếp tục sạch. Lệnh test toàn bộ
  và test riêng `serving_repository_test.dart` bị kẹt ở lúc khởi tạo Dart test
  runner, không xuất test case hoặc assertion; đã dừng tiến trình treo và không ghi
  nhận sai là một lần test pass mới.

## 2026-10-21 — Nền tảng phân quyền Staff / Thu ngân

### Đã thực hiện

- Chuyển nhận diện hiện hành sang `AICOS Staff` dùng chung cho hai role `WAITER`
  và `CASHIER`.
- Thêm model session/permission và repository lưu phiên đăng nhập mock, không gắn
  kiểm tra quyền trực tiếp vào widget.
- Bổ sung tài khoản demo `NV2048 / 123456` cho Nhân viên phục vụ; giữ
  `NV1024 / 123456` cho Thu ngân.
- Cá nhân hóa tiêu đề, quick action và lưu ý ca trên Home theo role.
- Dùng chung sheet bill/thanh toán: Waiter chỉ gửi yêu cầu thanh toán; Cashier mới
  thấy phát hành/in bill, xác nhận thanh toán và đóng bill.
- Giữ nguyên nguyên tắc mock pending, không tự giả lập thanh toán hoặc in bill
  thành công khi chưa có Backend.

### File liên quan

- `lib/main.dart`
- `lib/models/demo_credentials.dart`
- `lib/models/staff_session.dart`
- `lib/repositories/demo_session_repository.dart`
- `lib/screens/login_screen.dart`
- `lib/screens/home_screen.dart`
- `lib/screens/table_detail_screen.dart`
- `lib/widgets/home/home_header.dart`
- `lib/widgets/home/quick_actions_section.dart`
- `lib/widgets/login/login_brand_header.dart`
- `lib/widgets/login/login_form_card.dart`
- `lib/widgets/table_detail/bill_payment_sheet.dart`
- `lib/widgets/table_detail/table_detail_action_bar.dart`
- `lib/widgets/table_detail/table_total_card.dart`
- `test/widget_test.dart`
- `docs/ROLE_PERMISSION_IMPLEMENTATION.md`
- `docs/SOURCE_AUDIT_AND_ROADMAP.md`
- `docs/BACKEND_API_REQUIREMENTS.md`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- `dart format`: thành công.
- `flutter analyze`: không có lỗi.
- `flutter test --no-pub`: 19/19 test pass, gồm regression xác nhận Waiter không
  nhìn thấy thao tác tài chính của Cashier.

## 2026-10-21 — Audit source và lập lộ trình Staff Mobile

### Đã thực hiện

- Đọc cấu trúc Flutter hiện tại, các screen, model, controller, repository, widget,
  navigation, mock state và test.
- Đối chiếu 9 module trong yêu cầu mới; lập bảng phần đã có, còn thiếu, vấn đề
  UI/UX/nghiệp vụ và hướng xử lý.
- Phân loại roadmap P0/P1/P2, đề xuất file cần sửa/tạo nhưng chưa thay đổi code
  nghiệp vụ theo yêu cầu phải chờ xác nhận.
- Ghi nhận xung đột phạm vi cần chốt: prompt mô tả `AICOS Staff` cho Waiter và hỗ
  trợ Thu ngân, trong khi source hiện nhận diện toàn app là `AICOS Cashier`.

### File liên quan

- `docs/SOURCE_AUDIT_AND_ROADMAP.md`
- `docs/README.md`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- `flutter analyze`: không có lỗi.
- `flutter test --no-pub`: 18/18 test pass.
- Không thay đổi source Flutter, Gradle, commit hoặc push.

## 2026-10-15 — Chuyển toàn bộ ứng dụng sang vai trò Thu ngân

### Đã thực hiện

- Đổi nhận diện runtime và các màn Đăng nhập/Home từ `AICOS Staff` sang
  `AICOS Cashier`; cập nhật nội dung ca làm việc và nhóm chức năng đúng vai trò
  Thu ngân.
- Đổi Quick Action theo dõi món đã xong thành `Bill chờ thanh toán` và giữ các
  thao tác bàn/tạo đơn hiện có.
- Thêm bottom sheet `Bill & thanh toán` tại Chi tiết bàn, phân tách từng lượt
  order/bill và hiển thị thao tác phát hành/in bill, in lại, xác nhận thanh toán
  theo phương thức, đóng bill theo trạng thái.
- Mọi thao tác tài chính hiện chỉ tạo mock pending; không tự đổi trạng thái máy
  in, thanh toán hoặc đóng bill khi chưa có phản hồi Backend.
- Không cho kết thúc phiên bàn khi còn bill chưa thanh toán; vẫn giữ quy tắc Bar
  và luồng xin duyệt sửa/hủy món độc lập với quyền Thu ngân.
- Cập nhật dữ liệu demo S02 với bill nháp `#BL-885` chưa phát hành và cập nhật
  contract BE sang role `CASHIER`, quyền bill/payment, idempotency, response mẫu,
  lỗi nghiệp vụ và thứ tự API có thể triển khai.

### File liên quan

- `lib/main.dart`
- `lib/models/demo_table_repository.dart`
- `lib/screens/home_screen.dart`
- `lib/screens/table_detail_screen.dart`
- `lib/widgets/home/`
- `lib/widgets/login/`
- `lib/widgets/table_detail/cashier_bill_sheet.dart`
- `lib/widgets/table_detail/table_detail_action_bar.dart`
- `lib/widgets/table_detail/table_total_card.dart`
- `test/widget_test.dart`
- `docs/BACKEND_API_REQUIREMENTS.md`
- `docs/LOGIN_IMPLEMENTATION.md`
- `docs/HOME_DASHBOARD_IMPLEMENTATION.md`
- `docs/TABLE_MANAGEMENT_IMPLEMENTATION.md`
- `docs/TABLE_DETAIL_IMPLEMENTATION.md`
- `docs/CREATE_ORDER_IMPLEMENTATION.md`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- `dart format`: thành công.
- `flutter analyze`: không có lỗi.
- Widget test luồng Thu ngân tại Chi tiết bàn S02: pass.
- `flutter test --no-pub`: 18/18 tests pass.

## 2026-10-15 — Menu nghiệp vụ tại Chi tiết bàn

### Đã thực hiện

- Thêm menu ba chấm AppBar: Chuyển bàn, Ghép bàn, Tách bill, Điều chỉnh bill và
  Kết thúc phiên phục vụ.
- Thêm menu riêng cho từng lượt order: Xem chi tiết, Sửa/Yêu cầu sửa món,
  Hủy/Yêu cầu hủy món và Hủy order.
- Thêm policy `OrderChangeMode` phân biệt order chưa gửi Bar, đã gửi, đang pha,
  hoàn thành và đã thanh toán; khóa hoặc đổi sang luồng yêu cầu phù hợp.
- Giữ `Gọi thêm món` là CTA chính; chuyển Chuyển bàn lên menu để tránh trùng.
- Thêm dialog xác nhận cho thao tác hủy/kết thúc phiên và banner mock state cho
  yêu cầu đang chờ; không tự giả lập Bar/quản lý duyệt hoặc thanh toán thành công.
- Ẩn menu nghiệp vụ và thanh Gọi thêm món ở bàn Trống/Chờ dọn.
- Sửa popup menu responsive để không overflow tại viewport 360px.
- Cập nhật tài liệu BE với endpoint thao tác phiên bàn, bill và change request
  cho order.

### File liên quan

- `lib/models/table_model.dart`
- `lib/screens/table_detail_screen.dart`
- `lib/widgets/table_detail/order_round_card.dart`
- `lib/widgets/table_detail/table_detail_action_bar.dart`
- `test/widget_test.dart`
- `docs/TABLE_DETAIL_IMPLEMENTATION.md`
- `docs/BACKEND_API_REQUIREMENTS.md`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- `dart format`: thành công.
- `flutter analyze`: không có lỗi.
- Regression test menu/policy Chi tiết bàn ở viewport 360px: pass.
- `flutter test --no-pub`: 18/18 tests pass.

## 2026-10-15 — Bổ sung khu vực đơn Mang về

### Đã thực hiện

- Thêm chip `Mang về` riêng trên Sơ đồ bàn; không cộng đơn mang về vào 30 bàn
  vật lý và không áp dụng trạng thái Trống/Có khách/Chờ dọn.
- Thêm ba đơn demo `MV-*` với khách hàng, mã nhận, thời gian, danh sách món,
  tổng tiền và trạng thái Chờ Bar/Đang pha/Sẵn sàng.
- Hỗ trợ tìm kiếm đơn mang về theo mã order, mã nhận hoặc tên khách.
- Thêm card responsive và bottom sheet xem chi tiết đơn mang về.
- Sửa layout hàng tổng tiền/CTA và footer sheet để không overflow ở 360px.
- Bổ sung contract `GET /api/v1/orders/takeaway` cho Backend.

### File liên quan

- `lib/models/takeaway_order.dart`
- `lib/screens/table_screen.dart`
- `lib/widgets/tables/table_filters.dart`
- `lib/widgets/tables/takeaway_order_card.dart`
- `lib/widgets/tables/takeaway_order_detail_sheet.dart`
- `test/widget_test.dart`
- `docs/TABLE_MANAGEMENT_IMPLEMENTATION.md`
- `docs/BACKEND_API_REQUIREMENTS.md`
- `docs/IMPLEMENTATION_LOG.md`

### Kiểm tra

- `dart format`: thành công.
- `flutter analyze`: không có lỗi.
- Regression test Mang về ở viewport 360px: pass 1/1, không còn RenderFlex
  overflow và mở được bottom sheet chi tiết.
- `flutter test --no-pub`: 16/16 tests pass.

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
