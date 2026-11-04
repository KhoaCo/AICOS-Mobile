# Đồng bộ Staff Mobile với Backend main

**Cập nhật 2026-11-04:** Cash v1 đã nối và triển khai; xem
[CASH_PAYMENT_MAIN_INTEGRATION.md](CASH_PAYMENT_MAIN_INTEGRATION.md): 139 Flutter tests,
448 Backend tests và 11 PostgreSQL tests PASS riêng. Chưa chứng nhận E2E đa service.
Các mốc audit/deployment bên dưới giữ lịch sử; bảng chức năng được cập nhật cho Cash/close.

Ngày: 2026-11-03. Trạng thái: **đã có code tích hợp một phần; chưa PASS E2E**.
Mobile và Backend nằm ở hai repository riêng. Backend mới nằm trong `AICOS-BE`;
`Main*Repository` trong Mobile chỉ là HTTP adapter, không chứa server/EF/SQL.

## Rà soát API theo chức năng mới nhất

Xem [MAIN_API_FUNCTION_REVIEW.md](MAIN_API_FUNCTION_REVIEW.md) và mục mới nhất của
IMPLEMENTATION_LOG.md: đã bổ sung delivery metadata, refresh trạng thái bàn, ghi chú
pha chế và thông tin thu ngân của payment; chặn thanh toán order NoShow/Unfulfillable.
Thêm GET Payments orders/{id}/settlement chỉ đọc, có AdvisoryOnly=true; Mobile
fallback với Backend cũ và giữ chi tiết đơn khi đối soát lỗi. Source mới chưa deploy
container trong lượt này. Flutter full 95 PASS, Backend HTTP full 446 PASS,
không FAIL/SKIP; analyzer 0 issues. Chưa PASS E2E PostgreSQL hoặc thu tiền thật.

## Cập nhật chạy thử trên thiết bị thật

Sau khi chủ dự án bật stack, Docker/Gateway và các service liên quan đã hoạt động.
Gateway live/Identity metadata 200, các readiness 200, runtime Ordering có capability
contract mới. Đã build/cài/mở Mobile API mode trên CPH2333 (506e58f8) bằng USB reverse
8081. Màn hình login hiển thị bình thường; giữ nguyên container Backend đang chạy.
Kiểm tra READ ONLY cho thấy Identity có 0 users; chưa có tài khoản main để login.
Chưa tạo dữ liệu hoặc kiểm thử E2E; báo cáo Engine UNREACHABLE phía dưới là mốc kiểm
tra trước khi stack được bật. Xem nhật ký cập nhật mới nhất trong IMPLEMENTATION_LOG.md.

## Phạm vi UI và kiểm kê luồng

Đã đối chiếu screens, controllers, models, các Demo repositories và widget tương tác
với API/DTO/handler/role trong source main. Giữ theme, font, màu AICOS, card bàn,
header, bottom navigation, danh mục, tùy chỉnh, giỏ hàng, xác nhận và Chi tiết bàn.
Chi tiết bàn main là wrapper cấu hình **TableDetailScreen hiện có**, không thay
bằng một bản thiết kế khác. Mặc định vẫn chạy Demo Mode.

| Màn hình/chức năng | Contract Backend | Kết quả hiện tại |
| --- | --- | --- |
| Login, me, refresh/logout | Identity auth | Adapter + form đã nối; hỗ trợ Cashier/Barista/BranchManager/BrandAdmin có tenant/branch phù hợp |
| Chi nhánh | Identity GET branches/{id}, branches/active | Lấy branch của nhân viên; BrandAdmin chọn từ danh sách Backend, không nhập branch tùy ý |
| Home | Table floor-plan + Ordering QR sessions | Có tổng bàn/phiên mở và preview tối đa 5 yêu cầu tính bill, điều hướng; chưa có toàn bộ dashboard aggregate |
| Sơ đồ bàn | GET tables/floor-plan + orders/qr/sessions | Khu vực theo ID/tên thật, tìm mã bàn, lọc trạng thái; phiên mở làm bàn hiển thị Có khách dù projection Table còn Available |
| Ngừng phục vụ | Table OutOfService | Không coi là Chờ dọn; không cho tạo đơn. Màu card được tái sử dụng, badge theo trạng thái thật |
| Dọn bàn | Main chưa có Cleaning tương đương demo | Chưa nối. Không gọi Available thay cho xác nhận dọn xong |
| Mang về trên sơ đồ bàn | Orders type=Takeaway | Giữ card Mang về như một khu vực; mở danh sách hoặc form tạo đơn tại quầy |
| Menu | GET menu/branches/{branchId}/menu (Staff) | Có cả món tạm hết, giá theo branch, category ID/name động; không suy đoán category qua tên tiếng Việt |
| Tùy chỉnh món | OptionGroups/options | Giữ sheet tùy chỉnh, render nhóm thật; min/max/single/default/dependency theo option ID; không tự thêm đường/đá demo |
| Giỏ hàng/đơn nháp | Cục bộ, sau đó POST Orders | Giá là tạm tính. Nháp main tách theo user/branch/table, không đọc nháp demo; chưa lưu lâu dài hoặc đồng bộ thiết bị |
| Tạo đơn tại bàn | POST orders, tableQrToken + Idempotency-Key | Backend xác minh Table qua HTTP contract, tạo/tham gia phiên; nhiều lượt POS và QR dùng chung session |
| Tạo đơn mang về | POST orders, Type=Takeaway | Không dùng Customer pickup API, không có giao hàng. Tên nhận hàng lưu dưới ghi chú rõ nghĩa, không tạo Customer giả |
| Chi tiết bàn | GET sessions + session bill | Dùng UI cũ. Chỉ gom lượt của phiên mở; tổng/due do Backend tính, loại lượt đã hủy khỏi tổng; không gom mọi đơn cũ theo mã bàn |
| Xem order | GET orders/{id}, GET orders với limit/offset/tableId/type | Mở chi tiết được, phân trang 30 dòng; xem món/options, thời gian, trạng thái đơn/thanh toán tách riêng |
| Ai tạo order | cashierId/customerId | Hiển thị ID thật, không thay tên demo. Tên cashier chưa có trong DTO; không mở API Management để Cashier đọc user directory |
| Bar | GET kitchen/queue; PUT ticket status | Cashier xem; Barista/Manager bắt đầu pha và đánh dấu pha xong, có xác nhận và reload Backend |
| Serving | POST orders/{id}/deliver | Counter xác nhận đã giao **cả order**, không tự đánh dấu đã thanh toán. Chưa có claim/release theo từng món giống demo |
| Bill/payment | GET payments/transactions?orderId=... | Chỉ đọc danh sách giao dịch. Không gọi GET transaction detail có side effect expire để smoke |
| Cash mutations | GET staff/capabilities; POST transactions/cash + Idempotency-Key | Đã nối: preflight, nhập tiền/tiền thừa/xác nhận thực nhận; BE chống cash trùng; retry giữ key. 11 test PostgreSQL thật PASS; runtime mới đã deploy, chưa thu tiền trên đơn vận hành |
| QR mutations | Main hiện có provider API mô phỏng | Chưa mở; chưa có provider/evidence confirmation thực tế tương đương yêu cầu |
| In bill | Receipt GET ghi print counters | Chưa nối. Không gọi tự động, không báo In thành công khi chưa có máy in |
| Kết thúc phiên | Ordering close + idle worker | Mobile đã bật explicit close khi due=0 cho Counter, có xác nhận và fresh session/bill; server kiểm tra cuối. Chưa chứng nhận race đóng phiên/gọi thêm món hoặc distributed settlement |
| Chuyển/ghép bàn, tách/điều chỉnh bill | Thiếu contract tương đương trọn luồng | Chưa nối vào main. Demo giữ nguyên; không thay thao tác này bằng Table CRUD/refund khác nghĩa |
| Sửa/hủy món, duyệt yêu cầu | Khác Order cancel/refund hiện có | Chưa nối. Không dùng một nút hủy trực tiếp cho mọi trạng thái Bar |
| Thông báo | GET staff notifications | Đọc tối đa 30 thông báo mới nhất; chưa mark read/read-all, paging tiếp hoặc badge tổng unread |
| Cá nhân/ca/quyền | Identity me; Workforce riêng | Đọc Identity thật; không chế ca hoặc đổi role JWT thành quyền demo. Ca Workforce chưa nối |
| QR mới, hỗ trợ, lịch sử phục vụ | Chưa đủ aggregate/claim contract | Chưa đồng bộ toàn bộ dashboard như Demo. Không đưa thông báo/nhân viên/đơn mẫu vào phiên thật |

## Thay đổi Backend cần triển khai cùng Mobile

Sửa Ordering và Payments trong repository Backend, không đổi schema/migration/config DB:

- GET `/api/v1/payments/orders/{orderId}/settlement` mới: Staff, snapshot đối chiếu
  chỉ đọc, AdvisoryOnly=true; không phải permit đóng bàn. Mobile hỗ trợ 404 runtime cũ.
- OrderSummary thêm DeliveredAtUtc; QrBillOrder thêm actor IDs/ReadyAtUtc/DeliveredAtUtc;
  PaymentResponse thêm CreatedByUserId/CashierUserId. Field optional, không đổi URL/request cũ.
- Cash/online payable guard chặn thêm NoShow/Unfulfillable, giữ 422 payment.order_cancelled.

- GET `/api/v1/orders/staff/capabilities` (Staff). Mobile kiểm tra trước create và
  các bộ lọc mới; bản runtime cũ thiếu contract thì chặn thay vì gửi body bị bỏ qua.
- GET Orders thêm `tableId` và `type`, áp dụng trước paging và giữ tenant/branch scope.
- OrderSummary thêm `cashierId`, `tableId`; CreateOrderRequest thêm optional `tableQrToken`.
- POS xác minh token bàn bằng Table HTTP client hiện có, đối chiếu tenant/branch/table/code
  và CanOrder; ghi session/order trong Ordering, không đọc bảng Table service trực tiếp.
- Idempotency-Key tối đa 80 ký tự, lưu bằng cột IdempotencyKey có sẵn. Cùng user/tenant/key
  được PostgreSQL advisory transaction lock, replay đối chiếu payload; khác payload trả 409.
  Hai POS request khác key mở cùng bàn dùng thêm lock theo table; unique open-session index
  hiện có tiếp tục bảo vệ đối với QR scan.
- Close và idle expiry không được bỏ lại round chưa trả tiền. Close chỉ Counter roles.

Đây là code chưa triển khai lên container. Feature guard không thay thế yêu cầu
cập nhật toàn bộ replica Ordering trước khi cho Mobile ghi; tránh trộn old/new replica.

## Cấu trúc code sau khi tách

- `lib/controllers/main_staff_controller.dart`: state tải dữ liệu/phân trang, branch,
  loại bỏ response muộn khi đổi tab/branch.
- `lib/controllers/main_option_selection.dart`: cardinality/default/dependency option.
- `lib/controllers/order_request_identity.dart`: key theo payload không đổi, phục hồi
  từ nháp RAM; screen không tự chứa logic JSON fingerprint.
- `lib/repositories/main_identity_repository.dart`, `main_operations_repository.dart`,
  `main_product_catalog_repository.dart`, `main_table_detail_repository.dart`: API paths,
  DTO mapping, request body và kiểm tra quyền trước hành động. Không code server trong Mobile.
- `lib/models/main_identity.dart`, `main_operations.dart`: contract main tách khỏi demo.
- `lib/widgets/serving/main_order_detail_view.dart`, `main_order_information_card.dart`,
  `lib/widgets/billing/main_payment_history.dart`: tách UI chi tiết đơn khỏi screen.
- `lib/widgets/notifications/main_notifications_view.dart`: tái sử dụng StaffNotificationCard.
- `lib/widgets/tables/main_table_map_view.dart`, `lib/widgets/home/main_home_view.dart`,
  `lib/widgets/serving/main_orders_view.dart`: các phần UI main phối hợp widget sẵn có.
- `lib/widgets/create_order/main_product_options_sheet.dart`: tùy chỉnh nhóm option thật;
  ProductCustomizationSheet demo giữ nguyên nhánh cũ.
- `MainTableDetailScreen` chỉ là adapter/wrapper cho `TableDetailScreen` cũ.
  `MainOrderDetailScreen` chỉ quản lý tải/refresh/xác nhận giao và phối hợp widget.
- Điều chỉnh widget sẵn có: areaName thật, giá/options thật trong giỏ và confirmation,
  action disabled/label thật, tổng/due từ Backend; giữ mặc định cũ cho Demo Mode.
- Cả nháp và request metadata đều trong RAM; không lưu mật khẩu, JWT hoặc dữ liệu nhạy cảm vào Git.

## Quy tắc trạng thái và an toàn

- Order, Kitchen, payment transaction, payment projection và máy in là các trạng thái riêng.
- Bar xong không đồng nghĩa đã nhận tiền; ghi order thành công không chứng minh Redis/Kitchen
  đã nhận event. Dialog main chỉ xác nhận Backend đã lưu order.
- Main không hỗ trợ Waiter theo tên role demo; Barista và Cashier có quyền khác nhau.
- Lỗi 401 hết phiên; lỗi 403 nghiệp vụ không tự biến thành demo hoặc tự nâng quyền.
- Nếu GET me đổi role/tenant/branch so với token đã cấp, cần đăng nhập lại; không tái sử dụng
  JWT cũ như thể claims đã cập nhật. Token chỉ giữ trong RAM.
- Dữ liệu trống hiển thị empty. Lỗi network/format/403 hiển thị lỗi; không thêm fallback data.
- Client không tự retry bất kỳ request nào. Retry create giữ request key trong dialog và
  trong nháp RAM theo user/branch/table, kể cả đóng/mở lại form nếu payload không đổi.
  Nháp/request key chưa có secure persistence: nếu app bị đóng sau khi server lưu nhưng chưa
  nhận response, phải kiểm tra danh sách đơn trước khi tạo lại. Không hứa exactly-once qua app restart.
- Có thể còn legacy counter order không gắn session do client cũ; không tự backfill vào phiên mới.
- Số khách chưa có field main tương đương demo; form ghi thông tin số khách vào note, không giả
  thành số khách của cả session. Tên nhận hàng cũng là note, không phải customer identity.

## Kiểm thử và bằng chứng

- Các kết quả cuối cùng: xem `IMPLEMENTATION_LOG.md`.
- Formatter và analyze PASS (0 issues); full Mobile suite **95/95 PASS**,
  Backend HTTP regression **446/446 PASS**, không test bị skip. Các mốc 88/170 là
  kết quả lần tích hợp trước, đã được thay bằng lượt kiểm tra mới này.
- Mobile: HTTP MockClient, DTO fixture/token chuỗi; widget flow bàn → Chi tiết bàn cũ →
  menu → option dependency → giỏ hàng; responsive 360/393/430px; Demo regression tests.
- Backend: WebApplicationFactory HTTP + EF InMemory + fake Menu/Table/Identity/Redis,
  token tự ký test; không phải PostgreSQL/Redis integration.
- Kiểm tra runtime read-only: Gateway 127.0.0.1:8081 UNREACHABLE; Docker Linux Engine
  không có named pipe `dockerDesktopLinuxEngine`. Xác minh lại ngoài sandbox cũng không kết nối.
  Không tự bật Docker, khởi động/recreate stack hoặc truy cập DB Windows.
- Chưa chạy E2E điện thoại/emulator → Gateway → các service → PostgreSQL/Redis.
  Chưa chạy PostgreSQL advisory-lock/concurrent cash/webhook hoặc service-to-service với JWT thật.

## Cách chạy và điều kiện trước E2E

Từ 2026-11-04, API main bật mặc định, URL local là `http://127.0.0.1:8081`:

```powershell
adb -s <DEVICE_ID> reverse tcp:8081 tcp:8081
flutter run -d <DEVICE_ID>
```

Demo dùng `flutter run --dart-define=AICOS_MAIN_API=false`. Đổi Gateway bằng
`--dart-define=AICOS_MAIN_BASE_URL=https://<gateway>`.
Gateway phải đang chạy. Không truyền mật khẩu DB/JWT signing key bằng dart-define.
Dùng tài khoản Backend thật; tài khoản demo NV1024 không phải tài khoản PostgreSQL/Identity.

Các bước còn cần thống nhất/phê duyệt:

1. Bật Docker và xác minh stack main, bảo đảm MigrateOnStartup=false trước triển khai runtime.
2. Build/deploy riêng bản Ordering mới sau khi review diff. Chưa thực thi trong lượt này.
3. Chuẩn bị môi trường E2E PostgreSQL/Redis riêng và phê duyệt schema/fixtures test trước
   mọi DDL/seed; không dùng aicos_db hoặc PostgreSQL test cũ trên Windows làm nơi chạy mutation tests.
4. Xác minh/tạo account Cashier/Barista, tenant/branch và menu/table test trong môi trường được duyệt.
   Không gửi mật khẩu qua chat. Chưa tạo trong lượt này.
5. Chạy real PostgreSQL idempotency/session concurrency, phục hồi event, thanh toán đồng thời
   cash/QR/webhook, rồi mới hoàn thiện/bật payment mutations và close trên Mobile.

Không migration, thay đổi DB, credentials/ACL, commit hoặc push trong lượt này.
