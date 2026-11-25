# R0 — Baseline/readiness và phạm vi R1 (nối chi nhánh + menu thật, browse-only)

Ngày: 25/11/2026. Kế hoạch gốc: [CLAUDE_GUEST_CUSTOMER_BACKEND_SYNC_PLAN.md](CLAUDE_GUEST_CUSTOMER_BACKEND_SYNC_PLAN.md) (kèm cập nhật mapping 25/11).
**Trạng thái:** R0 = DONE (chỉ đọc). R1 = **đã code sau khi Gate A được duyệt** (xem `IMPLEMENTATION_LOG.md`; quyết định mặc định: ẩn "Món nổi bật", không bật Docker, giữ tenantCode mặc định). Lượt này không sửa Dart/BE/Docker/DB, không gọi API ghi, không commit/push.

## 1. Baseline Mobile (chạy lại hôm nay, trên `main`)

| Mục | Kết quả |
| --- | --- |
| Git | `main` = `origin/main` = `43eda42` (gồm code `88146d0`). Cây làm việc còn ~68 mục: WIP payOS/K80/T5/chuyển khoản của người khác + hai tài liệu kế hoạch/mapping cập nhật chưa commit. Phần Guest/Customer **sạch** (không file nào lệch HEAD) |
| `flutter analyze` | **0 issue** |
| `flutter test --dart-define=AICOS_MAIN_API=false` | **1056 PASS / 10 SKIP / 0 FAIL** |
| `flutter test test/customer/customer_main_mode_test.dart --dart-define=AICOS_MAIN_API=true` | **3 PASS** (Main không tạo repo/driver Demo) |
| Runtime Gateway/Docker | **NOT RUN**: Docker Desktop không chạy (`dockerDesktopLinuxEngine` không có), `127.0.0.1:8081` không phản hồi. Tôi **không** khởi động Docker/stack vì ngoài phạm vi; mọi xác nhận API dưới đây là **source audit**, chưa phải HTTP PASS |

## 2. Nguồn Backend đã xác minh

| Nguồn | Bằng chứng | Kết luận |
| --- | --- | --- |
| GitHub `main` | `git ls-remote origin main` → `514ef53212191b67faf1e08094f57ac6117ae5af` | Baseline contract |
| Worktree `aicos-payment-main-integration-20261119` | HEAD `514ef53` (= main), nhánh `be/line-cancel-20261124`, 31 file WIP | Chỉ dùng file **trùng HEAD**: `BranchEndpoints.cs`, `BranchContracts.cs`, `PublicMenuEndpoints.cs`, `MenuViews.cs`, `Gateway/appsettings.json` đều **không khác HEAD** (đã kiểm `git diff HEAD`) |
| `D:\ki9\sep490\Sep490\AICOS-BE` | `be/cashier-dashboard-migration-review` @ `98c2783` | **Không** dùng làm baseline (mapping G9 cũ dựa vào đây) |

Gateway (`appsettings.json`, cùng HEAD): route `/api/v1/identity/**` → identity, `/api/v1/menu/**` → menu; rate limit mặc định 600/phút (QR 120/phút).

## 3. Inventory contract cho R1

### 3.1 Chi nhánh — `GET /api/v1/identity/branches/active?tenantCode=<code>` (anonymous)

- Không có `tenantCode` và không đăng nhập → lỗi validation 4xx ("tenantCode ... is required"; mã HTTP cụ thể chưa kiểm runtime). Trả `[]` nếu thương hiệu không Active/không có chi nhánh Active.
- `BranchResponse`: `id` (Guid), `name`, `address?`, `phone?`, `openingTime?`/`closingTime?` (`TimeOnly`, dạng `HH:mm[:ss]`), `status`, `createdAtUtc`, `updatedAtUtc?`.
- **Khác Demo:** Demo có `address/hours/phone` luôn có giá trị. Main có thể null → UI hiện "Chưa cập nhật", **không tự đặt hotline/giờ mở cửa** (`1900 8888` hiện là hằng trong sheet Hỗ trợ — cần bỏ khỏi Main).
- Tái sử dụng: `MainIdentityRepository.branches(tenantCode)` + `MainBranch` hiện chỉ lấy `id/name` và đi qua repo mang credentials Staff → **không dùng nguyên**; dùng lại `MainBackendClient` (transport không trạng thái, không token) với instance riêng.
- `tenantCode`: `MainBackendConfig.tenantCode` (mặc định `aicos-cashier-local`). Khách không nhập mã thương hiệu.

### 3.2 Menu — `GET /api/v1/menu/public/branches/{branchId}/menu` (anonymous)

- `BranchMenuResponse { branchId, categories[ { id, name, products[…] } ] }`; sản phẩm: `id, name, description?, imageUrl?, basePrice, price, hasBranchPrice, isAvailable, tags[], optionGroups[…]`.
- `optionGroups[]`: `id, name, kind (Size|Sugar|Ice|Topping|…), selectionType (Single|…), isRequired, maxSelections?, sortOrder, options[ id, name, priceDelta, isDefault, requiresOptionId?… ]`. Enum serialize dạng **chuỗi**.
- Server chỉ trả sản phẩm **published và còn bán** (`includeSoldOut:false`) ⇒ Main **không có "Tạm hết"**; không tạo món giả. Không phân tách `price` (đã gồm giá chi nhánh) và option surcharge.
- **Rủi ro mới tìm được:** `ImageUrl` có thể là **link hoặc data URL (ảnh upload, tối đa 400.000 ký tự/sản phẩm)** (`HasMaxLength(400_000)`). Payload menu có thể vài MB; `Image.network` không hiển thị data URL; timeout client 15 s. Cần: giải mã `data:image/...;base64` bằng `MemoryImage`, lỗi ảnh → emoji, giới hạn kích thước giải mã, và kiểm tra thực tế kích thước phản hồi trên dữ liệu thật.
- Tái sử dụng: parser trong `MainProductCatalogRepository.load()` (đúng cùng shape JSON, nhưng đang nằm trong lớp gọi API Staff có Bearer) → **tách hàm parse thuần** để dùng chung (không đổi hành vi Staff).
- Mapping còn thiếu phía Mobile: `Product.category` là enum cố định (Cà phê/Trà/…); BE có **danh mục động** (`categoryId/categoryName`). Menu khách phải lọc theo danh mục BE (chip động), không ép vào enum. Option `backendOptions:true` dùng sheet tùy chọn của Staff (`MainProductOptionsSheet`) — tái sử dụng được cho xem/tùy chỉnh.

## 4. Đề xuất phạm vi R1 (cần Gate A duyệt)

**Làm:**
1. `MainCustomerRepository implements CustomerRepository` (file riêng, client HTTP không token): chỉ `branches()` và `catalog()` thật; `banners()` trả rỗng; mọi hàm còn lại ném `CustomerApiException` "Chưa khả dụng" **theo từng capability** (không trả dữ liệu giả, không gọi QR/cart/checkout/payment/bill-request).
2. Khai báo **capability** trên repository (browse = bật; scan/cart/orders/notifications/login/map = tắt) để UI hiển thị "chưa khả dụng" **đúng section** thay vì chặn cả khu khách (`CustomerShell` hiện chặn toàn bộ khi repo là `UnavailableCustomerRepository` — sẽ mở nhánh Main browse-only, giữ guard cho cấu hình thiếu).
3. `CustomerBranch` cho phép `address/hours/phone` null (Demo giữ nguyên giá trị); UI "Chưa cập nhật"; bỏ hotline hằng ở Main.
4. Menu khách: danh mục động, thẻ/hàng món dùng ảnh thật (link + data URL, lỗi → emoji), giá VND số nguyên từ `price`, xem chi tiết/tùy chọn; **nút thêm giỏ ở Main** hiện thông báo "Đặt món bằng QR chưa khả dụng" (không lưu `pendingSelection`, không dẫn sang scan).
5. Home Main: logo, chi nhánh thật (picker), hero, Tiện ích (Bản đồ/Ưu đãi/Hỗ trợ ghi rõ chưa khả dụng nếu thiếu capability), **ẩn "Món nổi bật"** (chưa có contract; không lấy fixture) hoặc thay bằng nhóm đầu của menu nếu bạn muốn — cần chọn.
6. `CustomerHub.forApp()` ở Main dùng `MainCustomerRepository`; Demo giữ nguyên 100% (`AICOS_MAIN_API=false`).
7. Test: contract bằng `MockClient` (200/rỗng/null fields/401/403/404/429/5xx/timeout, tiền, enum lạ, GUID trùng, ảnh data URL lớn/lỗi), controller, widget responsive đủ 8 viewport × 3 text scale với response mock đúng contract, test Main-isolation cập nhật (Main browse-only, không Demo UI/driver, không gọi endpoint ngoài 2 route), Demo regression (1056 PASS giữ nguyên), analyzer 0.

**Không làm (giữ nguyên gate):** scan QR (có thể mở phiên thật), cart/checkout (P0-A/B/C), Orders/Bill/serving (R4), login/Customer data (R5), notifications (R6), bản đồ Main (R7), thanh toán (đã bỏ), thay đổi BE/DB/Gradle/dependency, deploy.

**Bằng chứng yêu cầu:** unit/widget/HTTP-mock = bằng chứng **client**; chưa phải Gateway E2E. Cần Gate E (stack cô lập hoặc Docker local được bật) để chạy HTTP thật cho hai GET read-only; GET menu có thể ghi **cache Redis** (rebuild cache), không ghi PostgreSQL.

## 5. Câu hỏi cần bạn quyết trước khi code

1. Duyệt **Gate A** (R0/R1 Main browse-only như mục 4)?
2. Home Main: **ẩn** "Món nổi bật" hay hiện vài món đầu của menu thật?
3. Cho phép tôi **bật Docker/stack local chỉ để gọi 2 GET read-only** (branches/menu) kiểm payload thật (kích thước, ảnh data URL), hay chỉ làm bằng response mock cho tới khi có stack cô lập (Gate E)?
4. `tenantCode` mặc định `aicos-cashier-local` có đúng thương hiệu khách sẽ dùng không (khi build thật có thể truyền `--dart-define=AICOS_MAIN_TENANT_CODE=…`)?

## 6. Rủi ro/Ghi chú bàn giao

- WIP Staff/payOS không bị đụng; R1 chỉ thêm file Customer và (nếu duyệt) tách hàm parse thuần khỏi `MainProductCatalogRepository` mà không đổi hành vi.
- Không log/đưa token hoặc URL chứa secret vào log/ảnh; R1 không dùng token nào.
- Chưa có contract công khai cho banner/ưu đãi/featured/bản đồ ⇒ ẩn hoặc "chưa khả dụng", không dùng fixture khi `isDemo == false`.
