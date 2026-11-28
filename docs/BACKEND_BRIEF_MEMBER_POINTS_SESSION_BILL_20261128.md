# Brief Backend — điểm thưởng của thành viên không được cộng khi thu theo Bill phiên (28/11/2026)

**Phát hiện khi kiểm R5 trên stack cô lập.** Đây là lỗi/thiếu sót phía Backend, không phải Mobile.

**Cập nhật cùng ngày: ĐÃ SỬA trong worktree (chưa commit, chưa triển khai).** Chi tiết, test và kết quả (điểm 0 → 3 trên stack cô lập): `CODEX_BACKEND_MEMBER_POINTS_COMMIT_HANDOFF_20261128.md`. Phần dưới giữ nguyên để ghi lại nguyên nhân.

## Hiện tượng

Một thành viên (token Customer) đặt món bằng QR, đơn được gắn đúng `customer_id`. Bếp nhận, pha xong, thu ngân giao, rồi **thu tiền mặt Bill phiên**. Kết quả sau 40 giây: đơn `Completed` + `Paid`, nhưng hồ sơ thành viên vẫn `pointsBalance = 0`, bảng `customer.loyalty_transactions` và `customer.member_orders` đều **0 dòng**.

## Nguyên nhân (đã đọc code, nền `c20a77e`)

- Điểm thưởng chỉ được cộng trong `CustomerEngagement/.../Loyalty/EventHandlers.cs`, `OrderPaidHandler`, khi nhận **`OrderPaidIntegrationEvent`** (đồng thời `PaymentReceiptHandler` gửi biên lai và `StaffNotificationHandler` báo nhân viên).
- Event này chỉ được phát bởi `OrderEventHandlers.cs` (`events.PaidAsync(order)`), tức khi Ordering nhận `PaymentCompletedEvent` của luồng thanh toán **từng đơn**.
- Luồng **Bill phiên** (`Ordering/.../SessionBilling/SessionBillingEndpoints.cs`, `PaidAsync`) đánh dấu từng đơn là đã thanh toán bằng `order.MarkAsPaid(...)` rồi dừng; comment ghi "Financial events use the durable Bill journal" nhưng **không** phát `OrderPaidIntegrationEvent`, và Customer service không đăng ký sự kiện nào của Bill journal.
- Hệ quả: **mọi đơn thanh toán qua Bill phiên** (bao gồm toàn bộ đơn khách quét QR khi `QrOrdering:GuestBillLater` bật) không cộng điểm, không gửi biên lai, không tạo thông báo thanh toán cho nhân viên qua event này. Chạy trên `aicos-main` cũng vậy (đã bật `SessionBilling`).

## Đề xuất

Sau khi `PaidAsync` của Bill phiên lưu thành công, với **từng đơn** vừa chuyển sang Paid (không phải đơn đã `IsVoided`), phát `OrderPaidIntegrationEvent` y như `events.PaidAsync(order)` (cùng `TenantId, OrderId, OrderCode, BranchId, CustomerId, FinalAmount, PaidAtUtc`), kèm `ReceiptAsync` cho thanh toán không phải tiền mặt. Cần chú ý:

1. **Idempotency:** `OrderPaidHandler` đã chặn trùng theo `OrderId` (`MemberOrders.AnyAsync`), nhưng cần đảm bảo `PaidAsync` của Bill phiên chỉ phát một lần khi `fence.PaymentId` đã có (nhánh `return true` đầu hàm không được phát lại).
2. **Hủy/hoàn tiền sau đó:** `OrderCancelledLoyaltyHandler` đã trừ điểm theo `MemberOrders`; giữ nguyên.
3. **Quy tắc điểm:** bảng `loyalty_rules` của thương hiệu thử đang **rỗng**; khi đã phát event, kiểm xem `LoyaltyRulesService` có mặc định hợp lý hay cần quản lý thương hiệu cấu hình quy tắc trước (nếu rỗng thì điểm vẫn có thể là 0).

## Nghiệm thu (stack cô lập, cùng kịch bản)

Đăng ký thành viên thử → đăng nhập → quét QR bàn mới → đặt 1 món 35.000đ → bếp nhận/pha xong → thu ngân giao → thu tiền mặt Bill phiên. Mong đợi: `member_orders` có 1 dòng với đúng `OrderId`, `loyalty_transactions` có 1 dòng, `GET /customers/me` trả `pointsBalance > 0` theo quy tắc điểm của thương hiệu (cần một `loyalty_rules` hợp lệ). Hủy/hoàn đơn đó phải trừ lại đúng số điểm một lần. Kịch bản chạy lại được bằng `points_flow.mjs` trong thư mục `gate-e` của ghi chú phiên.

## Mobile làm gì

Không đổi gì. App hiện điểm đúng theo `GET /customers/me`; khi Backend cộng điểm, màn Cá nhân sẽ thấy ở lần đọc kế tiếp (kéo để làm mới / mở lại màn).

## Codex local commit validation (2026-11-28)

- Fix committed locally as `4b765f69fe0092be59f2c0f6af7d8a8959005d41`, parent `de0a19a`, on `be/member-points-session-bill-20261128`. Only SessionBillingEndpoints.cs and SessionBillFlowTests.cs changed; no schema change.
- Actual regression rerun: **823 PASS / 69 SKIP / 0 FAIL**. The 69 skipped infrastructure cases and the earlier 0-to-3 live-stack evidence were not rerun in this publication pass.
- No push, PR, deployment or migration yet. After separate push approval, the new PR is intended to target the Gate F branch (PR #53), with no base change. Post-commit event publication still has the crash gap documented in the handoff.
