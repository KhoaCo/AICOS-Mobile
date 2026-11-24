# T10 — Đóng phiên không thu tiền sau khi hủy hết (24/11/2026)

Trạng thái: **code, test, triển khai và thử trên máy thật đều xong.** Ảnh mới của Payments và Ordering chạy trên Docker local (mục 5b), cờ T10 đã **BẬT** theo yêu cầu của người dùng và phiên S01 đã đóng bằng tính năng này (mục 5c). PASS trên dữ liệu thật; PostgreSQL đua/kill, Kitchen offline vẫn NOT RUN.

## 1. Vấn đề

Sau khi hủy hết đơn của một phiên (ví dụ bàn S01), phiên vẫn `Open`. Nút đóng phiên đi qua `SessionBillCloser.CloseAsync`, đòi một Bill đã thanh toán có chứng từ (`session_checkouts` ở trạng thái Paid + Payments xác nhận), nên phiên không có tiền không bao giờ đóng được (`billing.not_settled`). Đây là blocker T10 trong kế hoạch bàn giao.

## 2. Thiết kế đã được người dùng duyệt

Cho phép đóng chỉ khi **tất cả** đúng; Thu ngân và Quản lý đều dùng được (người dùng chọn):

1. Phiên đang mở, có ít nhất 1 đơn, **mọi đơn đều `Cancelled`** và mỗi đơn có bản ghi hủy `COMPLETED` (đã đi qua luồng hủy an toàn); không có hủy đang chờ.
2. Không đơn nào đã thu/hoàn tiền (`PaymentStatus` luôn `Unpaid`, `RefundedAmount` = 0).
3. Ordering không có `session_checkouts` cho phiên.
4. **Payments xác nhận** không có Bill, lượt thu hay Payment nào cho phiên/đơn (lệnh đọc mới giữa hai dịch vụ, xác thực khóa máy). Không trả lời được = từ chối.
5. Có lý do 5–250 ký tự; tài khoản được đọc lại từ Identity (như giảm giá), vai `BrandAdmin/BranchManager/Cashier`.
6. Kết quả: phiên `Closed` (`CloseReason=Staff`), phát sự kiện đóng phiên như đóng thường. **Không tạo Payment 0đ, không tạo Bill, không giả PAID.**

Đóng dưới khóa phiên-bàn (`TableSessionLock`) và kiểm lại toàn bộ trong khóa.

## 3. Thay đổi

**Backend** (worktree `be/payment-main-integration-20261119`, chưa commit):

- `src/BuildingBlocks/AICOS.Contracts/Billing/SessionNoCharge.cs` (mới): `NoMoneyCheckRequest`, `NoMoneyCheckResult`.
- Payments `Features/SessionBilling/SessionBillEndpoints.cs`: `POST /internal/session-billing/sessions/{id}/no-money` (chỉ đọc, khóa máy).
- Ordering `Features/SessionBilling/BillSettlementClient.cs`: thêm `NoMoneyAsync` (lỗi mạng = `null` = từ chối).
- Ordering `Features/SessionBilling/SessionNoChargeEndpoints.cs` (mới): `GET` và `POST /api/v1/orders/qr/sessions/{id}/no-charge-close`. `GET` trả `{sessionId, branchId, tableCode, eligible, reasons[]}`; `POST` nhận `{reason}`.
- Ordering `Program.cs`, `appsettings.json`: đăng ký và cờ `SessionNoChargeClose:Enabled=false`. Endpoint trả `503` nếu cờ tắt, hoặc thiếu `SessionBilling` machine auth, hoặc thiếu `OrderCancellation` Enabled+Guard.
- Test: `tests/AICOS.Services.IntegrationTests/SessionNoChargeCloseTests.cs` (8 test), `SessionBillHarness.cs` (cờ + cầu nối `NoMoneyAsync` + công tắc `PaymentsUnreachable`).

**Mobile** (chưa commit):

- `lib/models/session_no_charge_close.dart`, `lib/widgets/billing/no_charge_close_card.dart` (mới), `lib/repositories/main_operations_repository.dart` (`noChargeClose`, `closeNoCharge`), `lib/screens/session_bill_detail_screen.dart` (chèn thẻ).
- Thẻ **chỉ hiện** khi Backend báo đủ điều kiện (503/404/không rõ = ẩn). Nút "Đóng phiên không thu tiền" mở hộp xác nhận với lý do chọn nhanh (Khách đổi ý / Nhầm đơn hoặc đơn thử / Khách rời đi) hoặc tự gõ; xác nhận chỉ bật khi lý do ≥ 5 ký tự. Mobile tự kiểm lại điều kiện ngay trước khi gửi.
- Test: `test/session_no_charge_close_test.dart` (8 test).

## 4. Kết quả kiểm thử

| Bộ | Kết quả | Loại |
| --- | --- | --- |
| Backend `SessionNoChargeCloseTests` | **8 PASS** (đóng được khi đủ điều kiện và không tạo Bill/Payment; còn đơn sống; Bill mồ côi trong Payments; Payments không liên lạc được; hủy đang chờ; lý do thiếu/ngắn; cờ tắt = 503) | HTTP + EF InMemory, Identity/transport là double, **không** phải PostgreSQL/Gateway |
| Backend `AICOS.Services.IntegrationTests` đầy đủ | **764 PASS / 69 SKIP / 0 FAIL** (trước 756; +8 mới) | InMemory; 69 SKIP là PostgreSQL/Redis opt-in |
| Mobile `session_no_charge_close_test.dart` | **8 PASS** | MockClient/widget |
| Mobile test màn hóa đơn + menu bàn + tích hợp Bill | cùng lượt **45 PASS** | MockClient/widget |
| Analyzer Mobile | **0 issues** (đã sửa một cảnh báo: `MainBackendException` là con của `AuthenticationException`, đổi thứ tự bắt lỗi) | |

NOT RUN: PostgreSQL (đua đóng phiên với thêm đơn/thanh toán đúng lúc, mất ACK, kill tiến trình), Gateway/điện thoại thật, Kitchen offline lúc hủy rồi đóng. Không chạy full suite Flutter.

## 5. Chưa triển khai và vì sao (cần người dùng quyết)

Triển khai cần build lại ảnh Ordering và Payments rồi tạo lại container. Mình đo độ lệch so với ảnh đang chạy:

- **Ordering:** ảnh `crud-20261123-9b303f8d` (build 23/11) chỉ lệch 2 file (`AprioriClient.cs`, `AprioriMineJob.cs`, +9 dòng) cộng thay đổi của T10. Rủi ro thấp.
- **Payments:** ảnh đang chạy build từ commit `de7e011` (19/11). Mã hiện tại lệch **28 file, +753/−46 dòng** từ 6 commit: kiểm tra tài khoản thu ngân trước khi thu tiền mặt (`CashActorFilter`: đòi đã đổi mật khẩu lần đầu, là nguyên nhân smoke test CI fail), chặn mở ca thu ngân, phục hồi QR mang về, giảm giá có lịch sử, chuẩn bị smoke... Build lại Payments từ HEAD sẽ **đưa cả các thay đổi này vào Payments đang chạy thật**, không chỉ T10. Đây là mã của PR #50 (764 test đạt) nhưng chưa từng chạy trên stack thật này.
- Ordering mới + Payments cũ: lệnh `no-money` bên Payments trả 404, Ordering coi là "không xác minh được" nên **luôn từ chối** (an toàn nhưng tính năng không dùng được).

Lựa chọn:

1. **Triển khai cả hai** (Payments từ HEAD), cờ T10 vẫn tắt cho đến khi bật riêng; có backup, container cũ giữ lại, kiểm tra sau từng bước (cách đã dùng hôm nay). Chấp nhận kéo theo các thay đổi Payments ở trên.
2. **Chưa triển khai**: để T10 nằm trong source cho tới khi PR #50 được merge và triển khai trọn vẹn (khi đó T10 đi cùng).
3. Triển khai Payments bằng bản build **chỉ chứa lệnh `no-money`** trên nền mã ảnh cũ (cherry-pick vào `de7e011`): giữ nguyên hành vi hiện tại của Payments nhưng cần dựng worktree riêng, không có test Payments toàn cục cho nhánh đó.

## 5b. Đã triển khai (người dùng chọn "Triển khai cả hai")

| Bước | Kết quả |
| --- | --- |
| Backup | `pg_dump -Fc` `aicos_ordering`, `aicos_payment`, `aicos_kitchen`, `aicos_reporting` ra `D:\ki9\sep490\backups\nocharge-deploy-*\` (ngoài Git, header PGDMP hợp lệ) |
| Build ảnh | `aicos-main/payment:nocharge-20261124-2401be4d` (`sha256:8ed690f9…`) và `aicos-main/order:nocharge-20261124-2401be4d` (`sha256:e2657eae…`) từ worktree tích hợp (HEAD `ba68a28` + thay đổi T10 chưa commit). Build bằng `docker/Dockerfile.dotnet`, chưa chạy gì |
| Payments | Tạo lại cùng cấu hình, chỉ đổi ảnh (`40a6e7af…` → `8ed690f9…`); script kiểm tương đương cấu hình trước khi start (không biến env nào khác đổi) |
| Ordering | Tạo lại cùng cấu hình, đổi ảnh (`73273c24…` → `e2657eae…`) và thêm **`SessionNoChargeClose__Enabled=false`** (rõ ràng) |
| Container cũ giữ lại (dừng) để quay lại | `aicos-main-payment-before-nocharge-image-69deb8f4`, `aicos-main-order-before-nocharge-image-ed64baf8` |
| Kiểm sau triển khai | Ordering, Payments, Kitchen, Reporting **0 cảnh báo/lỗi**; Gateway live 200, `orders`/`payments`/`reporting` không token → 401; lệnh `no-money` của Payments có mặt (không khóa → 401, không phải 404); endpoint `no-charge-close` không token → 401. **Mọi bộ đếm giống hệt trước** (đơn 20, phiên mở 2, outbox admission 20, Bill 8, Payment 4, `collection_facts` 12, outbox thu tiền chưa giao 0) và 16 dòng admission `NEEDS_REVIEW` cũ vẫn đứng yên (tổng lần thử 72). Cờ giữ nguyên: Payments dispatcher thu tiền + chuyển bàn ON; Ordering admission Capture/Dispatcher ON, Reconciliation OFF, chuyển bàn ON, hủy đơn/giảm giá ON |
| Hành vi mới kéo theo từ ảnh Payments (28 file) | Kiểm tra thu ngân trước khi thu tiền mặt (`CashActorFilter`): cả **4 tài khoản Thu ngân thật đều `must_change_password=false`** nên không bị chặn. 1 tài khoản BrandAdmin còn `must_change_password=true`: nếu dùng nó thu tiền mặt sẽ bị 403 `cashier.actor_changed` đến khi đổi mật khẩu. Chưa thử thu tiền thật (không có giao dịch tiền trong lượt này) |

Hoàn tác: dừng và xóa `aicos-main-payment` / `aicos-main-order`, đổi tên bản cũ về tên gốc (`docker rename ...`) rồi `docker start`. DB không đổi nên không cần restore.

NOT RUN sau triển khai: thu tiền mặt/QR thật trên Payments mới, đóng phiên bằng tính năng T10 (cờ đang tắt), Kitchen offline.

## 5c. Đã bật cờ, cài app và đóng phiên S01 trên máy thật (PASS)

| Bước | Kết quả |
| --- | --- |
| Bật cờ | Tạo lại Ordering (cùng ảnh, chỉ đổi `SessionNoChargeClose__Enabled` `false → true`; container trước đó giữ lại: `aicos-main-order-before-nocharge-on-23acb120`). 0 cảnh báo; Gateway 200; endpoint không token → 401; bộ đếm DB giống hệt |
| Điều kiện của S01 trước khi đóng (đọc DB) | 1 đơn, 1 `Cancelled`, 0 đơn sống, 1 bản ghi hủy `COMPLETED`, Payments không có Bill/Payment cho phiên |
| Cài app | `run-local.ps1` bản có thẻ mới; người dùng đăng nhập lại tài khoản thật |
| **Đóng phiên (người dùng bấm "Đóng phiên không thu tiền", chọn lý do "Khách rời đi", "Xác nhận đóng")** | Phiên S01 `Closed` lúc 04:43:13 UTC, `close_reason=Staff`, `updated_by` là tài khoản người dùng. Log Ordering ghi: `Session 4abff652… (table S01) closed without charge by <user>. Reason: Khách rời đi`. Chỉ còn phiên S03 mở |
| Không có tiền phát sinh | `session_bills` cho phiên = 0, Payment cho đơn = 0; tổng bộ đếm không đổi (đơn 20, outbox 20, Bill 8, Payment 4, `collection_facts` 12) |
| Giao diện sau khi đóng (ảnh chụp lúc 18:35 sau khi Docker được bật lại) | Sơ đồ bàn: S01 "TRỐNG" với nút "+ Tạo đơn", S03 "CÓ KHÁCH", "Đang phục vụ: 1 bàn", "Có khách (1)". Chưa mở lại màn hóa đơn của S01 để xem riêng thẻ. Dịch vụ Table vẫn báo bàn `Available` (luôn như vậy; app lấy trạng thái từ phiên) |

Rollback tính năng: đặt `SessionNoChargeClose__Enabled=false` (tạo lại Ordering). Phiên đã đóng không mở lại được và không cần: không có tiền nào bị ảnh hưởng.

## 6. Lệch so với thiết kế ban đầu

- **Lý do đóng phiên chưa được lưu bền vững trong DB**, chỉ nằm ở log có cấu trúc (`SessionNoChargeClose`: phiên, bàn, người đóng, lý do) và `updated_by` của phiên. Lưu có thể truy vấn cần thêm cột hoặc bảng: thay đổi schema cần gate SQL riêng, chưa làm. `CloseReason` giữ `Staff` để các nơi nhận sự kiện đóng phiên không gặp giá trị lạ.
- Bill mồ côi trong Payments (có `session_bills` nhưng Ordering không có checkout) bị coi là "đã có thao tác tiền" và chặn. Hiện trạng thật: tối nay stack TEST từng có một Bill UNPAID mồ côi (đã xóa cùng stack). Phiên S01 thật không có Bill trong Payments.
