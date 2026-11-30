# Bàn giao Claude — hoàn thiện thanh toán payOS thật

Ngày audit: **24/11/2026**. Đây là kế hoạch triển khai theo source đã đọc, **không phải phê duyệt bật tiền thật**. Làm lần lượt; mỗi gate cần bằng chứng và phê duyệt đúng phạm vi. Không viết lại phần đã có.

**Yêu cầu người dùng đã làm rõ:** Mobile phải hiện **VietQR thanh toán thật để khách mở app ngân hàng quét trực tiếp**, tự điền đúng tài khoản, số tiền và nội dung của nghĩa vụ thanh toán. AICOS chỉ xác nhận đã thu sau webhook/query payOS hợp lệ. Hiển thị một QR chứa checkout URL **chưa đạt yêu cầu**. Áp dụng cho cả Takeaway theo orderId và Dine-in theo Bill tổng hợp/sessionId.

## 1. Điểm bắt đầu và phạm vi

- Mobile: `D:\ki9\sep490\Sep490\AICOS-Mobile`, `main`, HEAD audit `caa42bd`.
- Backend main trên GitHub: `514ef53212191b67faf1e08094f57ac6117ae5af`, đã merge PR #51. Worktree source được audit: `C:\Users\ASUS\AppData\Local\Temp\aicos-payment-main-integration-20261119`, HEAD `0f52ff8`; merge main giữ các thay đổi này.
- Worktree BE đang có WIP **hủy dòng món/T7** ngoài payOS. Trong lúc audit, Mobile cũng xuất hiện thêm source/test hủy dòng món bên cạnh WIP tài liệu T7. Chốt ownership và baseline lại trước khi làm tiếp; không reset, clean, stash, checkout đè hoặc gộp WIP đó vào Payment.
- Bốn file payOS chưa commit cần review riêng: `docs/PAYOS_STAFF_PAYMENTS.md`, `docs/PAYOS_LIVE_SETUP_PROGRESS.md`, `scripts/Save-PayOsLocalCredentials.ps1`, `scripts/Start-PayOsLocalTunnel.ps1`. Đọc và tái sử dụng phần phù hợp; không tự stage/commit/push.
- Trước khi code, xác minh `origin/main` và tạo **worktree sạch từ main** cho payOS nếu cần. Không sửa BE gốc hoặc copy code Backend vào Mobile. Main có thể tiến thêm sau audit: ghi SHA mới, không giả định các hash ở trên còn là tip.
- Dùng đúng Docker local của Backend main và cấu hình DB theo service. Không quay về PostgreSQL Windows `aicos_db`, không áp kiến trúc/schema cũ vào Backend mới. Cluster local lịch sử `7703616372368646182` chỉ là mốc đối chiếu, phải xác minh thực tế trước mọi thao tác.
- Ưu tiên pilot **Nguyễn Huệ (Q.1)** của tenant `aicos-cashier-local`, theo lựa chọn trước đây. Tenant ID lịch sử `a9bb6a51-d073-4a4b-8c7d-b0f9dd731ef0`; lấy và kiểm lại BranchId bằng nguồn hợp lệ, không đoán ID từ tên.
- Chỉ Cash/QR hiện có. Không Refund, thẻ ngân hàng, Split Bill, Item Transfer V2 hoặc sửa chính sách doanh thu/ca.

## 2. Kết quả audit — phần nào đã có?

| Phần | Bằng chứng source | Kết luận |
|---|---|---|
| Gateway payOS thật | `Infrastructure/PayOs.cs` | Có create/query, HMAC, kiểm checkout/amount/orderCode/receiver; chưa chứng nhận ngân hàng thật |
| QR Takeaway V3 | `TakeawayPayOsEndpoints.cs` | Có read/create/query theo orderId; dùng Payment hiện tại, không tạo Bill mới |
| QR Session Bill | `BillLedgerService.cs`, `BillPayOsService.cs`, `BillWebhookReceiver.cs` | Có payment attempt theo Bill, fingerprint, audit/journal, xác nhận webhook/query và outbox |
| Scope tenant/branch | `PayOsStaffPolicy.cs`, `PaymentSupport.cs: MerchantResolver` | Có pin tenant/receiver và merchant setting theo branch; cần audit cấu hình hiệu lực trước bật |
| Mobile | `MainTakeawayQrRepository`, `MainSessionBillRepository`, hai màn QR | Đã có create/read/query/recovery; chỉ render trạng thái Backend |
| VietQR quét trực tiếp | `GatewayCheckout` chỉ có CheckoutUrl; source `Payment`/`BillAttempt` đang lưu CheckoutUrl, không có trường QR ngân hàng riêng đã xác minh | **CHƯA TRIỂN KHAI** đường truyền/lưu/khôi phục `qrCode` từ payOS tới Mobile; đây là phần bắt buộc cần bổ sung |
| Public ingress | Runbook, Nginx proxy và `Start-PayOsLocalTunnel.ps1` | Đã chuẩn bị/kiểm thử trước đây; chưa xác minh ingress sống trong lượt audit này |
| Secrets | Helper DPAPI | `Test-Path` ở `%LOCALAPPDATA%\AICOS\payos-staff\credentials.dpapi.json` trả **False** trong lượt audit; không đọc/giải mã khóa, không kết luận về secrets trong DB |
| Runtime thật | Tài liệu setup cũ còn chờ nhập khóa/mở ingress | **NOT VERIFIED** hôm nay; không suy ra cấu hình đang chạy từ appsettings hoặc file report cũ |
| Tiền ngân hàng | Chưa có bằng chứng giao dịch thật đã đối soát | **NOT RUN** theo bằng chứng đã đọc |

Các tài liệu cũ chứa số test của nhiều thời điểm, ví dụ 436/1.024. Không dùng làm số regression mới. Mốc gần nhất trước audit này: Mobile **788 PASS/10 SKIP**, analyzer 0; Services Integration **774 PASS/69 SKIP**. Main `514ef53` đã PASS build/test, CodeQL C# và Compose smoke. Những kết quả đó không phải payOS ngân hàng E2E. Dependency Review của PR thiếu Dependency graph vẫn là hạn chế cấu hình riêng, không được đổi thành PASS.

Kiểm tra adapter trong lượt lập plan: formatter 4 file **0 thay đổi**, analyzer **0 issues**, ba file test `payos_payment_test.dart`, `takeaway_qr_payment_test.dart`, `session_qr_payment_screen_test.dart` **17 PASS/0 FAIL/0 SKIP**. Đây là HTTP doubles/widget tests; chưa chạy lại full suite, Backend regression, provider thật hoặc E2E tiền thật. WIP T7 thay đổi đồng thời không thuộc phạm vi chứng nhận của lượt kiểm tra này.

## 3. Đọc trước khi thực hiện

Trong BE:

- `docs/PAYOS_STAFF_PAYMENTS.md`, `PAYOS_LIVE_SETUP_PROGRESS.md`, `PAYOS_LOCAL_WEBHOOK_TUNNEL.md`, `PAYOS_LOCAL_RUNTIME_AND_GIT.md`.
- `Infrastructure/PayOs.cs`, `Features/Payments/{PayOsStaffPolicy,TakeawayPayOsEndpoints,PayOsEndpoints,OnlinePaymentCreation,PaymentSupport}.cs`.
- `Features/SessionBilling/{BillLedgerService,BillPayOsService,BillWebhookReceiver,BillOutboxDispatcher,SessionBillEndpoints}.cs`.
- `Features/Providers/ProviderEndpoints.cs`, `Features/Merchants/MerchantSettingEndpoints.cs`.
- `scripts/Save-PayOsLocalCredentials.ps1`, `Start-PayOsLocalTunnel.ps1`, `Apply-LocalPayOsPayment.mjs`, `Test-PayOsWebhookProxy.ps1`.
- Tests `PayOsTests.cs`, `PayOsBillTests.cs`, `PayOsBillPostgresTests.cs`, `TakeawayPayOsTests.cs`; runner `scripts/Test-SessionBillingPostgres.ps1` và `scripts/tests/session-billing-stack.mjs`.

Trong Mobile:

- `docs/PAYOS_STAFF_INTEGRATION.md`, `SESSION_BILL_INTEGRATION.md`, `TAKEAWAY_QR_INTEGRATION.md`.
- `lib/repositories/main_takeaway_qr_repository.dart`, `main_session_bill_repository.dart`.
- `lib/screens/takeaway_qr_payment_screen.dart`, `session_qr_payment_screen.dart`.
- `lib/utils/payment_checkout_urls.dart`, `lib/widgets/billing/payment_checkout_qr.dart`.
- `test/payos_payment_test.dart`, `takeaway_qr_payment_test.dart`, `session_qr_payment_screen_test.dart`.

Đọc source hiện tại trước tài liệu lịch sử nếu hai nguồn mâu thuẫn. Ghi rõ phiên bản đã đối chiếu.

## 4. Contract tái sử dụng, không tạo Payment/Bill song song

| Luồng | API thực tế | Dữ liệu / tác động |
|---|---|---|
| Takeaway capability/recovery | GET `/api/v1/payments/staff/takeaway/{orderId}/payos?branchId=...` | Snapshot V3: `available`, `canCreate`, `state`, `attempt`, `qrPayload`; đọc, không gọi provider |
| Tạo Takeaway payOS | POST cùng path | `{branchId, amount}`, `Idempotency-Key` 16–80 ký tự ASCII chữ/số/`-`/`_`; amount nguyên VND đúng Order; có ghi ledger và gọi provider |
| Query Takeaway | POST cùng path + `/{paymentId}/query?branchId=...` | Gọi payOS và có thể xác nhận tiền; **mutation tài chính**, không phải smoke read-only |
| Bill tại bàn | GET `/api/v1/payments/bills?sessionId=...` | Quote/fingerprint hoặc Bill đã lưu; source hiện tại không lưu Bill DRAFT chỉ vì GET |
| Tạo QR Bill | POST `/api/v1/payments/bills/{billId}/payments/qr` | `{sessionId, fingerprint, providerCode:"PayOS"}`, `Idempotency-Key` 8–80 ký tự; có ghi attempt/freeze nghĩa vụ |
| Query QR Bill | POST `/api/v1/payments/bills/{billId}/payments/{paymentId}/query` | Có thể chuyển PAID; scope Bill và bằng chứng provider bắt buộc |
| Hóa đơn đã trả | GET `/api/v1/payments/bills/{billId}/invoice` | Chỉ được trả khi PAID/CLOSED và không cần reconciliation |
| Webhook | POST `/api/v1/payments/payos/webhook` | Public, xác thực HMAC phía Backend; phân biệt reference Bill/Order, chống trùng |
| Browser | GET `/api/v1/payments/payos/return`, GET `/payos/result` | Staff return chỉ đọc, trang kết quả trung lập; proxy phải ép legacy return read-only |
| Provider config | GET/POST `/api/v1/payments/providers`, PUT `/{id}`, PATCH `/{id}/status` | Policy `PlatformAdmin` = **SuperAdmin của AICOS**; thay đổi cấu hình cần gate |
| Merchant config | GET/PUT `/api/v1/payments/merchant-settings` | PUT cần **BrandAdmin của AICOS**; branch override ưu tiên brand-wide |

Không nhầm quyền Admin GitHub, tài khoản AICOS SuperAdmin và chủ kênh payOS. Không tự tạo JWT, reset tài khoản hoặc dùng khóa giả để vượt quyền.

Đừng mặc định mọi GET đều read-only: GET transaction legacy có đường expire/write đã được audit trước đây. Preflight ưu tiên các snapshot đã kiểm chứng, không probe bằng ID giao dịch thật vào endpoint chưa rõ side effect.

### 4.1. Phần bổ sung bắt buộc: bank QR snapshot, tương thích client cũ

Các tên dưới đây là **đề xuất contract cần Claude chốt từ code**, chưa phải field đã tồn tại:

- Gateway tiếp nhận `data.qrCode` trong response tạo link đã xác minh chữ ký của payOS. Bổ sung nullable `BankQrPayload` vào `GatewayCheckout` theo cách các constructor/provider khác vẫn hoạt động.
- Xác minh QR là payload EMV/VietQR, có cấu trúc/CRC hợp lệ và dữ liệu tài khoản/số tiền/nội dung liên kết đúng response đã ký, request và payment reference. CRC chỉ kiểm định dạng, không thay HMAC hoặc bằng chứng nhận tiền. Không encode lại `checkoutUrl` rồi gọi đó là VietQR.
- Persist snapshot gắn đúng **Payment hiện có** cho Takeaway và **BillAttempt hiện có** cho Dine-in. Sau commit response có thể bị mất; restart phải trả lại cùng QR của cùng attempt, không gọi Create lần nữa. Không nhét vào Description đang dùng cho metadata, không đổi nghĩa CheckoutUrl.
- Theo source đã đọc, phương án tối thiểu có thể cần hai cột nullable trên hai bảng hiện có, ví dụ `BankQrPayload`; Claude phải kiểm mapping/schema thật rồi trình EF migration additive + SQL expand/verify/rollback. Không tạo Payment/Bill entity hoặc service mới. Chưa duyệt áp schema lên database vận hành; schema test cũng phải đúng gate/target.
- Bổ sung field tùy chọn riêng, ví dụ `bankQrPayload`, và capability/format tương ứng vào response Takeaway và Bill payment. Giữ `checkoutUrl` và ý nghĩa `qrPayload` V3 hiện có để không phá client cũ: repository Takeaway hiện kiểm `qrPayload == attempt.checkoutUrl`. Không thay nội dung field đó âm thầm; nếu cần version mới, làm additive/versioned và giữ endpoint cũ.
- Mobile mới ưu tiên bank QR đã xác minh; hiện thông tin người nhận/ngân hàng, số tiền và nội dung đúng snapshot Backend, trạng thái PENDING và nút kiểm tra. Thiếu bank QR thì hiển thị đang khôi phục/chưa hỗ trợ, không gắn nhãn QR ngân hàng cho link checkout. Checkout chỉ có thể là hành động phụ được ghi rõ, không phải tiêu chí hoàn thành.
- Khi PAID/FAILED/hết hạn/Unknown không rõ hiệu lực, không để QR cũ tiếp tục được quảng bá như một yêu cầu thanh toán mới. Không tự tạo QR khác để thay thế attempt chưa đối soát; tiền đến trễ vẫn đi qua reconciliation.
- Existing pending attempts trước rollout có thể chưa lưu bank QR. Trình chính sách phục hồi: query lại cùng reference và chỉ dùng dữ liệu provider hỗ trợ thực sự; nếu API query không trả QR thì không giả định sẽ lấy được, không tạo payment link mới. Giữ trạng thái cần xử lý/checkout riêng cho legacy; gate rollout phải kiểm số lượng các attempt này.

Danh sách file cần đánh giá thêm ở BE: `Infrastructure/Gateways.cs`, `Infrastructure/PayOs.cs`, `Domain/Payments.cs`, `Features/SessionBilling/BillLedger.cs`, DTO Payment response/BillContracts, `PaymentsDbContext` và migration mới; shared save-checkout paths của Bill/Order. Ở Mobile: thêm parse/capability vào `SessionBillPayment` và Takeaway repository, cập nhật hai màn QR, tái sử dụng QR renderer với nền trắng/quiet zone và tương phản tốt. Không tự dựng ảnh QR bằng AI hoặc gọi dịch vụ ảnh chứa tài khoản/key ra ngoài.

## 5. Các điểm bắt buộc giải quyết trước pilot

1. **Không có sandbox payOS riêng.** Tài liệu tích hợp chính thức hiện xác nhận API production; vì vậy tạo thử/chuyển thử phải coi là thao tác thật và cần gate. Không dùng nội dung marketing nói sandbox để thay hợp đồng kỹ thuật. [payOS môi trường test](https://payos.vn/docs/moi-truong-test/).
2. **VietQR trực tiếp là yêu cầu bắt buộc.** Response payOS có `qrCode`; source hiện tại chỉ giữ `checkoutUrl`. Hoàn thiện mục 4.1 trước khi báo READY: truyền/lưu/khôi phục QR provider thật, chặn payload sai hoặc stale, giữ tương thích client cũ. Không tự dựng QR tài khoản cố định hoặc tự áp migration. [Response tạo link chính thức](https://payos.vn/docs/api/).
3. **Cờ chung hai luồng.** `Payments:PayOs:StaffPaymentsEnabled` dùng cho Takeaway và Bill, không có hai cờ độc lập trong source audit. Bật pilot ở branch có thể làm cả hai khả dụng. Nếu chỉ được duyệt một luồng, phải có guard server đã review; không coi việc ẩn nút Mobile là chặn API. Trình rõ tác động này khi xin gate bật.
4. **Giới hạn chi nhánh phải là cấu hình Backend hiệu lực.** `MerchantTenantId` chỉ pin tenant. Dùng merchant setting đúng BranchId, audit các setting brand-wide/branch override và mọi đường legacy/Web create. Không bật tenant-wide rồi tuyên bố chỉ Nguyễn Huệ. Các tenant/branch khác phải bị từ chối trước khi gọi provider.
5. **Scripts rollout cũ không phải nguồn runtime hiện tại.** `Apply-LocalPayOsPayment.mjs` có guard Dispatcher OFF; runtime sau đó đã có phê duyệt Dispatcher ON. Tunnel script cũng pin image/digest. Không chạy nguyên script để ép runtime về mốc cũ; cập nhật preflight từ snapshot hiện tại, giữ các cờ đã duyệt, không xóa guard để chạy cho qua.
6. **Crypto master key phải giữ ổn định.** Provider secrets đã mã hóa trong DB cần `SecretProtector`/`Payments__SecretKey` hiện có. Không đổi key mã hóa/JWT/mật khẩu service roles khi recreate Payments. DPAPI là lớp nhập/lưu cục bộ, không thay thế mã hóa server hoặc cấu hình provider trong DB.
7. **Ingress tạm không phải hạ tầng production.** Quick Tunnel đổi hostname, không có uptime guarantee. Dùng cho pilot có giám sát; vận hành dài hạn cần HTTPS ổn định. Không bật email/browser challenge trên webhook machine-to-machine. [Cloudflare Quick Tunnels](https://developers.cloudflare.com/tunnel/get-started/quick-tunnels/).

## 6. Kế hoạch thực hiện theo gate

### R0 — Baseline chỉ đọc

- Ghi HEAD/remote SHA, WIP, container ID/image, DB host/port/name/schema/cluster, flag hiện tại và trạng thái các worker. Không xuất connection string/secret. Không dùng report ngày 20/11 để giả định runtime ngày 24/11.
- Kiểm tra Docker Engine, Gateway/Payments/Ordering/Identity/Reporting health; port thực tế. Không tự start/recreate service trong gate chỉ đọc.
- Xác minh đúng tenant/branch, tài khoản Cashier đã đổi mật khẩu đầu tiên, quyền SuperAdmin/BrandAdmin hợp lệ và chủ kênh/ngân hàng nhận do người dùng xác nhận.
- Kiểm tra presence/ACL của file DPAPI và secret store, không giải mã/in key trong report. Kiểm tra process/tunnel hiện hữu để tránh mở trùng; không dựa PID console cũ.
- Schema/ACL đọc đối chiếu EF model và runtime. PayOS đang tái sử dụng ledger hiện có; không mặc định cần migration mới. Nếu thiếu schema/grant hoặc muốn thay đổi scope tài chính, báo BLOCKED đúng phần.
- Đầu ra: `REAL_PAYOS_R0_READINESS.md`, bảng READY/MISSING/STALE và đề xuất thay đổi chính xác. Không gọi provider, đăng nhập tạo token, query payment có thể ghi, hoặc sửa DB ở bước này.

### R1 — Chuẩn bị source, runbook và hồi quy cô lập

- Làm trên worktree sạch; review/port có chọn lọc WIP payOS, không đưa hủy dòng món vào image thử tiền. Giữ API cũ, Demo Mode và UI hiện có.
- Triển khai phần VietQR trực tiếp ở mục 4.1 bằng contract additive; trình migration nếu thiếu nơi lưu snapshot. Được chuẩn bị code/test/schema proposal; chưa áp vào DB vận hành. Giữ capability/feature mới OFF cho đến khi schema và đầy đủ gate đã được duyệt.
- Bổ sung test thiếu cho branch-only/legacy guards, handshake, lost ACK và amount mismatch trước khi sửa logic. Nếu cần sửa code, giữ thay đổi nhỏ và đúng service.
- Tạo runner bảo vệ DB test: kiểm container ID, system identifier, DB name, host/port, network, volume riêng trước DDL/fixtures. Không dùng database vận hành hoặc DB test Windows. Schema test cũng cần phạm vi duyệt riêng trước khi apply.
- Kiểm thử provider HTTP doubles và PostgreSQL/Redis thật riêng biệt; tuyệt đối không đưa khóa payOS thật vào fixture Mock hoặc log CI. Fake signed callback chỉ dùng trong stack test, không bắn vào webhook vận hành.
- Đầu ra: diff nguồn, test matrix và runbook. Các test skip thiếu hạ tầng là SKIP, không báo E2E PASS.

### R2 — Gate A: nhập khóa kín và cấu hình kênh ở trạng thái chưa cho tạo giao dịch

**Cần người dùng duyệt:** console nhập khóa, backup cần thiết, provider/merchant config ghi DB và runtime config tối thiểu.

- Dùng helper đã review để nhập ẩn Client ID, API Key, Checksum Key và số tài khoản nhận. Không nhận khóa qua chat, command line, `.env` tracked, transcript hoặc Markdown. Nếu file đã tồn tại, xác minh trước; không overwrite/rotate ngầm.
- Có thể dùng `Save-PayOsLocalCredentials.ps1 -SelfTest` cho sentinel sau review; đây không kiểm chứng khóa thật.
- Lập diff cấu hình, backup thích hợp và kiểm restore trên DB test trước thay đổi vận hành. Dùng API admin hiện có và mã hóa server; không sửa bảng provider bằng SQL ad hoc.
- Cấu hình provider tắt trước, merchant đúng BranchId chưa cho tạo, tenant/receiver đúng. Cấu hình seed trong environment không tự cập nhật provider row đã có.
- Xác nhận quyền AICOS: thiếu SuperAdmin hoặc BrandAdmin thì dừng phần cấu hình, không nâng quyền giả.
- Chưa bật `StaffPaymentsEnabled`, chưa tạo link, chưa chuyển tiền. Ghi report chỉ bằng flags/HasKey/fingerprint hoặc số tài khoản đã che.

### R3 — Gate B: HTTPS giới hạn và đăng ký webhook

**Cần duyệt riêng:** mở ba route ra Internet, proxy/tunnel cụ thể, cập nhật URL runtime cần thiết, gọi đăng ký webhook payOS.

- Tái sử dụng proxy Nginx non-root/read-only, bind loopback `127.0.0.1:18081` nếu còn phù hợp. Chỉ công khai POST webhook, GET return, GET result; chặn auth/admin/create/Cash/Swagger/internal và mọi path/method khác.
- Source helper `-Check`/`-Run` và hash cloudflared phải được đối chiếu lại; nếu guard stale, sửa/kiểm thử rồi trình diff, không bypass. Lượt audit này chưa duyệt chạy `-Run`.
- Probe return không orderCode/không paymentId: header read-only và no-store đúng; result không tin query `status=PAID`. Kiểm fingerprint không có thay đổi tiền.
- Đăng ký/verify webhook bằng tài khoản kênh hợp lệ và HTTPS đã duyệt. `POST /confirm-webhook` thay đổi cấu hình kênh và gửi sample, nên thuộc gate; sample hợp lệ phải được ACK nhưng không tạo Payment/Bill giả. Sample sai chữ ký phải bị từ chối. [payOS API](https://payos.vn/docs/api/).
- URL callback, return, result phải khớp policy source và hostname hiện tại. Đổi tunnel hostname phải cập nhật/verify lại; không tự bật tạo mới khi URL chưa sẵn sàng.
- ACK webhook chỉ sau khi xử lý đã được ghi an toàn/idempotent; xác minh HMAC và business identity trước khi chấp nhận thanh toán. [Webhook payOS](https://payos.vn/docs/du-lieu-tra-ve/webhook/).

### R4 — Gate C: cập nhật Payments và bật đúng phạm vi pilot

**Cần duyệt riêng:** image/config/merchant enable/flag/worker thay đổi và phạm vi hai luồng được mở.

- Xác nhận image build từ commit đã review. Kiểm schema/ACL compatibility, `MigrateOnStartup=false`, encryption key và service credentials giữ nguyên. Nếu pending migration không thuộc payOS, không apply kèm.
- Chỉ thay service thật sự cần thiết; không `docker compose up` toàn stack hoặc dùng Compose base có `MigrateOnStartup=true`. Snapshot/backup/restore phải đạt trước thay đổi; giữ image cũ để recovery có kiểm soát.
- Với kênh được chọn: whitelist tenant/branch hiệu lực và kiểm các branch khác không được create qua Staff lẫn API legacy. Nếu giới hạn chưa chứng minh được, giữ OFF.
- Giữ các cờ Cashier Shift/Serving/Item Transfer và worker khác như snapshot đã duyệt; không dùng script cũ để tắt Reporting dispatcher hiện có.
- Chỉ bật worker/outbox cần thiết theo phạm vi duyệt và sau khi kiểm idempotency. Tách trạng thái provider đã xác minh tiền, Ordering đã ACK và Reporting đã nhận; không dùng UI PAID để kết luận tất cả đồng bộ.

### R5 — Gate D: pilot tiền thật trên điện thoại

**Mỗi nghĩa vụ thử cần duyệt:** branch, actor, order/session/Bill ID mới, số tiền, ngân hàng nhận, số lần chuyển tối đa và thời điểm. Không tự chọn số tiền hoặc dùng món/bill cũ để thu lại tiền.

1. Nối điện thoại bằng runner `scripts/run-local.ps1` hiện có; xác minh Gateway/ADB trước. Không yêu cầu đổi IP/Firewall nếu chưa chứng minh cần thiết.
2. Ưu tiên **Takeaway mới** trước: tạo/xác nhận đúng Order, đọc capability, Backend tạo một attempt PENDING với amount và bank QR snapshot. Mobile hiện VietQR; khách dùng app ngân hàng trên thiết bị thứ hai quét trực tiếp, kiểm đúng người nhận/số tiền/nội dung, rồi người dùng thực hiện một lần chuyển đã duyệt. Mở trang payOS bằng camera không thay thế ca quét ngân hàng này.
3. Đối chiếu chứng cứ provider/ngân hàng → payment status/receipt → Order/settlement → collection outbox → Reporting. Mobile chỉ hiển thị xác nhận từ Backend; GET refresh hoặc POST query phải dùng đúng attempt.
4. Sau khi Takeaway PASS và có phê duyệt nghĩa vụ thứ hai, thử **Dine-in mới có nhiều Order**: Bill gốc theo sessionId, đúng fingerprint, một QR cho toàn Bill, không thu riêng từng Order.
5. Sau PAID chặn gọi thêm; trạng thái phục vụ vẫn độc lập. Đóng phiên chỉ khi backend xác minh đủ phục vụ, không tự đóng từ webhook/UI. Không yêu cầu chuyển thêm tiền để test lại callback.
6. Nếu timeout/unknown/receiver hoặc amount mismatch: dừng tạo mới, giữ attempt/reference/key, đọc và đối soát. Không đổi sang Cash, tạo QR mới, release nghĩa vụ hoặc tự sửa ledger để vượt lỗi.

### R6 — Nghiệm thu và vận hành ổn định

- Ghi số tiền **delta** trước/sau theo branch, provider, transaction identity. Takeaway dùng Payment; Dine-in dùng Bill attempt/ledger tương ứng, không đếm cả hai như hai khoản thu.
- Reporting phải nhận đúng một collection fact; QR thuộc báo cáo branch, **không phân bổ vào Cash drawer/shift** theo chính sách hiện tại. Không thay cách tính doanh thu hoặc backfill khoản Cash cũ cho khớp test.
- Khi đã có giao dịch thật, không giả xóa dữ liệu để cleanup. Dùng ID đối soát, chứng từ đã che và audit; hoàn tiền/chuyển trả nếu phát sinh là quyết định riêng, không tự triển khai Refund.
- Pilot qua Quick Tunnel chỉ được gắn nhãn **LIVE PILOT VERIFIED** theo các ca đã thử. Mở vận hành thường trực cần HTTPS ổn định, giám sát callback/outbox, backup, owner và runbook xử lý sự cố đã duyệt.

## 7. Test matrix bắt buộc

| Nhóm | Ca kiểm tra | Nơi chạy / điều kiện PASS |
|---|---|---|
| Auth/scope | Cashier hợp lệ; role bị thu hồi; chưa đổi mật khẩu; Barista; khác branch/tenant | Backend + Gateway cô lập; bị chặn trước provider I/O khi không hợp lệ |
| Admission | Hai create đồng thời; mất ACK; app kill/reopen; retry cùng nghĩa vụ | Một attempt/provider orderCode; không tạo link/giao dịch thứ hai |
| Bill | Nhiều Order; fingerprint stale; gọi thêm đồng thời thu QR; Bill đã PAID | Tổng đúng, không bỏ sót món và không thu lại |
| Chứng cứ | Chữ ký sai, payload bị đổi, sai receiver/currency/amount/orderCode/reference; top-level trạng thái giả | Không PAID, có trạng thái cần đối soát phù hợp |
| Delivery | Callback trùng/đến trễ; webhook và query cùng lúc; service crash/restart | Một lần ghi nhận tiền; giữ audit; không reset thành PENDING |
| Recovery | Lost ACK tạo link, CheckoutUrl chưa có, query provider timeout/429/5xx, Redis mất kết nối | Giữ Pending/Unknown; không tự FAILED hoặc retry create mù; provider success cuối cùng đồng bộ được |
| Cash/QR | QR pending tranh Cash, failed/expired chưa rõ tiền, tiền đến sau khi thoát màn | Không thu đôi; không tự release/chuyển phương thức |
| Browser/proxy | Forge `status=PAID`, path traversal, sai method, route admin, sample confirm-webhook | Browser không ghi PAID; allowlist đúng; sample không sinh tiền |
| VietQR trực tiếp | Payload không phải URL, chữ ký/cấu trúc/CRC, tài khoản/số tiền/nội dung bị đổi, QR thiếu hoặc stale, restart/lost ACK, legacy client V3 | Snapshot provider đúng cùng attempt; app ngân hàng đọc đúng; không fake QR hoặc tạo attempt mới; client cũ vẫn dùng được contract cũ |
| Reporting | Duplicate event, lost ACK, worker restart, branch scope | Tổng delta ledger bằng fact đã ACK đúng một lần; QR không vào két Cash |
| Mobile | Creating/Pending/Unknown/Failed/Confirmed; retry/reopen; Bill và Takeaway; 360/393/430, chữ lớn | Giữ theme, thông tin rõ, không cho xác nhận QR thủ công hoặc tự PAID |
| Tiền thật | Quét trực tiếp bằng app ngân hàng cho một Takeaway rồi một Bill nhiều Order, đúng phạm vi từng gate | App ngân hàng tự điền đúng thông tin trước chuyển; chứng cứ tiền thật, Backend và Reporting khớp; không gọi Mock/checkout URL là quét VietQR PASS |

Không gửi callback giả hoặc chạy concurrency/crash/destructive fault-injection vào ledger vận hành. Các ca lỗi nặng chạy trong stack test riêng, không dùng kênh tiền thật.

Lệnh cơ sở (không tự suy ra đã được duyệt schema test):

```powershell
# Mobile
flutter analyze
flutter test --dart-define=AICOS_MAIN_API=false

# BE, từ worktree sạch đã review
dotnet test tests/AICOS.Services.IntegrationTests
dotnet test tests/AICOS.Services.IntegrationTests --filter "FullyQualifiedName~PayOsTests|FullyQualifiedName~PayOsBillTests|FullyQualifiedName~TakeawayPayOsTests"
```

Đọc và review runner trước `scripts/Test-SessionBillingPostgres.ps1 -Run` hoặc `node scripts/tests/session-billing-stack.mjs`: chúng có thể tạo schema/fixtures, không chạy trong R0. Chỉ sử dụng sau gate schema test và preflight target PASS. Provider doubles, HTTP TestServer, JWT tự ký test, PostgreSQL thật, Gateway E2E, thiết bị thật và ngân hàng thật phải được báo riêng; focused tests không cộng lần nữa vào full-suite count.

## 8. Tắt tạo mới và khôi phục

- Có vấn đề thì dừng admission mới theo cờ/setting đã duyệt. Không xóa attempt, journal, outbox, provider keys hoặc merchant binding.
- Khi còn pending/unknown/late-money, giữ callback HTTPS và khả năng query bằng key cũ hoạt động cho đến khi đối soát xong. Không rollback về image không hiểu Bill payOS.
- Nếu ingress hỏng, ghi nhận downtime và dùng quy trình query/reconciliation; không tạo link thay thế. Thay URL webhook cần verify lại, giữ creation OFF trong khoảng chưa sẵn sàng.
- Không tắt global provider/đổi key ngầm nếu nó làm hỏng query/callback của tiền đang chờ. Kiểm chứng thực tế từng đường recovery sau khi tắt admission.
- Không tự chạy rollback SQL, `down -v`, reset volume, rotate credentials, gỡ role hoặc xóa tiền. Dọn tài nguyên TEST đúng marker riêng; chứng từ thật giữ nguyên.

## 9. Output Claude phải bàn giao

- `REAL_PAYOS_R0_READINESS.md`: base SHA, scope và bảng contract thực tế, blocker/credentials chỉ ghi presence.
- `REAL_PAYOS_TEST_RESULTS.md`: từng ca PASS/FAIL/SKIP/NOT RUN/BLOCKED, loại hạ tầng, commit và log/evidence không secret.
- `REAL_PAYOS_ACTIVATION_RUNBOOK.md`: lệnh chính xác theo target đã kiểm, config diff, gate approvals, backup/restore và rollback/dừng admission.
- Nếu cần schema bank QR snapshot: proposal EF/SQL additive và bằng chứng apply/replay/rollback trên test được duyệt; chưa apply DB vận hành. Ghi rõ contract additive, migration và cách xử lý attempts cũ thiếu QR.
- `REAL_PAYOS_PILOT_RESULT.md`: chỉ sau thử thật; IDs/amount đã duyệt, tiền nhận thực tế, ledger/Ordering/Reporting delta và phần chưa đối soát. Che thông tin nhạy cảm.
- Cập nhật `PAYOS_STAFF_PAYMENTS.md` ở BE, `PAYOS_STAFF_INTEGRATION.md` và `IMPLEMENTATION_LOG.md` ở Mobile. Không báo production-ready chỉ vì source/test Mock đã PASS.
- Không commit/push/deploy nếu chưa được yêu cầu riêng.

## 10. Prompt mở đầu để giao Claude

> Đọc toàn bộ tài liệu này và source được liệt kê. Mục tiêu bắt buộc: Mobile hiện VietQR thật để khách quét trực tiếp bằng app ngân hàng, trả đúng tiền và Backend tự xác nhận bằng payOS; QR chứa checkout URL chưa đạt. Không làm lại Payment đã có. Bắt đầu R0 chỉ đọc và R1 trong phạm vi chuẩn bị/source/test an toàn trên worktree sạch; giữ WIP T7 và payOS cũ. Hoàn thiện contract/snapshot/recovery bank QR theo mục 4.1, giữ tương thích Web FE/Mobile cũ. Trình EF migration/SQL nếu cần và chờ duyệt trước apply. Trình bảng blocker và kế hoạch lệnh cụ thể trước Gate A/B/C/D. Không yêu cầu tôi gửi khóa qua chat. Chưa nhập khóa thật, mở tunnel, thay provider/runtime, bật luồng hoặc tạo/chuyển tiền cho đến khi tôi duyệt đúng gate. Nếu cần chính sách mới, dừng riêng phần đó và tiếp tục phần độc lập. Báo từng loại test thật sự đã chạy, không dùng Mock, checkout URL hoặc CI xanh để tuyên bố ngân hàng thật thành công.
