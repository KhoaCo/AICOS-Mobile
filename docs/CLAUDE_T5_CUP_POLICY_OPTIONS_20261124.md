# T5 — Phục vụ từng ly (CupV1) và nhiều nhân viên: chính sách để duyệt (24/11/2026)

Trạng thái: **người dùng đã duyệt (24/11/2026) đúng các đề xuất mặc định ở mục 3**: (1) TTL 300 giây, gia hạn tay khi còn ≤ 60 giây, không tự gia hạn; (2) chỉ BranchManager/BrandAdmin xử lý ly quá hạn, bắt buộc lý do + bằng chứng, "chưa rõ" không được đánh dấu đã giao; (3) danh tính hệ thống cố định cho worker; (4) đóng phiên Dine-in theo phương án A (đã trả hợp lệ VÀ mọi ly đã giao, quản lý đóng kèm lý do khi ly thất lạc); (5) thử ở 1 chi nhánh, chỉ POS Dine-in, QR/mang về giữ WholeOrder; (6) chuyển bàn chỉ khi không có ly `Reserved/Carrying`; (7) lưu ý định chưa chắc chắn qua lần tắt app. **Chưa đổi database/flag nào; các cờ Cup vẫn TẮT.** Tiến độ code ở mục 5. Nguồn đã đọc: Backend `CUP_SERVING_CONDITIONAL_APPROVAL_REVIEW.md`, `CUP_SERVING_V2_IMPLEMENTATION.md`, Mobile `SERVING_MULTI_STAFF_AND_RECOVERY_DESIGN.md`, và source Kitchen/Ordering.

## 1. Hiện trạng (kiểm trên source và Docker local)

- **Đã có trong source, test InMemory + PostgreSQL cô lập, mọi cờ TẮT:** `cup_tasks`, `cup_claims`, `cup_operations` (sổ ghi bất biến, vừa audit vừa replay), outbox; admission v2, projection sang Ordering, API `GET cups`, `start/ready` (Barista/Manager), `claim/renew/release/pickup/serve` (Cashier/Manager, đúng chủ sở hữu, `Idempotency-Key`, fence/version), và panel Cup trong chi tiết đơn của Mobile.
- **Đang chạy thật:** `CupServing__*` đều `false` ở cả Ordering và Kitchen; `kitchen.cup_tasks` có **0 dòng**. Chưa có đơn CupV1 nào.
- **Bất biến đã giữ:** hết hạn **không** tự nhả ly; chỉ chuyển claim sang `Overdue` và ly sang `Review`, chặn gia hạn/giao/nhận ngay khi quá hạn. Release chỉ khi `Reserved` + đúng chủ + xác nhận đang ở Bar. Không có endpoint Manager ghi đè.
- **Chưa có, chờ chính sách:** thời hạn (TTL), nhịp gia hạn, Manager xử lý ly quá hạn (resolve / reassign / reprepare), danh tính hệ thống cho worker quá hạn, đóng phiên Dine-in theo nghĩa vụ ly, chuyển bàn khi ly đang mang, chọn đơn nào thành CupV1.
- **Code chỉ có một `CupServing:LeaseSeconds` duy nhất** cho cả claim lẫn renew (`LeasePolicyApproved` + `LeaseSeconds > 0`, nếu không Claim/Renew trả 503). Muốn TTL khác nhau theo trạng thái thì phải sửa code.
- Phụ thuộc: hủy cả đơn và hủy bớt món (T7) đều từ chối đơn CupV1 (`order.cup_cancellation_required`); hủy theo CupId và T6 chỉ làm được sau T5.

## 2. Phần việc sau khi duyệt (chưa làm)

1. Cấu hình TTL + màn đếm ngược/gia hạn trên Mobile. 2. API Manager resolve/reassign/reprepare + sổ audit. 3. Danh tính hệ thống + worker quá hạn. 4. Chặn đóng phiên Dine-in theo nghĩa vụ ly ở **mọi** đường đóng (tay, đã trả, hết hạn nhàn rỗi). 5. Quy tắc chuyển bàn khi có ly đang giữ. 6. Lưu ý định thao tác chưa chắc chắn qua lần tắt app. 7. Test PostgreSQL/Redis/Gateway/Mobile cô lập (kill process, mất ACK, hai nhân viên). 8. Rollout là các cổng duyệt riêng: SQL 4+2 bảng + ACL, khóa máy, cờ theo thứ tự, backup/rollback.

## 3. Các điểm chính sách cần quyết (đề xuất mặc định kèm lý do)

| # | Quyết định | Đề xuất (mặc định) | Phương án khác |
| --- | --- | --- | --- |
| 1 | **TTL và nhịp gia hạn** | Một TTL **300 giây (5 phút)** cho mỗi lần nhận ly và mỗi lần gia hạn; nhân viên **gia hạn thủ công** khi còn ≤ 60 giây (Mobile hiện đếm ngược + nút "Gia hạn"); **không tự gia hạn ngầm**. Hết hạn chỉ đánh dấu quá hạn để người kiểm tra, không nhả ly | 120 giây (chặt, phải gia hạn nhiều hơn); 600 giây (lỏng, sót ly lâu hơn mới bị phát hiện). Tự gia hạn ngầm không khuyến nghị vì che mất ly bị bỏ quên |
| 2 | **Quản lý xử lý ly quá hạn/Review** | Chỉ **BranchManager/BrandAdmin** (Cashier không). Ba hành động: **xác nhận đã giao**, **giao cho nhân viên khác**, **pha lại**. Mỗi hành động bắt buộc lý do 5–250 ký tự + **bằng chứng chọn từ danh sách cố định** (thấy khách đã nhận / khách xác nhận / ly đổ hỏng hoặc mất / chưa rõ). Ghi một dòng bất biến vào sổ; **bằng chứng "chưa rõ" không được đánh dấu đã giao**, chỉ được pha lại hoặc giữ nguyên | Cho Cashier tự xử lý (dễ hơn nhưng yếu kiểm soát); không có quyền Manager (ly quá hạn kẹt mãi) |
| 3 | **Danh tính hệ thống cho worker quá hạn** | Một **principal hệ thống cố định** (loại SYSTEM) ghi vào sổ, không bao giờ đóng vai nhân viên | Dùng tài khoản Manager đại diện (sai sự thật audit, không khuyến nghị) |
| 4 | **Đóng phiên Dine-in khi có ly** | **Phương án A:** phiên chỉ đóng khi **đã thanh toán hợp lệ VÀ mọi ly đã giao** (bằng chứng còn mới); thiếu/cũ bằng chứng thì giữ mở. Quản lý có thể đóng kèm lý do khi ly ở trạng thái Review/mất, ghi lại. Áp dụng cho **mọi** đường đóng (tay, sau thanh toán, hết hạn nhàn rỗi) dùng chung một khóa phiên | **C:** không bật CupV1 cho Dine-in, chỉ dùng cho Takeaway (an toàn nhưng không phủ luồng chính); **B:** tách "chỗ ngồi" khỏi phiên tài chính (kiến trúc lớn, không phải MVP) |
| 5 | **Đơn nào thành CupV1 (phạm vi thử)** | **Thử ở một chi nhánh** (Hồ Con Rùa), chỉ **đơn Dine-in do nhân viên tạo ở quầy (POS)**, bật bằng cờ theo chi nhánh, giờ thấp điểm. Đơn khách tự gọi qua QR và đơn mang về **giữ WholeOrder**. Tắt cờ là quay lui (ly đang chạy vẫn xử lý đến khi xong) | Chỉ Takeaway trước; hoặc bật cho mọi chi nhánh ngay (rủi ro cao) |
| 6 | Chuyển bàn khi có ly | Cho chuyển **chỉ khi không có ly nào đang `Reserved`/`Carrying`**; ngược lại chặn như hiện nay. Cần phiên bản vị trí để tem/ly hiện bàn mới | Giữ chặn hoàn toàn đến khi làm tiếp |
| 7 | Lần tắt app giữa chừng | Lưu ý định thao tác chưa chắc chắn trên máy, gắn với tài khoản; mở lại hiện **"Kiểm tra lại"**, **không tự gửi lại** | Giữ trong bộ nhớ như hiện nay (mất khi tắt app) |

Các điểm 6 và 7 là mặc định hợp lý; chỉ cần nói nếu bạn muốn đổi.

## 5. Đã làm theo chính sách được duyệt (source + test; cờ Cup vẫn TẮT, chưa áp gì vào database, chưa build ảnh)

**Phát hiện khi đọc code:** quy tắc đóng phiên **A đã được Backend thực thi sẵn** trong mô hình Session Bill: `SessionBillCloser` chỉ cho đóng khi proof thanh toán khớp và mọi ly của đơn CupV1 đã giao (`Served == Total`, `Review == 0`, có bằng chứng hoàn tất) và kiểm lại dưới khóa bàn; đóng tay kiểu cũ bị từ chối ngay khi có đơn; hết hạn nhàn rỗi chỉ đóng phiên chưa có đơn nào. Phần còn thiếu chỉ là **lối thoát cho quản lý** khi có ly thất lạc: nay là hành động xử lý bên dưới (xác nhận đã giao hoặc pha lại rồi giao), không cần đường đóng phiên riêng.

**Backend (Kitchen), không đổi schema:**

- `CupAction` thêm `Resolve` (đã giao), `Reassign` (giao nhân viên khác), `Reprepare` (pha lại), qua cùng đơn vị giao dịch, khóa đơn, `Idempotency-Key`, version/fence và sổ `cup_operations`. Route: `POST /api/v1/kitchen/cups/{id}/resolve|reassign|reprepare` (yêu cầu thêm `reason`, `evidence`, `targetUserId`).
- Chỉ `BranchManager/BrandAdmin`; lý do 5–250 ký tự; bằng chứng theo hành động: `Resolve` ← `SeenServed|CustomerConfirmed`; `Reassign` ← `StillAtBar` (+ `targetUserId`); `Reprepare` ← `LostOrSpilled|Unknown`. **"Unknown" không thể thành "đã giao".** Chỉ áp dụng khi custody đã hết hạn hoặc đang Review (`serving.not_overdue` nếu còn hiệu lực).
- Hiệu ứng: claim cũ kết thúc `Overridden` (không phải serve của chủ cũ); `Resolve` → Served (ServedBy = quản lý); `Reassign` → claim mới `Reserved` cho người khác, fence tăng, chủ cũ bị chặn; `Reprepare` → chu kỳ pha mới (`PreparationCycle+1`, Pending/Waiting), ticket không còn "sẵn sàng". Người trả lời, lý do, bằng chứng nằm trong dòng sổ bất biến; replay trả đúng kết quả cũ.
- Hash/kết quả của lệnh cũ **không đổi** (trường mới bỏ khi rỗng).
- **Worker quá hạn** `CupOverdueWorker` (cờ `CupServing:OverdueWorkerEnabled`, mặc định tắt): đánh dấu claim hết hạn thành `Overdue`/ly `Review` với danh tính hệ thống cố định `5a5e0000-0000-4000-8000-00000000c0de` (`CupSystem.PrincipalId`), idempotent theo claim, đẩy snapshot Review sang Ordering; **không bao giờ nhả, giao lại hay giao**.
- Đối chiếu ràng buộc bảng bằng cách đọc code: `ck_cup_task_*`, `ck_cup_claim_*` (kể cả `Overridden`), `ck_cup_operation_*` đều thỏa; **chưa chạy trên PostgreSQL**.
- Giới hạn: Kitchen không tra được vai trò/chi nhánh của `targetUserId` (Identity ở dịch vụ khác); người nhận vẫn phải đăng nhập Cashier/Manager mới thao tác được, và quản lý giao lại được nếu chọn nhầm.
- Test `CupManagerResolutionTests` (10): Resolve có bằng chứng + sổ + replay; quyền, lý do và bằng chứng; không xử lý custody còn hiệu lực; Reassign (chủ cũ bị chặn, người mới tiếp tục được); Reassign cần người nhận và bằng chứng đúng; Reprepare (chu kỳ mới, ticket bỏ trạng thái sẵn sàng, Barista pha lại được); Reprepare "chưa rõ" không thành đã giao; sweeper đánh dấu đúng một lần bằng danh tính hệ thống, không nhả, quản lý vẫn xử lý được sau đó; sweeper bỏ qua claim còn hạn; lệnh cũ giữ nguyên hash/hình dạng kết quả. Chạy lặp 5 lần ổn định. Toàn bộ `AICOS.Services.IntegrationTests`: **806 PASS / 69 SKIP / 0 FAIL** (trước: 796). InMemory, **không phải PostgreSQL/Gateway E2E**. Lưu ý: lần chạy đầu của lớp test này bị treo một `testhost` và khóa file DLL (đã dừng tiến trình); không tái hiện trong 6 lần chạy sau.
- Cấu hình khi rollout (chưa đặt): `CupServing__LeasePolicyApproved=true`, `CupServing__LeaseSeconds=300`, `CupServing__OverdueWorkerEnabled=true`, cùng các cờ Cup khác theo thứ tự cổng đã duyệt.

**Mobile:**

- Thẻ ly: đếm ngược "Còn mm phút ss giây để giữ ly" cho người đang giữ; còn ≤ 60 giây thì cảnh báo "Sắp hết hạn" và nút **Gia hạn** được tô nổi; **Gia hạn cũng có khi đang mang ly** (trước chỉ khi vừa nhận); hết hạn thì nút bị khóa. Không tự gia hạn ngầm.
- Quản lý thấy nút **"Xử lý ly quá hạn"** trên ly Review/hết hạn (ẩn khi phiếu đang bị giữ hoặc đang chuyển bàn): bảng chọn "Đã giao khách" hoặc "Pha lại", bằng chứng theo danh sách cố định, lý do nhanh + ô nhập 5–250 ký tự; nút gửi chỉ bật khi đủ điều kiện; đổi hành động thì xóa bằng chứng đã chọn. Gửi một lệnh có khóa, cùng khóa/nội dung khi thử lại. Thu ngân/pha chế thấy "liên hệ quản lý".
- **Chưa có "Giao cho nhân viên khác" trên Mobile** vì app chưa có danh bạ nhân viên để chọn người nhận (Backend đã sẵn sàng).
- Test `main_cup_manager_test.dart` (15). Analyzer 0 issues; toàn bộ test Mobile **825 PASS / 10 SKIP / 0 FAIL** (trước: 810).

**Chưa làm:** chuyển bàn khi ly `Reserved/Carrying` (mặc định 6: hiện vẫn chặn như cũ; cần phiên bản vị trí xuyên dịch vụ), lưu ý định thao tác qua lần tắt app (mặc định 7), "Giao cho nhân viên khác" trên Mobile, test PostgreSQL/Redis/Gateway/Mobile E2E cô lập, và toàn bộ rollout (SQL 4+2 bảng + ACL, khóa máy, cờ, backup/rollback, thử ở một chi nhánh): đều là cổng duyệt riêng.

## 4. Không thay đổi trong mọi phương án

Không tự nhả ly khi quá hạn/mất mạng; không có đường ghi đè không audit; không sửa Payment/Bill; không tự bật cờ nào; hủy/ghép/chuyển món cho đơn Cup vẫn bị chặn đến khi có hợp đồng riêng.
