# Bàn giao Codex — Guest/Customer R7: bản đồ quán công khai + tiện ích (29/11/2026)

Claude **không** commit/push. R7 gồm **hai repo**, mỗi repo một worktree riêng, chưa commit. Chỉ thêm endpoint/bảng mới ở Backend; **không** sửa dữ liệu hay `aicos-main`, **chưa deploy**.

| Repo | Worktree | Nền | Nhánh gợi ý |
| --- | --- | --- | --- |
| AICOS-BE | `C:\Users\ASUS\AppData\Local\Temp\aicos-be-publicmap-20261129` | `origin/main` = `ba0d434` (đã có #52, #53, #54) | `be/public-floor-plan-20261129` → PR vào `main` |
| AICOS-Mobile | `C:\Users\ASUS\AppData\Local\Temp\aicos-mobile-guest-r7-20261129` | `origin/main` = `0c6aec5` (đã có R2–R6) | `mobile/guest-r7-map-20261129` → PR vào `main` |

**Thứ tự:** merge Backend trước, rồi Mobile. Mobile vẫn chạy khi Backend cũ (nút Bản đồ báo "Chưa có bản đồ" vì endpoint trả 404), nhưng bản đồ chỉ có khi Backend có endpoint.
Quyết định đã duyệt ("Theo khuyến nghị" D1–D5): `docs/GUEST_CUSTOMER_R7_MAP_AND_BENEFIT_GAPS_PROPOSAL_20261129.md`. Sau đó người dùng chọn làm luôn tiện ích (Phase 2, trước đây để sau) vì bản đồ chỉ có bàn thì thiếu lối ra vào/WC/thu ngân.

## Backend (AICOS-BE)

- **Endpoint công khai** `GET /api/v1/tables/public/branches/{branchId}/floor-plan` (ẩn danh, `Cache-Control: public, max-age=60`): khu (`id`, `name`, `sortOrder`), bàn (`tableCode`, `capacity`, `positionX/Y`, có thể `null`), tiện ích (`type`, `positionX/Y`, `width`, `height`, `note`). **Không** trả `QrToken`, `QrCodeUrl`, trạng thái bàn, id bàn, id tiện ích. Chi nhánh không tồn tại hoặc chưa có khu → 404. Chưa có giới hạn tần suất riêng (Gateway có giới hạn chung).
- **Bảng mới `table_reservation.table_facilities`** (migration `20261129040551_TableFacilities`, **chỉ thêm bảng**, không đụng bảng cũ): `id`, `tenant_id`, `branch_id`, `area_id` (FK → `table_areas`, cascade), `kind` (chuỗi), `position_x`, `position_y`, `width`, `height`, `note` + audit; check `width>0 AND height>0` và vị trí ≥ 0; index theo tenant/branch/area. `kind` ∈ `Wc, Bar, Cashier, Stairs, Entrance, AirConditioned, Outdoor, Balcony`. Tiện ích dùng **cùng lưới ô** với bàn (ô đầu + số cột/hàng); vùng (`AirConditioned/Outdoor/Balcony`) được phủ lên bàn nên ô không độc quyền.
- **API quản lý** `/api/v1/tables/facilities`: `GET` (Staff), `POST`/`PUT /{id}`/`DELETE /{id}` (Management: quản lý chi nhánh hoặc BrandAdmin). Kiểm: loại hợp lệ (không nhận số), ô 0–10000, kích thước 1–50, ghi chú ≤ 100, khu phải thuộc chi nhánh/tenant. Khác chi nhánh → 403, khác thương hiệu → 404.
- Xóa khu xóa luôn tiện ích của khu (cả cascade DB lẫn xóa tường minh trong code); `POST /floor-plan/clone` sao chép cả tiện ích.
- **Chưa có màn quản lý** (Web) để đặt tiện ích: hiện đặt bằng API. Mã Web không nằm trong hai repo này.
- Docs: `docs/BACKEND_API_CATALOG.md` thêm 5 dòng endpoint.

### File Backend

| File | Ý nghĩa |
| --- | --- |
| `src/Services/TableReservation/AICOS.TableReservation.Api/Domain/TableFacility.cs` (mới) | thực thể + enum `FacilityKind` |
| `.../Features/Facilities/FacilityEndpoints.cs` (mới) | CRUD tiện ích |
| `.../Features/DiningTables/DiningTableEndpoints.cs` | endpoint công khai + các record `PublicFloorPlan*` |
| `.../Features/DiningTables/TableBatchEndpoints.cs` | `clone` sao chép tiện ích |
| `.../Features/Areas/AreaEndpoints.cs` | xóa khu xóa tiện ích |
| `.../Persistence/TableReservationDbContext.cs`, `Program.cs` | `DbSet`, cấu hình, `MapFacilityEndpoints()` |
| `.../Persistence/Migrations/20261129040551_TableFacilities.cs`, `.Designer.cs` (mới), `TableReservationDbContextModelSnapshot.cs` | migration chỉ thêm bảng |
| `tests/AICOS.Services.IntegrationTests/TableTests.cs` | 5 test mới (sơ đồ công khai ×2, tiện ích ×3) |
| `docs/BACKEND_API_CATALOG.md` | 5 dòng endpoint |

Commit gợi ý: `feat(tables): public floor plan for guests and map facilities (toilets, bar, cashier, stairs, entrance, zones)`.

**Cảnh báo cho người commit migration:** đừng chạy `dotnet ef migrations remove --no-build` (nó dựa vào bản build cũ và từng xóa nhầm `ConstraintsAndIndexes` khi Claude làm; đã khôi phục bằng `git checkout`). Kiểm `git status`: migration cũ không được bị xóa/sửa, snapshot chỉ **thêm** khoảng 91 dòng.

## Mobile (AICOS-Mobile)

- Bản đồ quán trên Backend thật đọc từ endpoint công khai: mỗi khu là một tầng; bàn và tiện ích đặt theo **một lưới** (chuẩn hóa theo phần lưới đang dùng, hình dạng tầng theo lưới nhưng kẹp trong 3:4–8:5). Bàn chưa đặt vị trí không vẽ (hiện "chưa có vị trí" nếu đó là bàn của khách); loại tiện ích lạ hoặc kích thước 0 bị bỏ qua; khu không có gì vẽ được thì không phải tầng. Chú giải/bộ lọc "Tiện ích trên tầng này" hiện đúng loại có trên tầng.
- Bản thật **không** nói bàn trống/đang dùng (Backend không cho khách biết) và không hiện số phiên bản; chú giải ghi sơ đồ chỉ để tham khảo. Mọi bàn vẽ giống nhau.
- "Bạn đang ở đây": khớp tầng theo **tên khu** (quét QR chỉ trả tên khu) và bàn theo mã.
- `capabilities.map = true` cho `browseOnly()` và `tableOrdering()` (chỉ `CustomerCapabilities()` rỗng của bản không khả dụng là false). Nút Bản đồ luôn hiện; chi nhánh chưa có bản đồ mở ra màn "Chưa có bản đồ". **Lệch nhẹ so với đề xuất** ("chỉ bật khi chi nhánh có bàn đã đặt vị trí"): bật theo từng chi nhánh cần thêm một lần gọi mạng cho mỗi chi nhánh, nên chọn bản đơn giản.

### File Mobile

| File | Ý nghĩa |
| --- | --- |
| `lib/repositories/customer/main_customer_mappers.dart` | `indoorLayout(...)`: sơ đồ công khai → `IndoorLayout` |
| `lib/repositories/customer/main_customer_repository.dart` | `indoorLayout(branchId)` gọi endpoint công khai; 404 = không có bản đồ |
| `lib/repositories/customer/customer_repository.dart` | `map = true` ở hai bộ khả năng |
| `lib/models/customer/indoor_map_models.dart` | `IndoorLayout.occupancyKnown`, `versioned` |
| `lib/controllers/customer/indoor_map_controller.dart` | tầng của bàn khớp theo tên khu |
| `lib/widgets/customer/indoor_map_view.dart`, `indoor_map_legend.dart` | bàn không nói trống/đang dùng, chú giải/phiên bản theo dữ liệu |
| `test/customer/main_indoor_map_test.dart` (mới, 38), `main_customer_fixtures.dart`, `main_browse_flow_test.dart`, `main_customer_repository_test.dart`, `main_table_ordering_repository_test.dart` | test hợp đồng, bộ điều khiển, màn hình (8 viewport × 3 cỡ chữ), cờ `map` |
| `test_live/indoor_map_live_test.dart` (mới) | opt-in, chỉ stack cô lập |

Commit gợi ý: `feat(mobile): guest map from the public floor plan, with toilets, cashier, stairs and entrance`.
Không stage `linux/`, `macos/`, `lib/widgets/billing/cashier_shift_summary.dart` (Flutter/`dart format` tự đổi).

## Kiểm chứng

- Backend: `TableTests` 35/35 PASS (5 mới); toàn bộ `AICOS.Services.IntegrationTests`: **828 PASS / 69 skip (test cần PostgreSQL thật, vd. CashPostgresTests) / 0 FAIL**.
- Mobile: `flutter analyze` 0 vấn đề; toàn bộ `flutter test --dart-define=AICOS_MAIN_API=false` (Customer + Staff): **1257 PASS / 10 skip / 0 FAIL**.
- **Stack cô lập thật** (PostgreSQL + Redis + 8 dịch vụ qua Gateway 18090, dịch vụ Table chạy từ bản Backend R7, migration tự chạy trên DB cô lập): endpoint công khai không token, **không lộ** `qrToken/qrCodeUrl/status/qrIssuedAtUtc/id bàn`; chi nhánh lạ → 404; đặt vị trí bàn bằng `PUT /floor-plan/layout`; đặt 8 tiện ích mẫu bằng API (`map_facilities.mjs` ở thư mục ghi chú); `test_live/indoor_map_live_test.dart` **1/1 PASS** (2 tầng, tiện ích aircon/bar/cashier/entrance/outdoor/stairs/wc, quét bàn M33337A thì đánh dấu đúng bàn).
- Điện thoại thật (Android, trỏ stack cô lập): bản chỉ có bàn, rồi bản có tiện ích; người dùng xác nhận bản đồ **hiện** tiện ích (29/11/2026).

## Chưa làm / cần duyệt riêng

- **Deploy lên `aicos-main`:** endpoint mới + **migration thêm bảng** ⇒ cần kế hoạch backup/migrate/rollback như Gate F và duyệt riêng; chưa làm. Mobile merge không cần Backend mới (chỉ không có bản đồ).
- Màn quản lý (Web) để Manager kéo-thả tiện ích; hiện chỉ API.
- Số phiên bản bố cục (để app biết khi nào tải lại): chưa có; app đọc lại mỗi lần mở màn bản đồ.
- Hiển thị bàn trống/đang dùng cho khách: chủ ý không làm (lộ tình trạng kinh doanh).
- Dữ liệu thật của `aicos-main`: chưa kiểm bàn đã có tọa độ chưa; nếu chưa, bản đồ rỗng cho tới khi quản lý đặt vị trí.
