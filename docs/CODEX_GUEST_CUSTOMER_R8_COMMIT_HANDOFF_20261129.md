# Bàn giao Codex — Guest/Customer R8 + sửa F1 (29/11/2026)

Claude **không** commit/push. Hai repo, hai worktree riêng, chưa commit. Chỉ chạy trên stack cô lập; **không** deploy, **không** migration, **không** đụng `aicos-main`.

| Repo | Worktree | Nền | Nhánh gợi ý |
| --- | --- | --- | --- |
| AICOS-BE | `C:\Users\ASUS\AppData\Local\Temp\aicos-be-f1-20261129` | `origin/main` = `63bc8be` | `be/session-bill-payment-succeeded-20261129` → PR vào `main` |
| AICOS-Mobile | `C:\Users\ASUS\AppData\Local\Temp\aicos-mobile-r8-20261129` | `origin/main` = `3f86185` | `mobile/guest-r8-acceptance-20261129` → PR vào `main` (chỉ docs) |

Hai PR độc lập, không cần thứ tự.

## Backend — sửa F1 (3 file)

Báo cáo không ghi nhận doanh thu của thanh toán theo hóa đơn bàn (xem báo cáo R8, mục 3): chỉ thanh toán từng đơn phát `PaymentSucceededEvent`, mà Báo cáo ghi "đã trả" từ sự kiện đó. Người dùng duyệt **phương án A**: đường `POST /internal/session-billing/paid` ở Ordering phát `PaymentSucceededEvent` cho từng đơn **vừa được trả**.

| File | Thay đổi |
| --- | --- |
| `src/Services/Ordering/AICOS.Ordering.Api/Features/Orders/OrderSupport.cs` | `OrderEventPublisher.PaymentSucceededAsync(...)` và `OrderPaymentId(...)` (mã thanh toán xác định, riêng từng đơn, suy ra từ mã thanh toán của hóa đơn và mã đơn) |
| `src/Services/Ordering/AICOS.Ordering.Api/Features/SessionBilling/SessionBillingEndpoints.cs` | gọi `PaymentSucceededAsync` trong vòng lặp các đơn vừa trả, sau `PaidAsync` và `ReceiptAsync`; chỉ cho đơn không bị hủy; thu lặp lại hoặc ack bị mất gửi lại không phát lại |
| `tests/AICOS.Services.IntegrationTests/SessionBillFlowTests.cs` | 3 test mới: mỗi đơn một sự kiện đúng số tiền/phương thức/tenant/branch và tổng bằng số bill thu (chạy 2 lần cùng khóa); ack bị mất không báo hai lần; mã thanh toán xác định và khác nhau theo đơn/hóa đơn |

Vì sao mã thanh toán riêng từng đơn: hóa đơn chỉ có **một** thanh toán cho nhiều đơn, mà `StaffNotificationHandler` khóa thông báo thanh toán online theo `paid:{PaymentId}`; dùng chung mã thì chỉ có một thông báo với số tiền của đơn đầu.

Tác dụng phụ đã cân nhắc: Ordering bỏ qua sự kiện (đơn đã `IsPaid`); Bếp đánh dấu phiếu đã trả (đã trả rồi thì chỉ ghi log) và gửi một thông báo quầy mỗi đơn; thông báo nhân viên thêm "đã thanh toán online" cho thanh toán không phải tiền mặt. Kiểm thực tế trên stack cô lập: hồi quy không lỗi.

Commit gợi ý: `fix(ordering): report the money of orders paid through the session bill (PaymentSucceeded, per order)`.

**Kiểm chứng**
- `SessionBillFlowTests`: 20/20 PASS (17 cũ + 3 mới).
- Toàn bộ `AICOS.Services.IntegrationTests`: **831 PASS / 69 skip (cần PostgreSQL thật) / 0 FAIL** (900 test, 3 mới). Một lượt chạy trước đó có đúng 1 lỗi ở `KitchenRemakeTests.A_remade_order_can_be_finished_again_and_remade_again` (3 s, dấu hiệu thời gian khi chạy song song); chạy riêng 3/3 PASS và chạy lại toàn bộ thì PASS, nên coi là test chập chờn dưới tải, không liên quan thay đổi (Bếp không đổi; Codex cũng từng gặp timeout kiểu này ở R7).
- **Stack cô lập thật** (Ordering chạy từ bản sửa): đối soát `r8_reconcile.mjs` **6/6 PASS** (trước: 5/6): Báo cáo +2 đơn đã trả, doanh thu +126.000đ, tiền mặt +126.000đ; đơn đã phục vụ chưa trả không tính. Hồi quy: `payments_e2e.mjs` 7/7, `e2e.mjs on` 10/10, live thông báo thành viên PASS, live "đóng bàn" PASS.

## Mobile — chỉ docs (3 file)

| File | Ý nghĩa |
| --- | --- |
| `docs/GUEST_CUSTOMER_R8_ACCEPTANCE_REPORT_20261129.md` (mới) | báo cáo nghiệm thu R8 |
| `docs/GUEST_CUSTOMER_PROGRESS.md`, `docs/IMPLEMENTATION_LOG.md` | dòng R8 / mục nhật ký (nền là bản docs của `main`) |
| `docs/CODEX_GUEST_CUSTOMER_R8_COMMIT_HANDOFF_20261129.md` (mới) | file này |
| `docs/GUEST_CUSTOMER_R9_ROLLOUT_READINESS_20261129.md` (mới) | báo cáo sẵn sàng rollout R9 (chỉ tài liệu; có thể cùng commit docs hoặc commit riêng `docs(mobile): record Guest R9 rollout readiness`) |

Commit gợi ý: `docs(mobile): record Guest R8 full-stack acceptance on the isolated stack`. Không có thay đổi mã app. Không stage `linux/`, `macos/` (Flutter tự sinh, `git checkout -- linux macos`).

## Chưa làm / lưu ý

- **Deploy bản sửa F1 lên `aicos-main`:** chưa; không migration nhưng đổi hành vi sự kiện (xem tác dụng phụ), cần duyệt riêng. Trước đó doanh thu theo hóa đơn bàn vẫn không vào Báo cáo ở `aicos-main`.
- Dữ liệu Báo cáo **trước** khi có bản sửa không được bù: các thanh toán cũ theo hóa đơn bàn vẫn thiếu doanh thu (cần quyết định riêng nếu muốn đồng bộ lại).
- Cây chính Backend của người dùng có việc dở về hóa đơn bàn ("durable Bill journal", chưa vào `main`): có thể trùng thiết kế; cần đối chiếu khi rebase.
- R8 chưa kiểm: PayOS thật, hoàn tiền, ca thu ngân, nhiều điện thoại, đổi mạng, iOS, `aicos-main`; lượt đi trọn vòng trên điện thoại cho R8 chưa làm riêng.
- Log Bếp có nhiều dòng JWT `IDX10503` (không tìm thấy khóa ký) trong lúc chạy R8; chưa tìm nguồn (có thể từ token cũ/âm tính trong bài test); không liên quan bản sửa F1 (Bếp không đổi).
