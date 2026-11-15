# Ca thu ngân và đối soát khoản thu — 2026-11-14

Cập nhật 15/11: Mobile đọc precheck từ Payments trước form Cash; thiếu ca sẽ điều hướng mở ca và kiểm tra lại khi quay về. Backend vẫn xác minh tài khoản hiện tại/ca khi ghi tiền. Xem [CASH_PRECHECK.md](CASH_PRECHECK.md); không thay chính sách QR hoặc schema.

## Luồng đã triển khai

Home API Mode có mục **Ca thu ngân** cho CASHIER/Manager. Chi nhánh lấy từ lựa chọn theo quyền trên Home; không dùng ca demo hoặc ca chấm công để thu tiền.

- Chưa mở ca: nhập tiền đầu ca, ghi chú và xác nhận. Giờ mở/người mở do Backend xác định.
- Ca đang mở: tiền đầu ca, Cash đã xác nhận, tiền mặt dự kiến, số giao dịch, xem khoản thu và kết ca.
- Kết ca: đọc lại Backend, nhập tiền kiểm đếm, hiển thị thừa/thiếu, yêu cầu ghi chú khi lệch và xác nhận kiểm đếm. Backend tính lại dưới khóa; có Cash mới thì version thay đổi, yêu cầu cũ bị từ chối 409.
- Lịch sử ca: lọc trạng thái và từ ngày; tối đa 100 ca. Manager xem ca trong chi nhánh, số kiểm đếm và ghi chú, không sửa lịch sử hoặc đóng thay két của người khác.
- Khoản thu chi nhánh: đọc Reporting mới, chỉ giao dịch xác nhận; QR PENDING/FAILED không cộng. Tên nhân viên dùng Identity display-names hiện có khi có quyền, không đoán tên từ ID.

## Chính sách đã chốt và giới hạn

- **Mặc định không bắt buộc mở ca trước khi thu tiền.** `CashierShifts:RequireOpenForCash=false` giữ hành vi này; khoản thu ngoài ca không bị gán ngược. Khi cờ bật, Backend yêu cầu đúng ca OPEN/actor/branch dưới khóa giao dịch; Mobile không tự quyết định cờ. Chỉ bật trong test của task validation, chưa bật vận hành.
- **QR chưa phân bổ vào ca**, báo cáo riêng theo chi nhánh. `qrCollected=null` tại ca là chưa phân bổ, không phải 0đ; UI không cộng QR vào tiền két.
- Cash đầu ca + Cash xác nhận = tiền mặt dự kiến. Refund/chi ra chưa có hợp đồng phân bổ vào ca mới: Backend chặn kết ca liên quan, không tự trừ tiền hoặc tạo giao dịch bù.
- Ca đóng giữ số dự kiến/kiểm đếm đã chốt. Khoản thu phục hồi đánh dấu `recovered`, không gán ngược vào ca cũ.
- Bill có cờ cần đối soát sẽ chặn kết ca liên quan. Worker giữ receipt chưa ACK để retry cả khi HTTP timeout; giao diện hiển thị số giao dịch đang chờ Reporting khi có dữ liệu.
- Quy trình Manager duyệt/xử lý chênh lệch chưa được chốt: hiện xem xét đọc, chưa tạo trạng thái hay API phê duyệt giả.
- Tổng tiền thu không phải doanh thu thuần. API collection mới tách khỏi báo cáo gross/net theo order cũ; không cộng cả hai nguồn để làm báo cáo khớp.

## File Mobile

- `lib/repositories/main_cashier_shift_repository.dart`: API ca, scope, quyền, tên nhân viên, single-flight, actor/key/body cho retry.
- `lib/screens/main_cashier_shift_screen.dart`: state, tải lại, điều phối mở/kết ca, lịch sử và giao dịch.
- `lib/widgets/billing/cashier_shift_money_form.dart`: nhập/kiểm đếm tiền và ghi chú.
- `lib/widgets/billing/cashier_shift_summary.dart`: thông tin và số liệu ca.
- `lib/widgets/home/main_home_view.dart`, `lib/screens/main_staff_screen.dart`: điều hướng từ Home, giữ Demo Mode nguyên trạng.
- `test/cashier_shift_test.dart`: HTTP mock, quyền, scope, retry và responsive.
- `test/session_bill_live_stack_test.dart`: thêm kiểm tra ca/receipt qua Gateway thật, chỉ khi runner truyền môi trường test cô lập.

## API thực tế

| API dưới `/api/v1` | Mục đích |
| --- | --- |
| POST `/payments/cashier-shifts` | Mở ca, Idempotency-Key, branch theo quyền |
| GET `/payments/cashier-shifts?branchId=...&status=...&from=...` | Ca của mình hoặc ca chi nhánh theo quyền Manager |
| GET `/payments/cashier-shifts/{id}` | Snapshot ca, version và điều kiện kết |
| GET `/payments/cashier-shifts/{id}/transactions` | Chỉ receipt xác nhận đúng ca |
| POST `/payments/cashier-shifts/{id}/close` | Số kiểm đếm/ghi chú/version, không tự sửa ledger |
| GET `/reporting/collections?branchId=...` | Khoản thu Cash/QR theo chi nhánh, không phải net sales |

Không phát sinh POST khi mở lại màn hình. Lỗi timeout giữ nguyên yêu cầu cũ; giao diện chặn lệnh mới đến khi xác minh/retry. 403/409/503 có thông báo riêng. Tính năng chưa được bật Backend thì UI báo chưa khả dụng.

## Database và vận hành

Backend thêm hai EF migration additive, ba bảng: `payment.cashier_shifts`, `payment.collection_outbox`, `reporting.collection_facts`. Không phải bảng chấm công/tiền lương Workforce. Không có FK hoặc truy cập database xuyên service.

SQL preflight/expand/GRANT/rollback/checksum nằm tại `AICOS-BE/docs/migrations/cashier-shifts/`. Các script chưa được duyệt chạy trên DB vận hành. Rollback có dữ liệu bị từ chối, cần giữ ledger và xử lý forward/restore riêng.

Task không thay runtime vận hành, bật feature, migration DB chính, secrets, deploy hoặc commit/push. QR ngân hàng thật, máy in thật và thao tác thiết bị thật chưa kiểm thử trong task này.

Kết quả test cuối cùng ghi trong `IMPLEMENTATION_LOG.md`; bằng chứng E2E ở `AICOS-BE/docs/CASHIER_SHIFT_STACK_TEST_EVIDENCE.json`. Các test mock không được gọi là PostgreSQL E2E.

Kết quả cuối: Flutter **326 PASS, 2 SKIP**, analyzer **0 issues**; Backend **555 PASS, 51 SKIP**; 8 test UI/repository ca PASS, 2 test Flutter HTTP thật PASS trong stack cô lập. E2E **37 nhóm PASS, 1 BLOCKED**: khoản thu **210.000đ** đã khớp Reporting collections mới; gross legacy vẫn 0 vì chưa duyệt phân bổ doanh thu, không dùng tổng thu thay doanh thu thuần. Không còn container của lượt test cô lập này.

## Kiểm chứng Dashboard mới — 15/11/2026

Kết quả mới và phân biệt test doubles/HTTP thật được ghi trong [CASHIER_DASHBOARD_E2E_VALIDATION.md](CASHIER_DASHBOARD_E2E_VALIDATION.md). Backend thêm cờ yêu cầu ca OPEN mặc định OFF, không đổi schema hoặc endpoint. Mobile dịch hai mã `cashier.open_shift_required`/`cashier.shift_unavailable`. Không cộng QR vào két, không đổi ca đã đóng hoặc quyết định refund/Manager policy. Các số liệu ở phần kết quả cũ phía trên được giữ như lịch sử, không phải kết quả mới nhất.

Lượt tiếp theo đã thực hiện mở/kết ca qua chính form Flutter, Cash, PostgreSQL stale-version 409, retry và reload lịch sử: **53 nhóm PASS, 3 BLOCKED**, Flutter **347 PASS, 6 SKIP**, analyzer **0 issues**. Xem [CASHIER_SHIFT_UI_E2E.md](CASHIER_SHIFT_UI_E2E.md). Không thay code nghiệp vụ hoặc bật feature vận hành.
