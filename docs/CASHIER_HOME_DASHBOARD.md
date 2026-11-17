# Cashier Home Dashboard — 15/11/2026

Checkpoint QR 17/11: runner cô lập mới **58 PASS/3 BLOCKED** bao gồm Flutter tạo/theo dõi QR, restart/callback trùng, đối soát Dashboard/Reporting/offline-recovery. Lượng thu fixture vẫn Cash 245.000đ + QR Mock 70.000đ; không phải số liệu vận hành. Không đổi UI/cách tính Dashboard hoặc bật feature chính. Xem `SESSION_QR_PAYMENT_PROGRESS.md`.

Cập nhật Mobile 17/11: đường vào Bill tiếp tục dùng màn hiện có, thêm trang thanh toán Cash/QR dùng chung; không thiết kế lại Dashboard hoặc sửa cách tính doanh thu. PAID lấy từ Backend, refresh các repository hiện có sau lệnh; chưa tự bật feature runtime hay worker để làm Dashboard có số. Xem `CASHIER_BILL_PAYMENT_UI.md` và `IMPLEMENTATION_LOG.md` cho test mới; checkpoint runtime bên dưới là lịch sử 16/11, không phải xác nhận runtime hôm nay.

Trạng thái 16/11 mới nhất: **Backend runtime khôi phục đủ 13 container**, giữ ID/image/config, Gateway **http://127.0.0.1:8081** route/negative auth PASS. Bốn dependency Gate B không restart, dữ liệu chín DB không đổi; 2 receipt Cash lịch sử **258.000đ** vẫn đồng bộ đủ ACK, hôm nay 16/11 **0đ** là đúng theo ngày nguồn. CashierShifts ON, dispatcher OFF, SessionBilling/worker khác OFF. Người dùng chọn **chỉ kiểm tra Backend**, chưa có authenticated Dashboard/Mobile E2E hoặc đăng nhập/JWT mới; phần Bill phiên vẫn có thể chưa khả dụng. Xem Backend docs/CASHIER_DASHBOARD_RUNTIME_RESTORED.md. Các checkpoint test phía dưới thuộc các bước trước, không phải kết quả chạy mới.

## Kiểm tra Backend local ngày 16/11/2026

Thông báo “Backend chưa cung cấp hoặc chưa bật tính năng này” hiện có bằng chứng **API chưa có trong image đang chạy**, không phải lỗi đường kết nối USB:

| Phần Dashboard | API qua Gateway | Kết quả thực tế |
| --- | --- | --- |
| Ca thu ngân | GET `/api/v1/payments/cashier-shifts` | Log Payments trả 404; OpenAPI image hiện tại không có route |
| Bill cần xử lý | GET `/api/v1/payments/bills?sessionId=...` | Log Payments trả 404; OpenAPI image hiện tại không có route |
| Tổng thu Cash/QR | GET `/api/v1/reporting/collections` | Log Reporting trả 404; OpenAPI image hiện tại không có route |

Gateway `/health/live` vẫn 200. Payments đang dùng image `aicos-main/payment:local`, Reporting `aicos-main/reporting:local`, Ordering `aicos-main/order:session-guard-20261112`. Tên tag `local` không chứng minh binary đã được build lại từ source mới. Không thấy cấu hình bật SessionBilling/CashierShifts trong environment hoặc appsettings các image đã đọc.

Audit trực tiếp bằng `BEGIN READ ONLY`, pin container `c014190eed2d`/cluster `7703616372368646182`:

- `aicos_payment.payment` còn thiếu `session_bills`, `session_bill_orders`, `session_bill_attempts`, `session_bill_events`, `cashier_shifts`, `collection_outbox`, `bill_split_plans`, `bill_split_operations`.
- `aicos_reporting.reporting` thiếu `collection_facts`.
- `aicos_ordering.ordering` còn thiếu `kitchen_admission_outbox`, `kitchen_admission_reconcile_state`, `fulfillment_receipts`, `order_fulfillment_projection`, `session_checkouts`, `table_transfer_operations`.
- Lịch sử tương ứng dừng ở Ordering `20261101173630_TableBillRequest`, Payments `20261021102642_ConstraintsAndIndexes`, Reporting `20261021151155_OrderFacts`. Đây là database Docker main mới, không phải PostgreSQL Windows `aicos_db`.

Chưa thể chỉ bật cờ hoặc thay image mới: phải review SQL delta/prerequisites, backup/restore và ACL theo `AICOS-BE/docs/LOCAL_PRECHECK_DEPLOYMENT_READINESS.md` trước; kiểm tra lại các cột/FK/index khi chuẩn bị rollout. Các bảng V2 không thuộc gói bật Dashboard mặc định. Không tự bổ sung Bill PAID hoặc replay các payments cũ để tạo số liệu.

Sau phê duyệt schema/quyền và rollout local riêng: cập nhật Backend phù hợp, giữ `MigrateOnStartup=false`, cấu hình Billing/collections keys an toàn, bật đúng tính năng rồi kiểm tra Dashboard bằng tài khoản Cashier hợp lệ. Kết quả E2E trong môi trường cô lập không thay thế bước triển khai này.

Lượt này chỉ kiểm tra cấu hình, OpenAPI, log HTTP và metadata database READ ONLY; không đổi business code, cờ, schema, dữ liệu, credentials hoặc restart/recreate container. Không đăng nhập hay gọi API thanh toán. Không chạy lại Flutter tests cho thay đổi Markdown; lượt kiểm tra kết nối ngay trước đó có analyzer 0 issues và 13 test đăng nhập/chi nhánh PASS.

Luồng Cash có bước precheck dùng chung trước form và hướng dẫn mở ca qua màn hiện có, không thay layout Dashboard. Xem [CASH_PRECHECK.md](CASH_PRECHECK.md) cho contract, revalidation và kết quả kiểm thử mới.

## Phạm vi

Triển khai Dashboard API Mode theo hình tham khảo bằng theme AICOS hiện có: nền kem, header nâu, card bo góc, font Be Vietnam Pro/Space Grotesk. Không đưa số tiền, ảnh nhân viên, mã ca hoặc Bill mẫu trong hình vào ứng dụng thật. Avatar dùng chữ đầu của tên đăng nhập; API chưa có mã nhân viên/ảnh đại diện nên không dùng UUID hoặc thông tin giả để thay thế.

Task Cup-Level Contract V2 trước đó được người dùng yêu cầu **để sau**. Giữ nguyên phần Backend đang viết dở, không reset/stash/xóa hoặc triển khai. Dashboard không phụ thuộc các contract V2 đó, không sửa Payment Ledger hoặc tạo Backend trong Mobile.

## Màn hình và navigation

- Cashier Home: thương hiệu, tên/email thu ngân, chi nhánh, thông báo/cá nhân; card ca hiện tại; khoản thu chi nhánh theo khoảng ngày; thao tác nhanh; Bill cần xử lý; hoạt động gần đây; pull-to-refresh, loading và lỗi theo từng section.
- Tổng quan thu ngân: lọc khoảng ngày tối đa 93 ngày, tổng Cash/QR/khác, donut chart vẽ bằng CustomPainter không thêm dependency; lọc hoạt động theo Cash/QR. Lọc hoạt động không thay đổi tổng thu của toàn bộ phương thức. Không tạo phần trăm tăng trưởng khi chưa có API so sánh.
- Tab Hóa đơn: danh sách Session Bill đã tải, tải thêm theo đợt sáu phiên, mở đúng Session Bill Detail hiện có. Giữ lối vào Đơn hàng & Phục vụ và đơn Mang về.
- Bottom navigation của tài khoản Counter: Trang chủ / Bàn / Hóa đơn / Ca thu ngân / Cá nhân. Nhân viên không có quyền Counter và Demo Mode giữ navigation cũ. Barista có quyền kiêm nhiệm vẫn có lối vào Quầy Barista.
- Tab ca tái sử dụng MainCashierShiftScreen và MainCashierShiftRepository, không tạo hệ thống ca/chấm công mới. Dashboard chỉ điều hướng mở/kết ca, không tự tạo hoặc xác nhận ca.
- Controller Dashboard thuộc MainStaffScreen, giữ phạm vi ngày và repository ca khi đổi tab. Đổi branch/actor tạo controller mới, dispose dữ liệu cũ; generation guard bỏ response cũ. Phiên hết hạn chỉ điều hướng đăng nhập một lần.
- Sau khi từ Bill/payment, Takeaway hoặc màn vận hành trở về, đọc lại Dashboard. Quay từ tab ca về Home cũng đọc lại số liệu. Refresh nền 15 giây của luồng vận hành được tái sử dụng; không gọi chồng khi Dashboard đang tải hoặc route bị che.

## API đã nối, không thêm endpoint Backend

| API dưới `/api/v1` | Nguồn dữ liệu và giới hạn |
| --- | --- |
| `/identity/auth/me`, `/identity/branches/{id}` và branches theo quyền | Tái sử dụng MainStaffController/Identity; không chuyển role hoặc đăng nhập lại |
| `/payments/cashier-shifts?branchId=...` | Ca OPEN/CLOSED, lọc đúng actor đang giữ két; Manager không dùng ca người khác làm ca hiện tại của mình |
| `/payments/cashier-shifts/{id}` và `/transactions` | Màn ca hiện có xử lý chi tiết/kiểm đếm, không thay bằng dữ liệu Dashboard |
| `/reporting/collections?branchId=...&from=...&to=...` | Khoản thu đã xác nhận theo chi nhánh; các tổng được Backend tính trên toàn khoảng ngày; tối đa 100 receipt gần đây |
| `/orders/qr/sessions?branchId=...` | Các phiên hiện tại; không dùng trường due để tự xác nhận trạng thái Bill |
| `/payments/bills?sessionId=...` | Payments là nguồn Bill/status/amount; tải tối đa sáu phiên mỗi đợt, không fetch toàn bộ Bill/historical payments khi mở Home |
| `/orders/staff/capabilities` | Chỉ mở shortcut chuyển bàn khi durableTableTransfer=true |
| `/orders/qr/transfers?branchId=...` | Chỉ đọc khi capability cho phép; audit chuyển bàn không được cộng vào tổng tiền |
| `/customers/staff/notifications` qua adapter hiện có | Bấm thông báo mới mở danh sách; không tạo badge có số giả |

Path thông báo chính xác được giữ trong MainOperationsRepository.notifications(), không nhân bản logic endpoint tại Dashboard. Các thao tác tài chính/open/close ca vẫn đi qua màn hình/repository hiện có và yêu cầu người dùng xác nhận.

## Quy tắc dữ liệu

- Két đầu ca + Cash của chính ca = tiền mặt dự kiến trong két. QR không được cộng vào ca hoặc gán cho người tạo QR.
- Summary và chart là **khoản thu chi nhánh trong khoảng ngày đang ghi trên card**, không gọi là lợi nhuận, doanh thu thuần hoặc tổng thu của ca. Ngày kinh doanh tính theo UTC+7, truyền UTC từ đầu ngày inclusive tới đầu ngày sau exclusive, không phụ thuộc timezone điện thoại.
- Chỉ nhận read model `CONFIRMED_COLLECTIONS_NOT_NET_SALES`. Kiểm tra branch, from/to, tiền VND nguyên không âm, tổng Cash+QR+khác, receipt không trùng và trong khoảng ngày. Khi không có pagination, đối chiếu cả tổng/phương thức với chi tiết; reject response mâu thuẫn hoặc chứa receipt PENDING.
- Không biến lỗi mạng/403/feature OFF thành số 0. Mỗi section có trạng thái chưa xác minh và retry; Table API lỗi không che mất Home/ca/khoản thu độc lập.
- Bill cần xử lý lấy status từ Payments; PAID/CLOSED có bằng chứng hợp lệ không đưa vào danh sách chờ. Pending QR và cần đối soát có nhãn riêng. Trước khi mở Bill phải xác minh lại Table/Session; không tự thay bằng phiên mới cùng bàn.
- Con số Bill chờ là **Bill chờ đã tải**, không phải tổng toàn chi nhánh. Timestamp hiển thị là thời gian mở phiên vì contract Bill chưa có thời gian tạo.
- Timeline lấy receipt xác nhận, chuyển bàn và kết ca có dữ liệu. Tách/gộp nhóm chưa có audit feed toàn chi nhánh nên không dựng hoạt động giả. Một audit event không phải khoản thu.

## Quyền và feature flags

- Dùng canOperateCounter/roles set hiện có. SERVER + CASHIER vẫn dùng Dashboard và phục vụ; SERVER đơn thuần/Barista không có quyền Counter không được đọc ca/collections qua repository mới.
- Không bật SessionBilling, CashierShifts, SplitBill, TableTransfer hoặc ItemTransfer. API OFF/thiếu trả thông báo chưa khả dụng; chuyển bàn shortcut mặc định khóa nếu capability chưa xác nhận.
- Shortcut Tách Bill hiển thị chưa khả dụng: hiện chưa có capability riêng cho SplitBill và thanh toán nhóm còn BLOCKED. Chức năng phân bổ nhóm hiện có vẫn nằm trong Bill Detail với guard của Backend; không quảng bá như đã thu tiền nhóm được.
- Backend đã bổ sung `CashierShifts:RequireOpenForCash`, mặc định false. Dashboard **không tự thay đổi chính sách hoặc chặn/cho thu tiền thay Backend**; chưa có capability công khai của cờ nên không tự khẳng định đang bắt buộc mở ca. Khi Backend yêu cầu, Mobile hiển thị mã lỗi đã dịch tiếng Việt và hướng dẫn mở đúng ca/chi nhánh.

## File

- Models: `lib/models/cashier_dashboard_data.dart`.
- Read repository: `lib/repositories/main_cashier_dashboard_repository.dart`.
- State: `lib/controllers/cashier_dashboard_controller.dart`.
- Overview: `lib/screens/cashier_overview_screen.dart`; host `main_staff_screen.dart`.
- Widgets riêng trong `lib/widgets/cashier/`: header, shift card, summary, chart, quick actions, pending bills, recent activity và card/metric dùng chung.
- Navigation: `lib/widgets/app_bottom_navigation.dart`, `lib/navigation/order_session_bill_navigation.dart`.
- Tests: `test/cashier_dashboard_test.dart`; cập nhật assertion Header mới tại `test/main_staff_flow_widget_test.dart`.

## Kiểm thử và giới hạn

- 13 test Dashboard: DTO/read-only composition; scope ngày/branch; sai tổng/phương thức; không hiển thị PENDING như confirmed; feature OFF; SERVER+CASHIER; navigation với Table API lỗi; ca chưa mở/OPEN/CLOSED; loading không giả định chưa có ca; Home/Overview trên 360/393/430px; giữ navigation cũ.
- Các test này dùng MockClient/HTTP DTO test, không gọi là PostgreSQL/Gateway E2E thật. Không POST khi mở Home, lọc ngày, đổi tab hoặc retry tải dữ liệu.
- Regression Demo phải chạy với `--dart-define=AICOS_MAIN_API=false` vì app mặc định chạy API Mode. Lượt chạy đầu thiếu cờ này đã FAIL các assertion Demo và assertion Header cũ; đã sửa test Header đúng UI mới và chạy lại toàn bộ, không tính lượt FAIL là PASS.
- Task UI Dashboard đầu tiên không sửa Backend/chạy E2E. Task validation tiếp theo đã chạy stack thật trên worktree ổn định cộng diff Cashier, giữ riêng V2 đang dở. Xem kết quả và giới hạn source tại [CASHIER_DASHBOARD_E2E_VALIDATION.md](CASHIER_DASHBOARD_E2E_VALIDATION.md); không dùng kết quả đó để khẳng định toàn working tree V2 build được.
- Tổng số Bill PAID/chờ của toàn chi nhánh, Bill orderId cho Takeaway, mã/ảnh nhân viên, capability công khai của enforcement flag, feed tách/gộp nhóm và growth comparison chưa có contract phù hợp. UI không bịa các dữ liệu đó. Takeaway mở màn Order Detail/settlement hiện có, không tạo Bill theo orderId giả.
- Native date picker dùng nhãn nhập/xác nhận tiếng Việt; lịch Material vẫn theo locale hiện có của ứng dụng, task không thay localization toàn app.

Kết quả cuối: formatter PASS, analyzer **0 issues**, full Flutter regression với `--dart-define=AICOS_MAIN_API=false` **345 PASS, 2 SKIP**. Trong đó **13 test Dashboard PASS**. Hai test live HTTP không có môi trường riêng vẫn SKIP; không dùng chúng để tuyên bố E2E Backend thật đã chạy. Nhật ký tại `docs/IMPLEMENTATION_LOG.md`. Không commit/push hoặc deploy.
