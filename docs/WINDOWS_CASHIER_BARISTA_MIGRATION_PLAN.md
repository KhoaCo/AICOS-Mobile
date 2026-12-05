# AICOS — Kế hoạch Cashier và Barista trên Windows Desktop

Ngày: 30/11/2026. Trạng thái: **đã đọc source và lập kế hoạch; chưa triển khai**.

**Cập nhật 02/12/2026:** đã có KDS thật, Thu ngân đọc thật, gọi món thật, thu tiền mặt + ca (tắt mặc định) và sổ khôi phục qua khởi động lại; chi tiết ở tài liệu tiến độ. **Chưa chạy trên Backend thật, chưa chứng minh trên Windows thật.**

**Cập nhật 01/12/2026:** D0–D2 đã làm trên nhánh `feature/windows-cashier-barista`: xem [WINDOWS_DESKTOP_PROGRESS_D0_D2.md](WINDOWS_DESKTOP_PROGRESS_D0_D2.md). Runner Windows và hai workspace Demo responsive có test; **build/run Windows còn BLOCKED vì máy thiếu workload C++**. D3 trở đi chưa bắt đầu.

Người dùng đã chọn **Windows trước**. Những lựa chọn kiến trúc và thay đổi quyền dưới đây là đề xuất cần duyệt, không phải quyết định đã triển khai. Lượt này chỉ tạo tài liệu, không chạy app, build, API nghiệp vụ, migration hoặc thao tác trên aicos-main; không commit/push.

## 1. Đích đến và cách làm đề xuất

- Một ứng dụng cài trên Windows, tên hiển thị đề xuất **AICOS Counter**, có hai workspace: **Thu ngân (POS)** và **Pha chế (KDS)**.
- Tài khoản Cashier vào POS; Barista vào KDS. BranchManager/BrandAdmin có đủ quyền chọn workspace tương ứng. Frontend có hỗ trợ đọc additionalRoles, nhưng Identity main hiện lưu một User.Role; **không coi tài khoản Cashier + Barista đa-role là contract đã có**. MVP dùng các role hiện hữu, không tự tạo đa-role. Chuyển workspace không tự tạo ca, đơn, thanh toán hoặc thay nhân viên chịu trách nhiệm request đang chờ.
- Tiếp tục dùng Flutter trong **AICOS-Mobile** và Backend trong **AICOS-BE**. Thêm entry point/shell Windows, giữ nguyên model, repository và các quy tắc nghiệp vụ dùng chung. Chưa cần một repo/app nghiệp vụ viết lại từ đầu.
- Guest/Customer tiếp tục dùng Mobile. Các luồng Staff hiện có trên điện thoại được giữ trong giai đoạn chuyển tiếp. Chỉ gỡ quyền hoặc giao diện Cashier/Barista khỏi Mobile sau nghiệm thu và chốt chính sách Staff.
- Desktop gọi API Gateway bằng JWT người dùng, không kết nối PostgreSQL/Redis trực tiếp. Không đưa mật khẩu database, machine key hoặc khóa provider vào ứng dụng cài trên máy nhân viên.
- Demo và Main API tiếp tục tách biệt. Backend thiếu contract/capability thì hiển thị chưa khả dụng, không chuyển âm thầm sang demo.

**Đề nghị duyệt triển khai D0–D2 trước**, nghiệm thu Windows Demo và kết nối chỉ đọc, rồi mới nối các thao tác nghiệp vụ.

## 2. Source đã đối chiếu và vấn đề Git

Baseline dùng cho thiết kế:

| Nguồn | Baseline và phạm vi |
| --- | --- |
| Mobile main đã merge | e2d29f2650adb9bea27c1c6457c52acd6d2dddd5; code R7, các thay đổi R8/R9 tiếp theo chỉ là docs. Đọc code tương ứng ở worktree aicos-mobile-r8-20261129 và đối chiếu origin/main |
| Backend main đã merge | 5cfea681341a66284757ad9d50e246c4d9961428; đọc worktree aicos-be-phase2-20261130, bao gồm F1 PaymentSucceeded theo đơn |
| Cây Mobile đang dùng | main local 0254c2b, có WIP PayOS/K80/Cup/hoá đơn và pubspec; không dùng toàn bộ thư mục này làm baseline sạch cho desktop |
| Cây Backend đang dùng | be/cashier-dashboard-migration-review tại 98c2783, có WIP Item Transfer V2 và Bill journal; không tự đưa các phần này vào desktop |

Trước khi code phải mở nhánh/worktree sạch từ main đã kiểm tra mới nhất. Lưu nguyên WIP; đối chiếu từng nhóm cần tái sử dụng, không reset/clean, không chép đè cây chính, không tự merge WIP tài chính hoặc sửa snapshot EF.

## 3. Kết quả audit phục vụ desktop

| Hạng mục | Source thực tế | Hướng xử lý |
| --- | --- | --- |
| Windows runner | Có android/ios/linux/macos/web; **chưa có windows/** trên main | Thêm runner Windows ở nhánh desktop sau khi kiểm tra toolchain; không chạy flutter create trong lượt lập kế hoạch |
| Chọn vai trò | AppRouter đưa Barista thuần vào MainBaristaScreen, tài khoản có quyền quầy vào MainStaffScreen; nút vào Barista theo canPrepare. MainIdentity đọc được additionalRoles nhưng Identity User hiện có một Role | Shell chọn theo quyền thực tế; Manager đổi workspace được. Đa-role Cashier + Barista cần contract riêng nếu muốn dùng, không mặc định tạo được |
| RBAC Staff | AicosRoles có Cashier, Barista, BranchManager, BrandAdmin, Customer, Guest, SuperAdmin; **không có Server/Waiter riêng**. Create/deliver Order dùng CounterRoles | Không chặn Cashier trên Mobile ngay. Nếu muốn người phục vụ dùng role riêng, cần đề xuất RBAC riêng; desktop không tự tạo role này |
| Xác thực | MainIdentityRepository có login/chọn chi nhánh/refresh; token chỉ ở bộ nhớ | Tái sử dụng; MVP đăng nhập lại sau đóng app. Chưa thêm nhớ mật khẩu/token trên đĩa |
| Cashier | Có MainCashierDashboardRepository, CashierDashboardController, MainCashierShiftRepository, Cash precheck, Session Bill và Takeaway payment | Tái sử dụng logic; tạo bố cục desktop cho dashboard/POS/bill/ca, không sao chép thành bộ tính tiền riêng |
| Barista | MainBaristaRepository + BaristaTicketRepository, nhận phiếu, lịch sử, tổng hợp, in tem/phiếu, WholeOrder và CupV1 | Tách phần trình bày thành KDS nhiều cột và panel chi tiết; giữ API, version/cycle/idempotency |
| Realtime | OperationalRefreshScope đọc lại mỗi 15 giây. SignalRKitchenRefreshChannel hiện join **JoinPosGroup**; KitchenHub còn có **JoinKitchenGroup** cho Barista | Không gắn nguyên adapter POS cho Barista-only. Chọn group theo workspace, rejoin sau reconnect và đọc lại REST; polling vẫn có khi hub lỗi |
| Khôi phục request | Một số repository giữ pending intent/idempotency key trong bộ nhớ, như ca tiền và lệnh Barista | Chưa đủ bằng chứng phục hồi qua đóng/crash app. Cần journal intent tối thiểu và kiểm thử; không tự replay mutation |
| In hoá đơn khách | CustomerReceiptPrinter dùng MethodChannel aicos/customer_receipt, chặn nền tảng ngoài Android; native Android dùng PrintManager/WebView | Adapter Windows riêng. Tái sử dụng dữ liệu snapshot và document builder, không sửa Payment để in |
| In tại Bar | Kitchen lưu print job; BarPrintWorker gọi VerifiedPrintAgent qua HTTP, ký request/ACK, có UNKNOWN | Giữ luồng job ở Backend; không in trực tiếp từ UI để bỏ qua job/audit. Agent Windows/máy in thật chưa được chứng minh hoạt động |
| Quét camera | main dùng mobile_scanner ^7.5.0, package không hỗ trợ Windows | Không mở camera Guest trong shell desktop. Cashier hiển thị QR cho khách quét; máy quét USB dạng bàn phím là tuỳ chọn sau khi có thiết bị |
| Phụ thuộc pubspec | main có http, qr_flutter, signalr_netcore, mobile_scanner; cây WIP có thêm qr | Dùng lockfile main làm nền; spike từng plugin trên Windows, không chép pubspec WIP hoặc cài thêm gói hàng loạt |

Các tài liệu lịch sử như BARISTA_WORKFLOW_INTEGRATION.md, CASHIER_HOME_DASHBOARD.md, CASHIER_SHIFT_MANAGEMENT.md và CASHIER_BILL_PAYMENT_UI.md là bằng chứng theo checkpoint. Không suy ra desktop đã PASS từ số test Mobile/Backend cũ.

## 4. Phạm vi chức năng và bố cục

### Cashier / POS

- Dashboard: ca hiện tại, khoản thu, bill chờ xử lý, hoạt động gần đây và lỗi từng nguồn dữ liệu; phân biệt khoản thu với doanh thu và tiền mặt với QR theo contract đang có.
- Sơ đồ bàn: khu vực, bàn/phiên, mở chi tiết, gọi thêm, xem bill tổng hợp; Mang về giữ theo orderId.
- Bán hàng: danh mục, tìm món, size/topping/đường/đá, số lượng/ghi chú và cart. Giá từ snapshot/Backend, không tính lại Bill bằng giá menu hiện tại.
- Bill: nhiều Order trong một session, một Bill gốc; Cash precheck trước form, xác nhận đủ tiền, QR chờ Backend; xem hoá đơn PAID và điều kiện đóng phiên.
- Ca tiền: mở/xem/kết ca theo policy Backend; không tự bắt buộc mở ca hoặc phân bổ QR vào drawer bằng flag cục bộ.
- CRUD đang có contract và đủ quyền được đưa vào; thao tác còn BLOCKED như chuyển món thật/nhóm thanh toán không được mở chỉ vì có desktop.
- Màn POS rộng có danh mục, menu và cart cạnh nhau; Bill có danh sách/chi tiết và panel thanh toán. Dialog tài chính phải có ngữ cảnh bàn/phiên/nhân viên, trạng thái request và nút xác nhận rõ ràng.

### Barista / KDS

- KDS: Chờ tiếp nhận → Đang pha → Sẵn sàng, có mã đơn/bàn/khu vực, loại đơn, thời gian chờ, người order và người nhận khi API trả đủ dữ liệu.
- Chọn ticket mở panel chi tiết: từng món/ly, tuỳ chỉnh, số lượng, ghi chú; làm theo WholeOrder hoặc CupV1 của ticket, không tự chuyển chế độ.
- Barista dùng Start/Ready của CupV1 theo quyền; Claim/Pickup/Serve vẫn là nghiệp vụ custody của Staff theo chính sách hiện có, không tự cấp thêm cho Barista.
- Nhận phiếu/in tem/in lại theo version và cycle. Recovery Hold, cancellation hold và reservation đang có phải tiếp tục chặn đúng; timeout không tự release ly.
- Có bộ lọc theo bàn/khu/trạng thái, lịch sử và thống kê. Lỗi thống kê/sơ đồ không làm mất danh sách đã tải được.
- Không có nút thu tiền hoặc tự đóng phiên trong workspace Barista.

### Responsive và thao tác máy tính

Giữ logo, nâu cà phê/caramel/kem của AICOS. Bố cục theo **logical width của cửa sổ**, không theo nhãn PC/tablet:

| Chiều rộng đề xuất | Bố cục |
| --- | --- |
| Từ 1280 logical px | Sidebar + vùng làm việc nhiều panel; POS ba phần, KDS nhiều cột |
| 960–1279 | NavigationRail, hai panel hoặc chi tiết mở theo lựa chọn |
| Dưới 960 | Một panel chính + drawer/dialog; không ép màn điện thoại kéo giãn |

Resize không mất cart, lựa chọn ticket, bộ lọc hoặc payment intent. Cửa sổ thấp phải cuộn được, tổng tiền và xác nhận không bị che. Có focus/Tab/Shift+Tab, chuột, wheel, scrollbar và chạm trên POS cảm ứng. Phím tắt mở chức năng/tìm kiếm/preview, **không tự thu tiền, in lại hoặc hoàn thành món bằng Enter giữ lặp**. Đóng dialog không có tác dụng như xác nhận.

## 5. API tái sử dụng, không tạo contract desktop riêng

Các đường dẫn sau đã đọc từ source; ký hiệu {id} chỉ tham số, không phải ID thực. Tất cả đi qua Gateway và giữ tenant/branch scope.

| Nghiệp vụ | API hiện có / service | Yêu cầu khi nối desktop |
| --- | --- | --- |
| Đăng nhập, branch, refresh | Identity; MainIdentityRepository | Chặn role/chi nhánh không phù hợp; token hết hạn không tiếp tục mutation |
| Menu, cart, tạo/xem Order | Menu + Ordering; MainOperationsRepository | Giữ contract và idempotency/cart/session guard hiện có |
| Dashboard thu ngân | GET /api/v1/reporting/collections; GET /api/v1/payments/cashier-shifts; sessions và bill | Collections cho Cashier; không dùng API Reports Management-only rồi nới quyền để hiển thị dashboard |
| Điều kiện thu Cash | GET /api/v1/payments/cashier-shifts/cash-precheck?branchId=... | Allowed từ Backend; timeout thì không mở form như đã được phép; command phải revalidate |
| Bill tại bàn | GET /api/v1/payments/bills?sessionId=...; GET /bills/{id}; POST /bills/{id}/payments/cash hoặc /payments/qr; GET /bills/{id}/invoice, /history | Một Bill theo sessionId; không thu riêng orderId Dine-in; fingerprint/amount/key theo contract |
| Mang về | GET /api/v1/payments/orders/{orderId}/settlement; POST /api/v1/payments/transactions/cash | Không tạo Bill entity mới để phục vụ desktop/in |
| QR Mang về | /api/v1/payments/staff/takeaway/{orderId}/qr và /payos theo provider/capability hiện có | Query attempt cũ trước create; chỉ bật provider đã được cấu hình/duyệt; Mock không tính là ngân hàng thật |
| Ca thu ngân | GET/POST /api/v1/payments/cashier-shifts; POST /{id}/close; GET /{id}/transactions | Version, actor và branch cố định; hai cashier không thu một Bill hai lần |
| Barista | GET /api/v1/kitchen/barista/tickets, /tickets/{id}, /summary, /table-summary; POST /tickets/{id}/accept, /labels, /reprint-slip | Kiểm capability BaristaWorkflow; giữ key/body khi mất ACK; GET preview không tạo job |
| Phiếu/ly | PUT /api/v1/kitchen/tickets/{id}/status; GET /api/v1/kitchen/cups?orderId=...; POST /cups/{cupId}/{action} | Có action Start/Ready/Claim/Pickup/Serve/Release/Renew, nhưng quyền và lease policy vẫn do Backend quyết định |
| Realtime | /hubs/kitchen; JoinPosGroup / JoinKitchenGroup | Dùng đúng group và JWT; event là hint, REST mới là nguồn trạng thái |
| Chuyển/đóng bàn | Ordering/Table thông qua repository hiện có | Giữ CupId/Order/session guard; đóng phiên chỉ sau Backend eligibility, không suy ra từ UI PAID |

Những bước đọc Bill/query provider hiện có có thể có tác dụng phụ theo contract riêng; không coi mọi GET hoặc refresh là phép thử an toàn trên dữ liệu vận hành. Kiểm thử các luồng này chỉ ở stack cô lập.

F1 đã vào main giúp Reporting nhận PaymentSucceeded theo từng Order của Bill. F1 không bù dữ liệu cũ và không giải quyết độ bền của phát event sau commit. Desktop phải thể hiện trạng thái đang đồng bộ, không tự chỉnh ledger/report để làm số liệu khớp.

## 6. Kết nối, mất mạng và request sau crash

- MainBackendConfig hiện mặc định http://127.0.0.1:8081 qua dart-define. Chỉ dùng URL đó khi Backend ở cùng máy. Máy quầy khác phải trỏ hostname/URL Gateway được cấu hình, không trỏ localhost của chính máy quầy và không dùng host.docker.internal của Docker.
- Desktop không cần adb reverse. API thật được chọn rõ theo môi trường; sai URL báo lỗi có thể retry, không thay dữ liệu bằng demo. Phải chốt HTTPS/DNS/firewall khi triển khai, không tự mở cổng hoặc đổi bảo mật PostgreSQL.
- Mỗi workstation/phiên dùng tài khoản và context riêng. MVP một cửa sổ nghiệp vụ, một actor đang đăng nhập; chưa làm nhiều cửa sổ đăng nhập khác người chung singleton.
- REST là nguồn trạng thái; SignalR chỉ báo cần tải lại. Khi reconnect/focus/resume phải lấy snapshot mới, rejoin group đúng workspace và phục hồi bộ lọc. Test riêng minimized, mất focus và sleep/wake; không để KDS im lặng vì lifecycle guard ngừng polling.
- Request không rõ kết quả phải giữ action, stable key, body hash/fingerprint, tenant, branch, actor, subject ID và version/cycle. Nếu cần lưu qua crash, dùng **local intent journal tối thiểu được bảo vệ trên Windows**, kiểm tra DPAPI/adapter phù hợp ở spike. Không lưu DB password, provider secret hoặc JWT vào journal.
- Khởi động lại: đăng nhập đúng actor, đọc Backend để xác minh intent cũ. Chỉ retry theo contract bằng key/body cũ; không tự replay khi mở app, không cho tạo attempt mới khi nghĩa vụ cũ chưa rõ. Nếu thiếu API lookup/recovery, ghi BLOCKED và đề xuất additive API, không giả định đã có.
- Offline chỉ có thể xem snapshot cũ được gắn thời gian/cảnh báo; MVP không xếp hàng thu tiền hoặc hoàn thành món offline để tự gửi sau.
- Với tiền đã xác nhận, logout/đổi workspace/đóng cửa sổ không được làm UI báo thất bại rồi mời thu lại. Không tự sửa ca đã chốt hoặc đánh dấu QR PAID sau redirect.

## 7. In K80, phiếu pha chế và tem

Tách hai hướng in, không tạo lại hệ thống Bill/Payment/print-job:

1. **Cashier receipt:** dùng CustomerReceipt/document builders/snapshot hiện có; thêm Windows adapter. Chọn adapter sau spike một phiếu K80 có tiếng Việt, logo, tên dài/topping và cột tiền. Có preview ngay cả khi chưa có máy in.
2. **Barista slip/labels:** UI tạo/xem job qua Kitchen, Backend worker gửi tới print agent theo contract VerifiedPrintAgent. Nếu chưa có agent Windows thật, lập task riêng cho adapter thiết bị, không nhúng machine key vào Flutter và không cho UI tự ghi PRINTED.

Gửi vào spool/hộp thoại in chưa chứng minh giấy đã ra máy. Mất ACK, UNKNOWN và in lại cần theo job/idempotency/audit đã có; không âm thầm tạo job mới. Bill tạm tính khác hoá đơn PAID; in không thu tiền hoặc đóng phiên. Máy thật, USB/LAN, driver, khổ tem và hiệu chuẩn là gate sau; giữ **NOT TESTED** đến khi thử đúng thiết bị. Preview/copy HTML/Mock không được coi là in thật PASS.

## 8. Cấu trúc file đề xuất

Giữ các model/repository/controller dùng chung tại chỗ trước; chỉ tách khi có lý do cụ thể. Các file dưới đây là **đề xuất, chưa tồn tại**:

    lib/main_desktop.dart
    lib/navigation/desktop_router.dart
    lib/screens/desktop/desktop_shell.dart
    lib/screens/desktop/cashier_workspace.dart
    lib/screens/desktop/barista_workspace.dart
    lib/widgets/desktop/desktop_navigation.dart
    lib/widgets/desktop/workstation_status.dart
    lib/widgets/desktop/cashier/*
    lib/widgets/desktop/barista/*
    lib/services/desktop/operation_intent_store.dart
    lib/services/desktop/windows_receipt_printer.dart
    windows/                       # runner được sinh trong nhánh sạch
    test/desktop/*
    integration_test/desktop/*

Không đưa nghiệp vụ Backend vào Flutter. Không chuyển toàn bộ app sang cấu trúc mới chỉ vì thêm desktop. CustomerReceiptPrinter nên có implementation theo nền tảng/capability nhưng giữ adapter Android đang chạy. Nếu cần thêm dependency, phải đối chiếu Windows support và lockfile, thử build tối thiểu rồi mới chốt.

## 9. Backlog triển khai và điều kiện nghiệm thu

Ước lượng theo một người làm toàn thời gian, cần hiệu chỉnh sau D1; không phải cam kết deadline. Máy in thật và quyết định RBAC có thể đi riêng.

| Task | Công việc và file chính | Điều kiện xong | Ước lượng |
| --- | --- | --- | --- |
| D0 — Baseline | Nhánh/worktree sạch main; đối chiếu WIP; lập ma trận chức năng hiện có, capability, dependency; chốt entrypoint | Source tái sử dụng rõ ràng; không kéo WIP chưa duyệt; không thay DB | 0,5–1 ngày |
| D1 — Windows spike | Kiểm Flutter/Visual Studio C++/Windows SDK; sinh windows/; build entrypoint Demo với plugin hiện có | App debug + release mở được trên Windows; không gọi plugin Android; báo cáo toolchain/dependency thật | 0,5–1 ngày |
| D2 — Shell + Auth | Desktop router, navigation, workspace theo RBAC, branch/header, trạng thái kết nối; Demo/Main adapters | Demo tương tác, login/refresh/logout thật ở test, dữ liệu chỉ đọc đúng scope; Manager đổi workspace được, không cần tạo account đa-role | 1–2 ngày |
| D3 — Barista | KDS board/detail, tái sử dụng repository và CupV1/WholeOrder; đúng SignalR group + REST | Nhận/Start/Ready/complete/in preview đúng guard; stale 409 tải lại; hai Barista chỉ một accept hợp lệ | 1–2 ngày |
| D4 — Cashier | Dashboard/POS/menu/cart/table/Bill/ca/Cash precheck/Cash/QR theo capability | Một Bill theo session; không double charge; QR PENDING không báo thành công; ca/thu tiền revalidation đạt | 2–3 ngày |
| D5 — Recovery | Local intent journal được bảo vệ, khôi phục cold start, lifecycle Windows, hai workstation | Kill/restart, mất ACK, đổi tài khoản và mạng không tạo mutation mới hoặc bỏ mất trạng thái chưa rõ | 1–2 ngày |
| D6 — Print adapter | Preview K80, adapter Windows; đánh giá print agent Bar/tem | Preview test PASS; phần máy thật ghi rõ PASS/NOT TESTED; không ảnh hưởng tiền hoặc job audit | 1–2 ngày phần mềm; thiết bị tính riêng |
| D7 — E2E + gói cài | Flutter regression, Windows integration, Backend tests liên quan, stack PG/Redis/Gateway cô lập; đóng gói | Có bằng chứng Windows và nghiệp vụ; installer/bundle thử trên máy sạch; manual gate triển khai | 1–2 ngày |

Không mở Cash mutation chỉ vì D4 có UI nếu D5 chưa chứng minh recovery an toàn. Có thể demo POS trước bằng Demo Mode. Tổng sơ bộ khoảng **8–15 ngày làm việc**, phụ thuộc toolchain, phần WIP cần giữ và thiết bị; không tính mở rộng role Staff hoặc provider ngân hàng.

## 10. Ma trận kiểm thử bắt buộc

| Nhóm | Kiểm thử và bằng chứng cần có |
| --- | --- |
| UI responsive | Viewport logical 640×480, 960×600, 1024×768, 1280×720, 1366×768, 1920×1080; text scale 1/1,3/1,6; Windows DPI 100/125/150/200% trên runtime thật; resize/minimize/maximize không mất state |
| Input | Tab/Shift+Tab, focus thấy rõ, mouse/wheel/touch; Enter/key-repeat/double click không gửi nhiều request; Escape chỉ đóng UI; tiền Việt nhập/chỉnh đúng |
| Auth/RBAC | Cashier, Barista, Manager đổi workspace, sai branch/tenant, role bị thu hồi, JWT hết hạn; workspace ẩn không thay thế Backend authorization. Dual-role chỉ kiểm khi có contract Identity đã duyệt, không tự ký JWT để giả hỗ trợ |
| Barista | Hai Barista nhận cùng ticket; version/cycle cũ 409; WholeOrder và CupV1; recovery/cancellation/transfer guard; hoàn tất chưa thanh toán; không reset ticket đã pha |
| Cash/Bill | Nhiều Order một Bill; two-cashier race; precheck allowed/denied; ca đóng hoặc role đổi sau precheck; Bill đổi fingerprint; amount/key conflict |
| QR | Attempt cũ sau timeout/cold start; PENDING/FAILED/CONFIRMED, callback trùng/trễ, app đóng; không thu Cash đồng thời khi QR chưa đối soát; Mock khác production |
| Session | Không thêm món sau PAID; PAID nhưng chưa phục vụ đủ vẫn không đóng; hai người đóng phiên; chuyển bàn không mất Order/Cup/phiên |
| Recovery | Kill trước/sau gửi request, sau Backend commit trước ACK; cùng key/body; restart client/server/Redis; reconnect và REST catch-up; không coi reconnect là phục hồi event PASS |
| Reporting | Sau Bill paid, F1 nhận đúng từng Order/amount/method; tổng thu/ca/QR theo contract; không tự bù dữ liệu cũ; đánh dấu đang đồng bộ khi cần |
| Print | Nhiều món/topping dài/tiếng Việt/logo; provisional và PAID; cancel dialog, printer offline, mất ACK/UNKNOWN, in lại không double payment; máy thật có evidence riêng |
| Regression | Demo Mode, Guest/Customer và Staff Mobile, Web FE API contract; không sửa endpoint/DTO breaking change để phục vụ desktop |
| Release | Build release trên Windows, máy đích không cài Flutter, cấu hình Gateway khác máy, mạng bị ngắt, tài khoản bị logout; thử cài/gỡ không xóa dữ liệu Backend |

Widget tests dùng MockClient chỉ chứng minh UI/contract giả lập. Native Windows build khác chạy app trên Android. HTTP E2E cần Gateway + PostgreSQL/Redis thật trong stack cô lập và guard xác minh đích trước DDL/DML. Tạo schema/fixture test theo phê duyệt riêng; không lấy database vận hành để thử nghiệp vụ. Kết quả phải tách PASS/FAIL/SKIP/NOT RUN/BLOCKED.

Các test hiện có nên tái sử dụng: barista_workflow_test.dart, main_cup_serving_test.dart, cash_precheck_test.dart, cashier_dashboard_test.dart, cashier_shift_test.dart, main_cash_payment_test.dart, session_bill_detail_screen_test.dart, customer_receipt_k80_test.dart và các test_live/stack runner phù hợp. Số test cũ không phải bằng chứng Windows mới.

## 11. Blocker và quyết định cần duyệt

| Vấn đề | Ảnh hưởng / hướng xử lý |
| --- | --- |
| App/repo | Duyệt một app Windows hai workspace trong AICOS-Mobile hay cần hai bộ cài; đề xuất một app trước. Không cần viết lại .NET/WPF/Electron để đổi giao diện |
| Staff Mobile chưa có role riêng | **BLOCKED cho việc cắt quyền Mobile hoàn toàn**. Chốt ai tiếp tục order/serve trên điện thoại; nếu cần Server role thì trình thiết kế API/RBAC/schema riêng, không mở trong task desktop |
| Tài khoản đa-role | Identity main lưu một Role, dù client có additionalRoles. MVP không phụ thuộc Cashier + Barista chung account; dùng quyền Manager hiện có để kiểm chuyển workspace. Nếu cần account đa-role thật, phải duyệt contract riêng |
| Chưa có runner/toolchain evidence | D1 cần kiểm doctor/devices/build. Lượt này chưa chạy flutter doctor hoặc build Windows |
| Retry qua crash | **BLOCKED cho vận hành Cash nếu chưa chứng minh intent recovery**; làm D5, không mặc định pending trong RAM là đủ |
| Máy quầy và URL Gateway | Cần biết Backend cùng máy/LAN/server, hostname HTTPS và số workstation. Không tự đổi firewall/tunnel/production secrets |
| Printer | Cần model K80/tem, USB/LAN, driver; không cản demo/preview nhưng chặn tuyên bố hỗ trợ máy thật |
| Feature/policy | Cup TTL/Manager, Item Transfer V2, Refund, group payment, payOS thật chỉ dùng phạm vi đã được duyệt và đủ Backend capability; không tự mở trong desktop |
| Bền vững event | Outbox/reconciliation của financial events vẫn là rủi ro riêng của Backend; phát hành desktop không chữa được chỉ bằng refresh UI |

MVP không đòi hỏi migration chỉ để đổi sang desktop. Khi phát hiện thiếu contract thật, ghi đề xuất additive trong đúng service và xin duyệt phần đó; tiếp tục shell/UI/nhóm chức năng độc lập. Không đưa lý do desktop thành yêu cầu tạo database vận hành thứ hai.

## 12. Điều kiện phát hành và chuyển tiếp

1. Duyệt app Windows hai workspace và baseline main sạch.
2. D0–D2 PASS trên máy Windows, Demo Mode và login/scope/realtime đúng.
3. D3–D5 có HTTP/native E2E cô lập: race, 409, duplicate, lost ACK/cold start và không double payment.
4. Có bundle chạy được trên máy sạch; cấu hình API không chứa secret, không phụ thuộc adb/Docker DNS.
5. Phần in thật có biên bản riêng hoặc được ghi chưa hỗ trợ; giao diện không báo PRINTED giả.
6. Người dùng duyệt riêng rollout/pilot/backup/rollback nếu phải đổi môi trường vận hành. Build/merge không đồng nghĩa được deploy hay bật flag.
7. Pilot Windows song song Mobile. Chỉ tắt giao diện Cashier/Barista Mobile sau khi xác nhận Staff còn quyền order/serve cần thiết. Không sửa role tài khoản hoặc dữ liệu cũ để ép chuyển nền tảng.
8. Rollback client: quay về bộ cài/entrypoint cũ; đối soát intent đang chờ trước khi dùng client khác. Không xóa Payment, không tự rollback database hoặc replay hàng loạt khi hạ phiên bản.

## 13. Nguồn code và tài liệu kỹ thuật

Các đường dẫn frontend sau là file đang có, được đọc để lập kế hoạch (không phải file desktop mới):

- lib/navigation/app_router.dart; lib/screens/main_staff_screen.dart; lib/screens/main_barista_screen.dart; lib/screens/barista_ticket_screen.dart.
- lib/models/main_identity.dart; lib/repositories/main_identity_repository.dart; lib/services/app_dependencies.dart; lib/config/main_backend_config.dart.
- lib/repositories/main_cashier_dashboard_repository.dart; lib/repositories/main_cashier_shift_repository.dart; lib/repositories/main_cash_payment_repository.dart; lib/repositories/main_session_bill_repository.dart; lib/repositories/main_takeaway_qr_repository.dart; lib/repositories/main_barista_repository.dart; lib/repositories/main_cup_serving_repository.dart.
- lib/services/kitchen_refresh_channel.dart; lib/widgets/serving/operational_refresh_scope.dart; lib/services/customer_receipt_printer.dart; android/app/src/main/kotlin/com/example/aicos_mobile/CustomerReceiptPrinter.kt.

Backend đọc từ main 5cfea68:

- src/BuildingBlocks/AICOS.BuildingBlocks/Security/AicosSecurity.cs.
- src/Services/KitchenOperations/AICOS.KitchenOperations.Api/Hubs/KitchenHub.cs; Features/Barista/BaristaEndpoints.cs, BarPrinter.cs; Features/CupServing/CupServingEndpoints.cs, CupServingUnitOfWork.cs.
- src/Services/Payments/AICOS.Payments.Api/Features/CashierShifts/CashPrecheck.cs, CashierShiftEndpoints.cs; Features/SessionBilling/SessionBillEndpoints.cs; Features/Payments/OrderSettlementEndpoints.cs, TakeawayPayOsEndpoints.cs.
- src/Services/ReportingAnalytics/AICOS.ReportingAnalytics.Api/Features/Reports/CollectionReports.cs; src/Gateway/AICOS.Gateway/appsettings.json.

Tài liệu chính thức đã kiểm tra ngày 30/11/2026:

- [Flutter Windows setup](https://docs.flutter.dev/platform-integration/windows/setup): cần Visual Studio và workload Desktop development with C++; kiểm bằng flutter doctor -v và flutter devices. Chưa xác nhận máy hiện tại đã đủ toolchain.
- [mobile_scanner 7.5.0 — Platform support](https://pub.dev/packages/mobile_scanner/versions/7.5.0): chưa hỗ trợ Windows; desktop không dùng camera widget này.
- [Flutter adaptive input](https://docs.flutter.dev/ui/adaptive-responsive/input) và [adaptive layout](https://docs.flutter.dev/ui/adaptive-responsive/general): kế hoạch cần hỗ trợ window constraints, keyboard/focus, chuột và khả năng tiếp cận, không chỉ thay kích thước chữ.

## 14. Kiểm chứng trong lượt lập kế hoạch

- Đã đọc source, mapping, capability/role, printer boundary và trạng thái Git; đã kiểm tài liệu chính thức về Windows/plugin/input.
- **NOT RUN:** flutter doctor, Windows build/run, Flutter analyze/test, Backend test, HTTP E2E, máy in thật. Đây là tài liệu thiết kế, không phải kết quả triển khai.
- Chỉ thêm kế hoạch này và mục nhật ký tương ứng. Không thay source ứng dụng, pubspec/runner, Backend, WIP có sẵn, database hoặc runtime; không commit/push/deploy.
