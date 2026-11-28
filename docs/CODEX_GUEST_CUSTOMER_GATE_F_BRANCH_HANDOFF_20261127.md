# Bàn giao Codex — nhánh Backend cho Gate F (27/11/2026)

Claude **không** commit/push. Việc cần Codex: tạo nhánh publish Backend cho Gate F từ đúng nền, rồi commit. Kế hoạch đầy đủ: `docs/GUEST_CUSTOMER_GATE_F_ROLLOUT_PLAN_20261127.md`.

## Nền và nội dung nhánh

- Tạo nhánh `be/guest-qr-gate-f-20261127` từ **`be/line-cancel-publish-20261124` (`c20a77e`)** — **không** phải `origin/main`, **không** phải cây WIP `D:\ki9\sep490\Sep490\AICOS-BE` (lý do: DB `aicos-main` đã áp `OrderingLineCancellation`, chỉ có ở nhánh này; image Ordering đang chạy được build từ chính `c20a77e`, xem mục 0 của kế hoạch).
- Cherry-pick hai commit Gate C: `c502939` rồi `9e11f90` (nhánh `be/guest-qr-gate-c-20261125`). Patch tương đương: `be-guest-qr-gate-c-20261125.patch` trong thư mục ghi chú phiên; đã áp sạch lên `c20a77e`.
- Thêm một file mới: `scripts/Deploy-LocalGuestQr.mjs` (bản copy ở thư mục ghi chú phiên: `Deploy-LocalGuestQr.mjs`). Đây là công cụ triển khai cục bộ theo từng phase, mặc định `--phase plan` chỉ đọc.

Worktree đã dựng sẵn mọi thứ (chưa commit): `C:\Users\ASUS\AppData\Local\Temp\aicos-gatef-check-20261127` (detached tại `c20a77e`, đã áp patch Gate C, có script). Có thể commit thẳng từ đó (tạo nhánh ở đó) hoặc cherry-pick như trên.

Gợi ý commit: giữ hai commit Gate C như đã có (replay-safe checkout; `GuestBillLater` + migration), thêm commit thứ ba `chore(ordering): local guest-QR rollout script (plan/backup/migrate/deploy/enable/rollback)`.

## Kiểm tra đã làm trên đúng nội dung này

- Build + toàn bộ `dotnet test tests/AICOS.Services.IntegrationTests/...`: **820 PASS / 69 SKIP / 0 FAIL**; riêng QR: 72 PASS.
- `dotnet ef migrations has-pending-model-changes`: không thay đổi; SQL migration chỉ gồm một `ALTER TABLE ordering.orders ADD guest_bill_later boolean NOT NULL DEFAULT FALSE` + một dòng lịch sử.
- Image đã build từ nội dung này: `aicos-main/order:guestqr-20261127-c20a77e-pe0fcc58` (chưa chạy container nào từ nó). Nếu commit không đổi nội dung thì không cần build lại; chỉ cần `docker tag` thêm theo hash commit nếu muốn.

## Lưu ý

1. **Không** áp migration, **không** chạy script phase nào ngoài `plan` khi commit. Việc triển khai chỉ làm sau khi người dùng duyệt từng Phase.
2. Cây WIP `AICOS-BE` có sửa cùng `Order.cs`, `OrderingDbContext.cs` và snapshot (cùng `UnitSessionTransferV2` chưa commit): đừng hợp nhất nhánh này vào đó mà không tạo lại snapshot.
3. CRLF/LF: Git sẽ cảnh báo, bình thường.
