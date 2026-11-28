# Bàn giao Codex — Backend: cộng điểm khi thu theo Bill phiên (28/11/2026)

Claude **không** commit/push. Sửa lỗi nằm trong worktree Backend riêng, chưa commit. Brief nguyên nhân: `docs/BACKEND_BRIEF_MEMBER_POINTS_SESSION_BILL_20261128.md`.

- Worktree: `C:\Users\ASUS\AppData\Local\Temp\aicos-be-points-20261128` (detached tại `de0a19a`, tức đầu nhánh `be/guest-qr-gate-f-20261127`).
- Vì sao chồng lên nhánh Gate F: luồng đơn khách thanh toán sau (`GuestBillLater`) và Bill phiên đều nằm trong nền này; sửa không phụ thuộc Gate F nhưng cùng file nền `c20a77e`. Có thể commit thành nhánh `be/member-points-session-bill-20261128` từ `de0a19a` (PR chồng lên PR #53) hoặc thêm vào nhánh Gate F, tùy bạn.
- Patch dự phòng (áp lên `de0a19a`): `be-member-points-session-bill-20261128.patch` ở thư mục ghi chú phiên.

## Lỗi

Đơn thanh toán qua Bill phiên (`POST /internal/session-billing/paid`) được đánh dấu Paid nhưng Ordering **không phát `OrderPaidIntegrationEvent`**; Customer service chỉ cộng điểm (và gửi biên lai, báo nhân viên) khi nhận sự kiện này. Hệ quả: đơn khách quét QR (và mọi đơn thu theo Bill phiên) không bao giờ cộng điểm cho thành viên.

## Sửa (2 file, +76/−3)

| File | Nội dung |
| --- | --- |
| `src/Services/Ordering/AICOS.Ordering.Api/Features/SessionBilling/SessionBillingEndpoints.cs` | `PaidAsync` ghi lại những đơn **chính lần gọi này** vừa chuyển sang Paid (replay trả về trước khi ghi nên không phát lại); sau khi commit phát `events.PaidAsync` + `ReceiptAsync` cho đơn không bị hủy, `events.CompletedAsync` nếu đơn đã phục vụ nay thành Completed, và `BasketUpsert` (lỗi phân tích giỏ chỉ ghi log, không làm hỏng xác nhận). Y hệt `PaymentSucceededHandler` của luồng thanh toán từng đơn |
| `tests/AICOS.Services.IntegrationTests/SessionBillFlowTests.cs` | 3 test mới (đã xác nhận **fail khi bỏ bản sửa, pass khi có**): mỗi đơn được báo Paid đúng một lần (kể cả lặp cùng khóa thu tiền); mất ACK rồi gửi lại không phát lần hai; đơn đã phục vụ trước khi trả thì Completed khi trả |

Giới hạn đã biết: sự kiện phát **sau** commit (không bền như outbox): tiến trình chết đúng giữa commit và phát thì đơn đó mất sự kiện. Đây là cùng mức bền với `PaymentSucceededHandler` hiện tại.

## Kiểm chứng

- `dotnet test tests/AICOS.Services.IntegrationTests/...` toàn bộ: **823 PASS / 69 SKIP / 0 FAIL** (trước đó 820; thêm 3 test).
- **Stack cô lập thật** (Ordering từ worktree này, Identity, CustomerEngagement, Payments, Kitchen, Gateway): thành viên thử đặt món 35.000đ bằng QR → bếp nhận/pha xong → giao → thu tiền mặt Bill phiên: đơn `Completed/Paid`, điểm **0 → 3**, 1 dòng `loyalty_transactions`, hạng Member (quy tắc điểm mặc định). Trước khi sửa cùng kịch bản cho điểm 0. Kịch bản: `member_order.mjs` + `points_flow.mjs` ở thư mục `gate-e`.

## Chưa làm / chưa kiểm

- Chưa triển khai lên `aicos-main` (cần build image Ordering mới, không đổi schema, không migration; theo quy trình Gate F: ảnh tag mới, giữ container cũ để lùi) — chờ người dùng duyệt.
- Chưa kiểm hoàn/hủy đơn đã cộng điểm qua Bill phiên (`OrderCancelledLoyaltyHandler` đã trừ theo `MemberOrders`, nhưng chưa chạy đầu-cuối cho đơn thu theo Bill phiên); chưa kiểm biên lai email cho thanh toán chuyển khoản.
- Thương hiệu thử dùng quy tắc điểm mặc định; thương hiệu có `loyalty_rules` riêng chưa kiểm.

Commit gợi ý: `fix(ordering): announce orders as paid when the session bill is paid (loyalty points, receipt, completion)`.

## Codex local commit validation (2026-11-28)

- Local commit: `4b765f69fe0092be59f2c0f6af7d8a8959005d41`, branch `be/member-points-session-bill-20261128`, parent exactly `de0a19a`; two approved files and the exact requested commit message.
- Actual rerun: **823 PASS / 69 SKIP / 0 FAIL**. No new live-stack/device/payment test was executed; previous E2E results above are handoff evidence.
- Not pushed or deployed; no migration. Stacked PR against PR #53 awaits the separate push gate, without retargeting. The post-commit publication/crash limitation remains unchanged.
