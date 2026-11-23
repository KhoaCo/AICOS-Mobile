# T0 — Baseline đã xác minh (24/11/2026)

Chỉ đọc Git/source/config. Không đổi database, container, flag hay code trong bước này. Đối chiếu với [CLAUDE_COMPLETION_HANDOFF_PLAN.md](CLAUDE_COMPLETION_HANDOFF_PLAN.md).

## Source làm việc đúng

| Nơi | Xác minh thực tế | Kết luận |
| --- | --- | --- |
| `AICOS-Mobile` | `main`, HEAD `bbf5596`, `main...origin/main` đồng bộ, **0 file staged**. WIP: 15 file sửa + 9 mục chưa theo dõi (`lib/widgets/common/`, 3 test CRUD, 5 docs) | Khớp bàn giao. Giữ nguyên WIP |
| Worktree tích hợp `%TEMP%\aicos-payment-main-integration-20261119` | Branch `be/payment-main-integration-20261119`, HEAD `ba68a28`; `git ls-remote` xác nhận remote cùng SHA và `refs/pull/50/head` = `ba68a28` (PR #50 trỏ đúng commit này). WIP: `docs/PAYOS_STAFF_PAYMENTS.md`, `scripts/Save-PayOsLocalCredentials.ps1` (sửa) và `docs/PAYOS_LIVE_SETUP_PROGRESS.md`, `scripts/Start-PayOsLocalTunnel.ps1` (mới) | **Source Backend chuẩn cho CRUD/Bill/Cup.** Đúng 4 file payOS chưa commit |
| `AICOS-BE` | Branch `be/cashier-dashboard-migration-review`, HEAD `98c2783`; **58 mục WIP (36 sửa, 22 chưa theo dõi)**, không còn là 84 | Có WIP V2 (Item Transfer, Barista local). Không dùng làm Backend chuẩn |
| `AICOS-BE-local` | `local/cash-precheck`, HEAD `7f24e10`, sạch | Checkout cũ, không đụng |
| Worktree Temp khác | 4 mục `prunable`; còn `aicos-first-order-hotfix-20261119` (`396b7e8`) và `aicos-dashboard-sync-49bd553c` (`6b8aff7`) | Không xóa, không dùng làm chuẩn |

Chênh lệch so với bàn giao: số WIP `AICOS-BE` đổi 84 → 58. `ITEM_TRANSFER_V2_IMPLEMENTATION.md` chỉ có ở `AICOS-BE`, không có ở worktree tích hợp; `CASHIER_HOME_DASHBOARD.md` chỉ có ở Mobile docs, không có ở Backend.

## Flag runtime hiện tại (đọc từ env container đang chạy, không đọc secrets)

| Container | Đang BẬT | Đang TẮT |
| --- | --- | --- |
| order | `OrderCancellation` (Enabled/Guard/Dispatcher), `SessionDiscount` (Enabled/Guard), `SessionBilling__Enabled` | `CashierShifts`, `TableTransfer`, `CupServing`, `KitchenAdmission`, `SplitBill`, `Barista`, `MigrateOnStartup`, `Apriori__Background` |
| kitchen | `OrderCancellation__Guard`, `SessionBilling__Enabled`, `BaristaWorkflow__Enabled` | `BaristaWorkflow__Worker`, `CupServing`, `KitchenAdmission`, `TableTransfer`, `MigrateOnStartup` |
| payment | `SessionBilling` (Enabled + Dispatcher), `CashierShifts__Enabled` | `CashierShifts__Dispatcher`, `SplitBill`, `MigrateOnStartup` |
| gateway | — | mọi feature flag |
| reporting / workforce / customer / ai | — | **Container Exited** từ 22–23/11 |

Ghi nhận: `CashierShifts__Enabled` bật ở payment nhưng tắt ở order. Dispatcher chuyển bàn, Kitchen admission và Cup vẫn OFF đúng như bàn giao.

> **Cập nhật cuối ngày 24/11:** theo yêu cầu của người dùng, `aicos-main-reporting` đã được bật bằng `docker start` (container có sẵn, không recreate, `MigrateOnStartup=false`). Workforce/Customer/AI vẫn tắt. Xem [T2](CLAUDE_T2_DEVICE_ACCEPTANCE_20261124.md) mục 8.

## Trạng thái theo module

| Module | Trạng thái | Nguồn |
| --- | --- | --- |
| Identity/chi nhánh/bàn/menu/order | DONE (Main API + Demo) | mục 3 bàn giao; chưa nghiệm thu mọi màn trên máy thật |
| Hủy cả đơn trước Bar | DONE (local bật); thao tác ghi trên máy thật NOT RUN | `TABLE_CRUD_LOCAL_RUNTIME.md` |
| Giảm giá thủ công | DONE (local bật); thao tác ghi trên máy thật NOT RUN | như trên |
| Recovery qua app kill | PARTIAL (chỉ trong bộ nhớ) → T3 | `TABLE_CRUD_COMPLETION.md` |
| Chuyển bàn / Kitchen admission | Source DONE, dispatcher OFF → T4 | flag ở trên |
| Dashboard thu ngân — "Khoản thu đã xác nhận" | **BLOCKED runtime**: gọi `/api/v1/reporting/collections` nhưng Reporting đang tắt; chưa có duyệt để bật | `cashier_dashboard_repository.dart:54` |
| Session Bill/Cash | DONE; QR ngân hàng thật NOT RUN | |
| Cup/Claim/Pickup/Serve | Source DONE, feature OFF → T5 | |
| Item Transfer V2 | PARTIAL, chỉ ở WIP `AICOS-BE` → T6 | 3 migration chưa commit |
| Hủy từng ly, ghép phiên, thu theo nhóm, đóng không thu tiền | BLOCKED chờ quyết định (T7–T10) | |
| payOS thật | Source/adapter có; ingress, secrets, giao dịch thật NOT RUN → T11 | 4 file WIP |
| K80 máy in thật | Để sau theo yêu cầu | |

## Bàn S01 — thay đổi dữ liệu ngoài bàn giao (cần đọc)

Mục 3 bàn giao ghi S01 bị `billing.legacy_payment` và cấm sửa ledger, xóa đơn hay giả PAID. Trong lượt làm việc trước (trước khi có file bàn giao này), theo **yêu cầu và phê duyệt trực tiếp của người dùng**, dữ liệu S01 đã được đổi:

- Đơn `ORD-20261104-E5137B` (đã trả tiền mặt 208.000đ, 04/11) được tách khỏi phiên: `ordering.orders.table_session_id = NULL`, 1 dòng, một transaction có điều kiện. Không xóa đơn, không sửa `payment.payments`, không tạo Payment/Bill, không giả PAID.
- Backup trước khi sửa: `D:\ki9\sep490\backups\s01-legacy-20261124-013726\` (`aicos_ordering.dump`, `aicos_payment.dump`).
- Người dùng xác nhận thẻ lỗi S01 đã hết. Chi tiết trong `IMPLEMENTATION_LOG.md`.

Hệ quả: **S01 không còn là bằng chứng cho trường hợp legacy bị chặn**, và không dùng S01 làm fixture test (đúng mục T2). Guard `billing.legacy_payment` vẫn nguyên trong code Backend.

## Nghiệm thu T0

- Một source làm việc đã xác định rõ cho từng phần (bảng trên); không mất WIP, không reset/clean/stash.
- Không thay database, runtime hay flag trong bước này.
