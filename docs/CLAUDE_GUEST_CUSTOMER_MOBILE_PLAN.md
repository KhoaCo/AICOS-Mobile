# AICOS — Bàn giao Claude: Guest & Customer Mobile, UI và Demo trước

Ngày: 25/11/2026. Trạng thái: **PLAN — chưa triển khai**.

## 1. Mục tiêu và phạm vi

Triển khai Flutter Guest/Customer tương tác đầy đủ, dùng chung giao diện Modern Coffee, giữ nguyên Staff/Barista/Cashier/Manager. Ưu tiên Demo Mode trước; tích hợp Backend là giai đoạn riêng sau khi xác minh contract.

- Chỉ code Mobile trong `D:\ki9\sep490\Sep490\AICOS-Mobile`.
- Không sửa Backend, tạo API/schema/migration, thao tác database, deploy, commit/push.
- Không mở lại Item Transfer, Split Bill, Refund hoặc thay đổi chính sách tài chính.
- Không ghi đè WIP: hiện có nhiều thay đổi payOS, Bill, receipt và T5 trong cây làm việc. Ghi nhận `git status` trước khi sửa; không reset/clean/stash hoặc stage toàn bộ. Nếu file chung đã đổi, đọc và bổ sung tối thiểu.
- Không sửa Gradle, cấu hình native, thêm dependency hoặc quyền camera khi chưa báo rõ nhu cầu và được duyệt. Có thể tiếp tục phần Demo không phụ thuộc camera thật.
- Mỗi màn hình có loading/empty/error/offline/retry phù hợp; nút phải điều hướng hoặc thực hiện hành vi thật trong Demo, không chỉ hiện SnackBar “sắp có”.

## 2. Kết quả đọc source ban đầu

Đây là đối chiếu để lập kế hoạch, không phải chứng nhận Backend/UI mới đã hoạt động.

| Source hiện tại | Phát hiện | Cách tiếp cận |
| --- | --- | --- |
| `lib/main.dart`, `lib/navigation/app_router.dart` | App khởi đầu `/login`, route hiện tại phục vụ Staff và có guard đăng nhập | Thêm entry và namespace route Guest/Customer; giữ guard và mặc định Staff hiện có |
| `lib/widgets/app_bottom_navigation.dart` | Navigation 5 tab, có biến thể Cashier | Tạo navigation 6 tab riêng cho khách, không đổi index Staff |
| `lib/theme/app_theme.dart` | Có Material 3, nâu/kem/caramel, font BeVietnamPro | Tái sử dụng token/theme; chỉ thêm token khi thiếu thật |
| `lib/widgets/aicos_logo.dart`, `assets/images/aicos_logo.jpg` | Đã có logo người dùng cung cấp | Dùng đúng component/asset này, không vẽ logo khác |
| `order_creation_models.dart`, `product_catalog_repository.dart`, `widgets/create_order/` | Có Product, option, cart và component chọn món | Tái sử dụng phần thuần UI/model; không tái sử dụng thao tác POS cần quyền Staff |
| `OrderDraftRepository` | Draft Staff lưu trong RAM, khóa bằng `tableCode` | Không dùng chung singleton cho khách; scope khách theo branch/session, không chỉ mã bàn |
| `AppDependencies`, `MainBackendConfig` | Demo/Main đã tách; Main API mặc định ON | Không đổi mặc định toàn app. Demo dùng `--dart-define=AICOS_MAIN_API=false`; Main tuyệt đối không fallback thành công giả |
| `DemoNotificationRepository` | Thông báo vận hành Staff, có mark-read/unread | Tái sử dụng ý tưởng và UI thuần nếu phù hợp, không lộ dữ liệu Staff cho khách |
| `MainIdentity` | Hỗ trợ các vai trò Staff, chưa phải Customer identity adapter | Tách customer identity/capability; không sửa `isSupportedStaff` để nhận khách |
| `pubspec.yaml` | Có thư viện tạo/hiển thị QR; chưa thấy dependency quét camera | QR tạo ảnh không đồng nghĩa hỗ trợ scanner. Demo nhận QR fixture có nhãn; camera thật là gate riêng |

Đã đọc tham chiếu `CREATE_ORDER_IMPLEMENTATION.md`, `NOTIFICATIONS_IMPLEMENTATION.md`, `SESSION_BILL_INTEGRATION.md`. Tài liệu có checkpoint cũ; source và test hiện tại là căn cứ quyết định.

Đọc giới hạn source BE ở worktree `C:\Users\ASUS\AppData\Local\Temp\aicos-payment-main-integration-20261119` cho thấy:

- Ordering có `/qr/scan`, `/qr/cart`, `/qr/checkout`, `/qr/orders`, `/qr/session/bill`, `bill-request`, `payment-access`. Đây là path tương đối trong route group; phải đối chiếu Program/Gateway trước khi dùng URL đầy đủ.
- Guest dùng `X-Table-Session`; `AllowAnonymous()` không có nghĩa được bỏ kiểm tra session. Scan có thể mở phiên, vì vậy không gọi thử trên database đang sử dụng trong giai đoạn UI.
- Code mô tả một phiên bàn dùng chung cart và Bill. Không mặc định cart riêng từng thiết bị đã được Backend hỗ trợ.
- Customer Service có `/me`, `/me/loyalty`, `/me/preferences`; chưa xác minh đầy đủ đăng nhập khách, voucher, notification và payment capability.
- **Không** dùng Cashier JWT hoặc API thu tiền của Staff để phục vụ Guest. Dine-in theo một Bill phiên, không gọi thanh toán riêng từng Order.

Claude phải xác định lại branch/worktree BE có thẩm quyền trước giai đoạn tích hợp; không mặc định `AICOS-BE` gốc hoặc worktree tạm là cùng một phiên bản.

## 3. Quy tắc nghiệp vụ không được thay đổi

1. Guest xem Home/Menu/chi nhánh/bản đồ/ưu đãi chung không cần đăng nhập hoặc QR.
2. Chỉ session từ QR hợp lệ, đúng chi nhánh, còn OPEN và không khóa checkout mới được thêm/đặt món. Kiểm tra lại ở cả thao tác thêm và submit, không chỉ đổi màu nút.
3. Trước scan có thể xem/tùy chỉnh món nhưng chưa ghi cart. Sau scan quay lại đúng món và giữ lựa chọn đang xem; không tự thêm món mà chưa xác nhận.
4. Một phiên có nhiều Order và một Bill tổng hợp. Thanh toán không đồng nghĩa đã phục vụ xong hoặc tự đóng phiên.
5. Thanh toán ngay = yêu cầu thanh toán Bill hiện tại; thanh toán sau = tiếp tục phiên hợp lệ rồi yêu cầu Bill. Nếu Backend QR legacy đang PayFirst theo Order, ghi BLOCKED, không tự thay chính sách để nối API.
6. Bill PAID hoặc checkout đang khóa: chặn gọi thêm. Không tự mở lại Bill, giải phóng khóa hoặc đóng phiên vì timeout.
7. Guest chọn Cash chỉ gửi yêu cầu thanh toán/hiển thị chờ thu ngân; Guest không xác nhận đã thu tiền. QR chỉ CONFIRMED khi Demo driver phát sự kiện giả lập có nhãn, hoặc Backend thật xác nhận ở giai đoạn sau.
8. Retry giữ operation/idempotency key cho cùng payload; kết quả UNKNOWN phải phục hồi trạng thái trước khi tạo yêu cầu mới. Không đánh dấu FAILED chỉ vì timeout.
9. Guest đăng nhập Customer giữ cart và session hợp lệ; không submit, tạo Order hoặc Payment lần nữa. Đăng xuất xóa dữ liệu cá nhân; chỉ giữ context bàn công khai còn hợp lệ theo policy, không lộ voucher/lịch sử của tài khoản trước.
10. Không đổi branch hoặc scan sang bàn khác một cách âm thầm khi có cart/order/attempt đang xử lý. Yêu cầu xác nhận; context cũ không bị xóa do scan lỗi. Trường hợp cần chuyển món/tiền thật giữ BLOCKED.

## 4. Thiết kế UI/UX và responsive — bắt buộc

### Thiết kế chung

- Dùng `AppTheme`, `AppColors`, `AicosLogo`; nền kem, chữ nâu, caramel cho hành động chính, màu trạng thái có icon/text hỗ trợ.
- Sáu tab đúng thứ tự: **Trang chủ → Menu → Quét QR → Đơn hàng → Thông báo → Cá nhân**. Quét QR nổi bật; badge thông báo và giỏ hàng cập nhật từ state.
- Giữ state/tab/scroll khi điều hướng qua lại; hủy scan quay về context cũ. Bàn đã scan hiển thị rõ branch, tầng/khu và mã bàn.
- Không đổi 5-tab Staff/Cashier thành 6-tab; guest và customer dùng cùng shell, chỉ khác capability và nội dung tài khoản.

### Responsive không phải chỉ thu nhỏ giao diện

| Kích thước logic | Bố cục đề xuất và kiểm tra |
| --- | --- |
| 320–359 dp | Home một cột, Menu 1–2 cột theo chiều rộng thực tế; nav đủ 6 tab, nhãn có thể xuống dòng; sheet cuộn được |
| 360–599 dp | Home một cột, Menu thường hai cột; CTA, giỏ và nav không đè nhau |
| 600–839 dp | Tăng cột theo `maxCrossAxisExtent`; giới hạn chiều rộng form, sheet/dialog không kéo toàn màn |
| Từ 840 dp, tablet ngang | Nội dung có max-width; có thể menu/cart hai pane và map/legend hai pane; vẫn giữ đủ 6 tab theo yêu cầu |

- Dùng `LayoutBuilder`, constraint, `Wrap`, sliver/list/grid builder phù hợp. Không nhân tất cả kích thước theo một tỉ lệ màn hình, không dùng chiều cao cố định cho nội dung biến đổi.
- Test các viewport **320×568, 360×640, 390×844, 430×932, 600×960, 800×1280, 1280×800**; thêm điện thoại ngang **844×390**.
- Test text scale **1.0 / 1.3 / 2.0**, tên món/chi nhánh dài, giá lớn, nhiều topping, badge `99+`, notch và thanh điều hướng hệ thống.
- Không tắt text scaling để che overflow; ô chạm tối thiểu 48×48 logical px, có Semantics/tooltips, lựa chọn không chỉ dựa màu.
- Bàn phím mở: ô ghi chú/đăng nhập và CTA vẫn nhìn thấy qua scroll/inset. Không có RenderFlex overflow, chữ bị cắt mất nghĩa hoặc nút ngoài vùng thao tác.
- Zoom bản đồ phải độc lập scroll trang; có nút +/−/reset để không bắt buộc dùng gesture. Screenshot theo viewport thật, không kéo giãn một ảnh điện thoại thành tablet.

## 5. Kiến trúc tối thiểu đề xuất

- Model và state khách riêng, tái sử dụng Product/option/cart thuần khi thực sự phù hợp. Không dùng Staff permission/session làm Customer identity.
- Controller/notifier theo trách nhiệm: context khách (identity + branch/session), cart/checkout, notifications và map. Không gom toàn bộ nghiệp vụ vào shell/controller khổng lồ; cũng không tạo interface/layer rỗng cho mọi nút.
- Repository Demo có instance/state riêng, inject được clock và scenario; không gọi Backend, Redis hoặc singleton Staff. Main adapter chỉ được gắn khi contract đã đủ; chưa có adapter thì trả unsupported/unavailable, không tạo kết quả Demo.
- Tách snapshot Order/Bill khỏi Menu đang đổi giá. Tiền VND dùng số nguyên, không tính tổng bằng floating point.
- Realtime/Push: chuẩn bị event model, scope và nguồn stream có thể thay; chưa thêm FCM/SDK, xin quyền push hoặc tuyên bố có push thật.
- Indoor Map là dữ liệu theo branch/floor, tọa độ chuẩn hóa, boundary, facility, table marker và version; renderer không hardcode một mặt bằng cho mọi chi nhánh. Chưa tạo API/schema/map editor cho Manager.
- Nếu lưu qua app restart cần dependency/storage mới: trình phương án riêng; chỉ giữ state trong phiên app không được báo thành phục hồi qua process death. Không lưu token/PII vào fixture/log/screenshot.

Tổ chức file theo convention hiện có; ví dụ `lib/screens/customer/`, `lib/widgets/customer/`, `lib/controllers/customer/`, `lib/models/customer/`, `lib/repositories/customer/`. Screen chỉ phối hợp state/điều hướng, widget có trách nhiệm riêng nằm dưới `lib/widgets/`. Đường dẫn là đề xuất, không phải yêu cầu tạo đủ file ngay.

## 6. Thứ tự triển khai, điểm hoàn thành từng bước

| Task | Công việc | Điều kiện hoàn thành |
| --- | --- | --- |
| G0 — Audit/baseline | Đọc AGENTS/source/docs, ghi WIP, route/component/API mapping; chạy baseline analyzer/test và ghi kết quả hiện tại | Có danh sách tái sử dụng, thiếu, cần duyệt; không dùng số test lịch sử thay lần chạy hiện tại |
| G1 — Shell/design | Entry Guest riêng từ UI đăng nhập, sáu tab, theme/logo, state Guest/Customer, shared loading/error components | Không bắt Guest đăng nhập, đủ 6 tab và Back đúng; Staff routes/role guard giữ nguyên |
| G2 — Home/Menu | Branch picker, banner, nổi bật, ưu đãi, tiện ích; tìm không dấu/danh mục, unavailable, chi tiết và option | CTA tương tác; số tiền đúng; chưa scan không ghi cart; support mở sheet thông tin phù hợp, không giả vờ đã gửi tin |
| G3 — QR/session/cart | Fixture QR hợp lệ/không hợp lệ/hết hạn/sai branch; context bàn; chỉnh/xóa cart; xác nhận đặt và retry | Scan Demo có nhãn; chỉ context hợp lệ được submit; nhấn đôi/timeout không tạo đơn trùng |
| G4 — Indoor Map | Từ Home; tầng, zoom/reset, legend và chọn tiện ích; “Bạn đang ở đây” theo bàn scan | Có WC, Bar, thu ngân, cầu thang, lối vào, máy lạnh, ngoài trời, ban công ở vị trí phù hợp từng fixture; không ép mọi tầng phải có đủ mọi tiện ích |
| G5 — Orders/Session Bill | Danh sách/chi tiết/timeline, nhiều lượt, gọi thêm, yêu cầu Cash/QR, invoice/receipt view sẵn có nếu phù hợp | Một Bill phiên; Demo PENDING/FAILED/UNKNOWN/CONFIRMED rõ; không thu riêng Order hoặc tự đóng phiên |
| G6 — Notifications | Đơn hàng/ưu đãi, unread, đọc từng/all, deep link | Chỉ dữ liệu đúng phiên/tài khoản; badge đúng; target cũ/phiên đóng có màn thông báo an toàn |
| G7 — Customer | Demo login/logout, hồ sơ, lịch sử, voucher, sinh nhật, gợi ý sản phẩm | Giữ cart/session khi login; Guest không xem dữ liệu cá nhân; gợi ý Demo được ghi rõ là fixture, không gọi là AI thật |
| G8 — Kiểm thử/ảnh | Test luồng end-to-end Demo, lỗi/retry/offline, responsive, regression Staff và chụp UI | Ghi PASS/FAIL/SKIP/NOT RUN, kèm ảnh render từ app thật và giới hạn thiết bị |
| G9 — Backend handoff | Đối chiếu contract thật theo từng capability, auth/session ownership và Gateway | Chỉ lập mapping/gap; xin duyệt trước khi tích hợp ghi dữ liệu, sửa BE/schema hoặc bật runtime |

Mỗi task xong cập nhật tiến độ/test/file/blocker. Nếu task cần camera/API/policy chưa duyệt, đánh dấu BLOCKED cho phần đó và tiếp tục task độc lập; không dừng cả module.

## 7. Luồng Demo phải chạy được

1. Mở entry khách → Home; đổi branch khi chưa có hoạt động; xem menu/chi tiết mà không scan.
2. Bấm Thêm → được hướng dẫn scan; quét fixture hợp lệ → hiện branch/bàn và quay lại món; xác nhận thêm với option đã chọn.
3. Mở giỏ → đổi lượng, sửa option, xóa; submit một lần; double tap/retry cùng key chỉ sinh một Order.
4. Scenario driver có nhãn **Demo** chuyển RECEIVED → PREPARING → READY → SERVED, đồng thời cập nhật Orders/notification. Không tạo action Guest giả danh Barista/Staff trong UI Main.
5. Gọi thêm tạo Order thứ hai cùng session; Bill tổng hợp đúng một lần theo snapshot, không đổi khi Menu fixture đổi giá.
6. Yêu cầu Cash → chờ thu ngân; QR → PENDING; nút “Kiểm tra lại” chỉ đọc trạng thái. Demo driver riêng mô phỏng xác nhận; không cho Guest tự bấm “Đã thanh toán”.
7. PAID khóa gọi thêm; vẫn hiển thị món chưa phục vụ và trạng thái phiên thực tế; chỉ event Demo đóng phiên đủ điều kiện mới CLOSED.
8. Guest đăng nhập Demo Customer giữa chừng → cart/session/order không mất hoặc nhân đôi; xuất hiện voucher/hồ sơ cá nhân; logout xóa dữ liệu cá nhân.
9. Từ Home mở Indoor Map → chọn tầng/tiện ích, zoom; vị trí bàn theo đúng branch/floor sau scan. Bàn chưa có dữ liệu vị trí thì hiện thông báo, không đặt marker ngẫu nhiên.

Điều khiển scenario lỗi/offline/latency/sự kiện nằm trong fixture/test harness hoặc bảng Demo riêng, không lẫn với nút nghiệp vụ khách và không có trong Main API.

## 8. Bộ test bắt buộc

### Unit/controller

- Context chưa scan, scan sai/hết hạn, phiên CLOSED/PAID/checkoutLocked; invalid scan không phá context đang hợp lệ.
- Các capability Guest/Customer; login không đổi session/idempotency key; logout không rò PII/lịch sử/voucher.
- Giá size/topping, validation min/max và số lượng; cart line khác ghi chú/option không gộp sai; không hardcode mọi món tối đa hai topping.
- Cart/session scope đúng branch và session; branch change cần xác nhận, không chạm cart Staff.
- Hai lần submit/retry/lost ACK: chỉ một Order; UNKNOWN phục hồi trước khi gửi mới.
- Nhiều Order → một Bill, không double count; Cash chờ thu ngân; QR PENDING không thành PAID do timeout; PAID không tự CLOSED.
- Notification read/unread/filter/deep link đúng scope; ưu đãi Guest chung, Customer riêng; event lặp/out-of-order không gây nhân bản hoặc lùi trạng thái.
- Map chuyển floor/branch/marker, missing layout, dữ liệu tiện ích và giới hạn zoom.

### Widget/flow

- Đủ sáu tab, badge/giỏ cập nhật; Back và state qua tab/sheet/dialog; Guest không bị Staff guard kéo về login.
- Toàn luồng mục 7 bằng Demo repository; tất cả CTA chính và retry có hành vi kiểm chứng được.
- Ma trận responsive mục 4; ảnh loading/empty/error/offline và bàn phím mở; assert không có Flutter exception/overflow.
- Main mode không tạo repo/driver Demo, không có nút xác nhận thanh toán giả; thiếu API thì hiển thị không khả dụng.
- Regression login, route Stack, Staff/Barista/Cashier, receipt, gọi thêm, menu và Bill hiện tại. Không sửa/xóa test cũ chỉ để xanh.

### Chạy và phân loại bằng chứng

```powershell
# Format đúng các file Dart do task này sửa, không format cả WIP.
dart format <danh-sach-file-da-sua>
flutter analyze
flutter test --dart-define=AICOS_MAIN_API=false
# Chạy thêm test Main-mode isolation với flag true nếu test dùng cấu hình compile-time.
flutter test <test-file-isolation> --dart-define=AICOS_MAIN_API=true
# Chạy app Demo để thao tác/chụp hình; không bật API thật.
flutter run --dart-define=AICOS_MAIN_API=false
```

- Flutter mock/unit/widget PASS chỉ là bằng chứng Demo/client; không phải Backend E2E, camera scan thật, push thật, AI thật hoặc thanh toán ngân hàng thật.
- SKIP/NOT RUN phải nêu nguyên nhân; không lấy kết quả 810/796 cũ làm kết quả cho module mới.
- Thiết bị chưa sẵn sàng: chụp ảnh từ emulator/render test nếu có, ghi đúng nguồn ảnh; không tạo mockup rồi ghi là screenshot ứng dụng đã chạy.

## 9. Ảnh và tài liệu bàn giao

- Cập nhật `docs/IMPLEMENTATION_LOG.md` sau mỗi task và một tài liệu tiến độ Guest/Customer có bảng G0–G9.
- Lưu screenshot nhỏ gọn trong thư mục chứng cứ được thống nhất; không đưa log/raw video/build/APK vào Git. Ảnh gồm Home Guest/Customer, Menu, options, cart, QR context, map, Orders, Bill/Cash/QR pending, notifications và profile.
- Tối thiểu có bộ ảnh điện thoại nhỏ và tablet; ghi viewport, text scale, Demo, nguồn render và task tương ứng; che dữ liệu thật nếu có.
- Báo cáo component tái sử dụng, file sửa, flow hoạt động, test thực chạy, ảnh, phần chưa làm và phần cần Backend/permission/policy.

## 10. Blocker và gate riêng

| Hạng mục | Làm được trong Demo | Trước khi dùng thật |
| --- | --- | --- |
| Quét QR camera | Fixture chọn/nhập QR có nhãn, kiểm tra toàn flow | Review plugin/native permission/lifecycle, xin duyệt thay cấu hình nếu cần, thử camera thật |
| Map theo branch | Fixture layout cấu hình dữ liệu, không hardcode renderer | Contract layout/version/table mapping do Manager cung cấp; chưa tạo API/editor |
| Customer auth/guest upgrade | Identity giả lập riêng, giữ context trong app | Contract token/customer ownership/session merge và storage được review; không dùng Staff token |
| Dine-in pay-now/pay-later | Bill phiên, Cash chờ thu ngân, QR qua Demo driver | Xác minh QR legacy vs SessionBilling, authority/access token/payment capabilities; thiếu contract thì BLOCKED |
| Voucher/sinh nhật/AI | UI/fixture cá nhân với nhãn Demo | API phân quyền, eligibility/consent/PII; không tự quyết giảm giá hoặc dự đoán AI thật |
| Realtime/push | Event stream Demo + refresh/retry | Auth/scope, dedup, reconnect/resync, foreground/background và permission; không bật hạ tầng |
| Qua app restart | Giữ state trong phiên app và thiết kế phục hồi | Chốt lưu trữ an toàn/TTL/invalid session; không hứa bền vững khi mới lưu RAM |

## 11. Prompt ngắn để giao Claude

> Đọc `AGENTS.md` và toàn bộ `docs/CLAUDE_GUEST_CUSTOMER_MOBILE_PLAN.md`. Triển khai lần lượt G0 → G8 cho AICOS Guest/Customer Flutter, UI và Demo Mode trước. Responsive là tiêu chí bắt buộc theo ma trận viewport/text scale trong kế hoạch, gồm nav 6 tab, tablet và điện thoại ngang. Audit code hiện tại, giữ WIP và không làm lại phần đã đúng. Tái sử dụng theme/logo/component thuần; tách Guest/Customer khỏi Staff auth/state/navigation. Mọi tab/CTA/flow Demo phải tương tác được, gồm session QR, cart, order nhiều lượt, Bill phiên, Cash chờ thu ngân, QR pending và notifications theo scope. Không giả lập thành công trong Main API. Nếu cần camera/plugin/native/API/schema/policy mới, chỉ báo cáo gate và tiếp tục phần độc lập. G9 chỉ lập Backend mapping/gap, chưa tích hợp mutation thật. Không sửa BE/database/Gradle, deploy, commit/push. Chạy formatter, analyzer, Demo tests, Main-mode isolation và regression Staff phù hợp; chụp ảnh ứng dụng thực theo viewport. Cập nhật implementation log sau mỗi task; báo cáo DONE/PARTIAL/BLOCKED và PASS/FAIL/SKIP/NOT RUN đúng bằng chứng. Bắt đầu G0 rồi triển khai các phần đã đủ điều kiện, không dừng ở giao diện tĩnh.
