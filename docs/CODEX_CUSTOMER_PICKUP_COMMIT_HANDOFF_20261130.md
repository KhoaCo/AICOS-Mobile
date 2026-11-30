# Bàn giao cho Codex — Customer đặt trước (commit hai nhánh)

Ngày: 2026-11-30. Claude không commit/push. Chỉ commit sau khi người dùng duyệt. Không động `aicos-main`, không deploy, không migration.

Kiểm tra trước khi commit: Mobile chạy `flutter analyze` (0 issue) và `flutter test --dart-define=AICOS_MAIN_API=false` (toàn bộ phải PASS; nhóm `test/customer` đã 498 PASS, lượt toàn bộ cuối cùng Claude chưa thấy kết thúc — Codex chạy lại).

## 1. Mobile

Worktree: `C:\Users\ASUS\AppData\Local\Temp\aicos-mobile-pickup-20261130` (đang detached tại `083b7f6`).

```powershell
cd C:\Users\ASUS\AppData\Local\Temp\aicos-mobile-pickup-20261130
git switch -c feature/customer-pickup-preorder-20261130
git checkout -- linux macos
flutter analyze
flutter test --dart-define=AICOS_MAIN_API=false
git add docs/IMPLEMENTATION_LOG.md docs/CUSTOMER_PICKUP_API_MAPPING.md docs/CUSTOMER_PICKUP_BACKEND_PROPOSAL.md docs/CUSTOMER_PICKUP_IMPLEMENTATION_PROGRESS.md docs/CUSTOMER_PICKUP_PREORDER_PLAN.md docs/CODEX_CUSTOMER_PICKUP_COMMIT_HANDOFF_20261130.md
git add lib/config/main_backend_config.dart lib/controllers/customer lib/repositories/customer lib/models/customer/pickup_models.dart lib/screens/customer
git add test/customer/pickup_demo_flow_test.dart test/customer/pickup_main_ordering_test.dart test/customer/pickup_main_readonly_test.dart test/customer/pickup_ui_test.dart
git status --short
```

`git checkout -- linux macos` bỏ các file plugin do `flutter pub get` sinh lại (không thuộc thay đổi). Chỉ add đúng các đường dẫn trên; không `git add -A`.

Commit message gợi ý: `feat(customer): pre-order for pickup (Demo flow, read-only Main, ordering behind a flag)`.

## 2. Backend

Worktree: `C:\Users\ASUS\AppData\Local\Temp\aicos-be-pickup-audit-20261130`, nhánh `feature/pickup-slot-lock-20261130` (từ `5cfea68`).

```powershell
cd C:\Users\ASUS\AppData\Local\Temp\aicos-be-pickup-audit-20261130
git add src/Services/Ordering/AICOS.Ordering.Api/Features/Orders/PickupOrderEndpoints.cs src/Services/Ordering/AICOS.Ordering.Api/Features/Orders/PickupSlotLock.cs tests/AICOS.Services.IntegrationTests/PickupSlotLockTests.cs
dotnet test tests/AICOS.Services.IntegrationTests --filter "FullyQualifiedName~Pickup"
git status --short
```

Commit message gợi ý: `fix(ordering): serialise pickup slot capacity with a stable advisory lock name`. Không schema, không migration. Chưa kiểm thử hai instance trên PostgreSQL thật (NOT RUN).

## 3. Không làm

- Không bật `AICOS_PICKUP_ORDERING` ở bất kỳ bản build dùng thật nào.
- Không áp dụng đề xuất trong `CUSTOMER_PICKUP_BACKEND_PROPOSAL.md` (migration, cổng giờ pha, xử lý QR đang chờ) trước khi người dùng duyệt riêng.
- Không rebuild/triển khai Ordering trên `aicos-main` từ nhánh này khi chưa có phê duyệt rollout.
