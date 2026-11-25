# Bàn giao Codex — commit R1 Guest/Customer nối chi nhánh + menu thật (25/11/2026)

Claude **không** commit/push. Tài liệu này giúp Codex tách đúng phần R1 khỏi WIP payOS / K80 / T5 / chuyển khoản đang có trong cây làm việc.

Repo: `D:\ki9\sep490\Sep490\AICOS-Mobile`, nhánh `main` (HEAD lúc bàn giao: `43eda42`, sau `88146d0`). Chỉ Mobile; **không đổi Backend, database, Gradle, `pubspec.yaml`/`pubspec.lock`**.

R1 = Main (Backend thật) **chỉ đọc công khai**: danh sách chi nhánh + menu công khai. QR/giỏ/checkout/thanh toán/bill/thông báo/đăng nhập/bản đồ **chưa nối** (hiện "chưa khả dụng"). Demo Mode giữ nguyên.

## 1. File thuộc R1 — an toàn để `git add` nguyên file

### Mới (untracked)

| File | Ghi chú |
| --- | --- |
| `lib/repositories/customer/main_customer_repository.dart` | `MainCustomerRepository` (2 GET công khai) |
| `lib/repositories/main_branch_menu_parser.dart` | parser thuần tách từ `MainProductCatalogRepository` |
| `test/customer/main_customer_fixtures.dart` | fixture HTTP giả đúng contract |
| `test/customer/main_customer_repository_test.dart` | 16 contract test |
| `test/customer/main_browse_flow_test.dart` | 36 test luồng + ma trận responsive |
| `docs/GUEST_CUSTOMER_R0_BASELINE_AND_R1_SCOPE.md` | R0 baseline + phạm vi R1 |
| `docs/CLAUDE_GUEST_CUSTOMER_BACKEND_SYNC_PLAN.md` | kế hoạch R0–R9 (do phiên khác viết, thuộc Guest; commit cùng cũng được) |

### Đã tracked, đã sửa (chỉ do R1)

| File | Thay đổi |
| --- | --- |
| `lib/controllers/customer/customer_catalog_controller.dart` | danh mục động, theo chi nhánh, chặn response muộn |
| `lib/controllers/customer/customer_hub.dart` | `forApp()` Main → `MainCustomerRepository`; reload theo capability |
| `lib/models/customer/customer_models.dart` | `CustomerBranch` address/hours/phone nullable |
| `lib/repositories/customer/customer_repository.dart` | `CustomerCapabilities`, `catalog({branchId})` |
| `lib/repositories/customer/demo_customer_repository.dart` | capabilities `.all()`, `catalog` |
| `lib/screens/customer/customer_{home,menu,scan,orders,notifications,profile}_tab.dart` | gating theo capability |
| `lib/widgets/customer/{customer_info_sheets,customer_product_flow,customer_state_views,product_thumb}.dart` | "Chưa cập nhật", dialog "Chưa khả dụng", ảnh data URL/http |
| `test/customer/customer_main_mode_test.dart` | Main hub = `MainCustomerRepository`, không UI Demo |
| `docs/GUEST_CUSTOMER_PROGRESS.md`, `docs/GUEST_CUSTOMER_BACKEND_MAPPING.md` | cập nhật tiến độ R1 / mapping |

### File dùng chung — sửa nhỏ, kiểm tra diff trước khi add

| File | Thay đổi |
| --- | --- |
| `lib/repositories/main_product_catalog_repository.dart` | `load()` gọi `parseBranchMenu(...)` (hành vi Staff không đổi; xoá ~75 dòng parser chuyển sang file mới). Diff **chỉ** của R1 |
| `lib/widgets/create_order/customization_options.dart` | hàng tiêu đề chọn size: `LayoutBuilder` + `ConstrainedBox(maxWidth: 60%)` cho dòng gợi ý, sửa tràn 4 px ở 320 dp × chữ 2.0. Khi còn đủ chỗ bố cục Staff không đổi; `test/responsive_layout_behaviour_test.dart` vẫn PASS. Diff **chỉ** của R1 |

### File trộn WIP — cần stage từng hunk

`docs/IMPLEMENTATION_LOG.md` hiện có 4 hunk. **Chỉ hunk đầu** (khoảng dòng 3–26, 3 mục: *kế hoạch nối Backend và đồng bộ theo main*, *R1: nối chi nhánh + menu thật*, *R0: baseline Backend sync*) là của Guest/Customer. Ba hunk còn lại (≈ dòng 103, 132, 3775+) là WIP payOS/T5/khác — để nguyên cho commit riêng.

```powershell
git add -p docs/IMPLEMENTATION_LOG.md
```

## 2. Không được đụng

Mọi file WIP khác trong `git status`: `lib/screens/bill_payment_screen.dart`, `lib/widgets/billing/*`, `lib/widgets/serving/*`, `lib/models/main_*`, `lib/repositories/main_{cash_payment,cup_serving,session_bill,table_detail,takeaway_qr,transfer_qr}*`, `lib/utils/{qr_svg,vietqr_payload}.dart`, `lib/main.dart`, `lib/services/*`, `lib/screens/main_*`, `lib/screens/session_*`, `lib/screens/takeaway_*`, `pubspec.*`, `docs/*PAYOS*`, `docs/CLAUDE_REAL_PAYOS_PAYMENT_PLAN.md`, `docs/CLAUDE_T5_*`, `docs/README.md`, `docs/CODEX_COMMIT_PUSH_HANDOFF_20261124.md`, `test/{payos_,receipt_bank_,transfer_qr,main_cup_manager,initial_route_stack,session_bill_action_bar_hint}*` và các test billing/cashier khác.

## 3. Kiểm tra (đã chạy 25/11/2026, sau khi sửa lần cuối)

```powershell
flutter analyze
flutter test --dart-define=AICOS_MAIN_API=false
flutter test test/customer/customer_main_mode_test.dart --dart-define=AICOS_MAIN_API=true
```

Kết quả: analyzer **0 issue**; bộ đầy đủ **1108 PASS / 10 SKIP / 0 FAIL**; Main-isolation **3 PASS**. Số này tính cả WIP hiện có trong cây — nếu Codex tách/đổi WIP thì chạy lại trước khi push. Nên chạy thêm `flutter test test/responsive_layout_behaviour_test.dart` vì có đụng widget dùng chung.

## 4. Gợi ý tách commit

1. `feat(mobile): guest/customer browse real branches and public menu` — mã R1 + `test/customer/*` mới/sửa + `main_product_catalog_repository.dart` + `customization_options.dart`.
2. `docs(mobile): guest/customer R0 baseline, R1 scope and sync plan` — các file docs ở mục 1 + hunk đầu của `IMPLEMENTATION_LOG.md`.

Trước khi commit: `git diff --cached --stat` để chắc không lọt file WIP. Git sẽ cảnh báo LF→CRLF (bình thường trong repo này).

## 5. Hạn chế đã biết (ghi trong commit/PR nếu cần)

- **Chưa E2E với Gateway thật** (Docker không chạy khi làm). Bằng chứng R1 là test client với HTTP mock đúng contract (đọc từ Backend `514ef53`). Chưa đo payload ảnh thật, dạng `imageUrl` thật, rate limit.
- "Món nổi bật" bị ẩn ở Main (chưa có contract). Menu công khai chỉ trả món còn bán nên không có nhãn "Tạm hết".
- Các P0 B–F của kế hoạch sync chưa giải quyết → **chưa nối** QR/giỏ/checkout; không nối checkout QR legacy.
- Máy OPPO CPH2333 chưa được cài bản R1 trong lần này (vẫn có thể đang là bản Demo cũ).
