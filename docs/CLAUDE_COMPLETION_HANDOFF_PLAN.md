# AICOS — kế hoạch bàn giao phần chưa hoàn chỉnh cho Claude

Ngày chốt: **24/11/2026**. Đây là kế hoạch tiếp tục từ code hiện có, không phải yêu cầu viết lại dự án hoặc phê duyệt toàn bộ nghiệp vụ/migration.

## 1. Chỉ dẫn cho Claude

Bạn tiếp tục AICOS Flutter Staff Mobile và Backend .NET Microservices. Đọc file này, kiểm tra Git/source/tài liệu mới nhất, rồi làm các task độc lập đã đủ chính sách. Không audit lại toàn dự án từ đầu và không viết lại phần DONE.

- Giữ UI/theme, logo AICOS, tiếng Việt, Demo Mode và kiến trúc hai repository riêng. Tách widget/responsibility cho dễ debug.
- Backend chỉ code trong repository/worktree Backend; không đặt Backend trong Mobile.
- Tái sử dụng API/Web contract; chỉ thêm endpoint khi thiếu thật. Không phá endpoint/DTO cũ để phục vụ riêng Mobile.
- Không apply migration/GRANT hoặc sửa dữ liệu vận hành nếu chưa có phê duyệt riêng. Không sửa migration đã chốt. Không tự reset database, xóa audit/ledger hoặc chuyển schema.
- Không tự bật feature, provider, tunnel công khai, chạy giao dịch thật hoặc deploy. Mỗi gate có phạm vi riêng; duyệt thiết kế không đồng nghĩa duyệt rollout.
- Không commit/push/merge khi chưa được yêu cầu rõ trong lượt làm việc tương ứng. PR Backend #50 được yêu cầu **giữ mở, chưa merge main**.
- Ghi BLOCKED đúng phần phụ thuộc quyết định; tiếp tục các task độc lập khác. Không hỏi lại những chính sách đã chốt ở mục 4.
- Sau mỗi task cập nhật Markdown: file/API sửa, thay đổi hành vi, test thực sự chạy và blocker. Phân biệt PASS/FAIL/SKIP/NOT RUN/BLOCKED; không cộng các lượt test chồng lặp.

**Bắt đầu bằng T0 → T1 → T2.** Các task cần nghiệp vụ mới ở T5–T10 chỉ hoàn thiện phương án và test plan trước khi xin duyệt, không tự triển khai mutation đang BLOCKED.

## 2. Đúng repository, branch và database

| Nơi | Trạng thái tại thời điểm bàn giao | Cách xử lý |
| --- | --- | --- |
| `D:\ki9\sep490\Sep490\AICOS-Mobile` | `main`, HEAD `bbf5596`; có WIP CRUD/recovery/UI/tests/docs chưa commit | Giữ WIP; có test mới chưa có trên remote Mobile |
| `%TEMP%\aicos-payment-main-integration-20261119` | Worktree Backend tích hợp; branch `be/payment-main-integration-20261119`, HEAD đã push `ba68a28` | Đây là source Backend mới nhất của luồng CRUD vừa kiểm thử |
| `D:\ki9\sep490\Sep490\AICOS-BE` | Branch `be/cashier-dashboard-migration-review`; còn WIP V2 cũ | Chỉ đối chiếu ban đầu; không mặc định đây là cùng source với worktree tích hợp |
| `AICOS-BE-local` và worktree khác | Checkout/task cũ | Không dùng làm Backend chuẩn, không xóa hoặc copy đè |

Backend remote: `https://github.com/KushinoAkira/AICOS-BE.git`. Mobile remote: `https://github.com/KhoaCo/AICOS-Mobile.git`.

Hai commit Backend gần nhất:

- `37204b3`: cancellation ACL, guarded CRUD rollout và kiểm thử/tài liệu.
- `ba68a28`: biên bản xác minh push. [PR #50](https://github.com/KushinoAkira/AICOS-BE/pull/50) vẫn mở tại lần kiểm tra.

**Đừng chỉ nhìn tên thư mục rồi code nhầm branch.** Chạy `git worktree list`, `git branch --show-current`, `rtk git status`, `rtk git log` trước. Nếu môi trường không còn worktree Temp, lấy branch đã push và đối chiếu WIP còn lại trước khi tiếp tục; không tự clone main rồi bỏ mất công việc chưa merge.

Database main mới dùng **Docker `aicos-main-postgres`, cluster `7703616372368646182`, database/schema riêng theo service** như `aicos_ordering.ordering`, `aicos_kitchen.kitchen`, `aicos_payment.payment`. Mô hình `aicos_db.public` trong tài liệu cũ thuộc giai đoạn Backend trước; **không áp mô hình đó vào stack main mới**. Xác minh connection string thực tế bằng cách che secrets trước mọi thao tác; không đụng PostgreSQL Windows.

Gate SQL CRUD đã chạy **8/8 PASS**: thêm 6 bảng rỗng/79 cột trong Ordering/Kitchen, giữ dữ liệu cũ. Không chạy lại vì đọc thấy các tài liệu lịch sử còn ghi “chưa apply”. SQL chạy lại an toàn hay không phải theo guard/history thực tế, không theo tên file.

## 3. Những phần đã làm — không viết lại

| Phần | Bằng chứng/phạm vi đã đạt | Chưa được suy rộng thành |
| --- | --- | --- |
| Identity/chi nhánh/bàn/menu/cart/order | Đã nối Main API, giữ Demo; menu và customization đã có dữ liệu | Mọi màn/mọi trạng thái đều đã test trên máy thật |
| Hủy cả đơn trước Bar | API, journal/receipt, RBAC, idempotency, retry/recovery; local đã bật | Hủy từng ly, hủy CupV1 hoặc override món đã pha |
| Giảm giá thủ công | API và Mobile %/VND, audit, fingerprint/revision, checkout guard; local đã bật | Loyalty tự động, cộng dồn promo hoặc giảm về 0đ |
| Mobile CRUD recovery | Giữ key/body/operation đúng scope trong bộ nhớ, cảnh báo thoát; giữ lý do sau GET lỗi; phân biệt dependency 503 | Journal bền vững sau khi app bị kill |
| Chuyển cả phiên sang bàn trống | Source durable protocol và E2E cô lập đã có | Ghép hai phiên có khách; hoặc runtime local đã bật dispatcher |
| Nhóm tách nháp | Tạo/xem/sửa/gộp/xóa phân bổ nháp đã có API/test | Đã thanh toán được từng nhóm |
| Session Bill/Cash/QR | Bill gốc tổng hợp nhiều orders; source payment/idempotency/outbox/close guard đã có | QR ngân hàng thật đã kiểm chứng, PAID tự đóng bàn |
| Kitchen admission recovery | Source outbox/receipt/reconciliation và test cô lập đã có | Chỉ Redis reconnect là đủ; hoặc các worker local đang ON |
| CupV1/Claim/Pickup/Serve | Core, Admission V2, đồng bộ và UI đã code/test ở phạm vi riêng | Đã được phép bật toàn bộ ở vận hành |
| Receipt K80 | Đã có source/preview/adapter theo tài liệu hiện có | Đã kiểm thử máy in thật |

Kết quả mới nhất đã có, **không phải yêu cầu báo lại như vừa chạy**:

- Flutter: **762 PASS / 10 SKIP**, analyzer **0 issues**, ngày 24/11.
- Backend bốn project: **1.031 PASS / 69 SKIP / 0 FAIL**, ngày 24/11. Integration 756/69; Identity 210; BuildingBlocks 15; Smoke 50. Smoke/InMemory không phải PostgreSQL E2E.
- CRUD stack cô lập: **26 nhóm PASS / 1 nhóm chính sách BLOCKED**; operations stack **44 PASS / 2 BLOCKED**, các lượt trước đó. Không cộng hai bộ thành một kết quả E2E mới.
- Local runtime CRUD: **13 nhóm smoke chỉ đọc PASS**, checkpoint 23/11; không phải thử hủy/giảm giá trên đơn thật.
- Máy thật 24/11: OPPO CPH2333, Android 13, 1080×2412, density 480, font scale 1.0. Build/cài/mở app PASS; USB reverse và Android → Gateway HTTP PASS; người dùng xác nhận đăng nhập Cashier thành công. Log process tại lúc quan sát: 0 Flutter error/crash/layout assertion.
- Quan sát được hóa đơn PAID nhưng chưa phục vụ đủ nên nút đóng phiên bị khóa. Chỉ là bằng chứng UI/guard hiển thị, chưa phải nghiệm thu toàn luồng Cash/QR/close trên máy thật.
- Bàn S01 tại chi nhánh đang xem bị `billing.legacy_payment`/thông báo cần đối soát dữ liệu cũ. Không được sửa ledger, xóa đơn hoặc giả PAID để bỏ chặn.
- CRUD ghi dữ liệu trên điện thoại **chưa được nghiệm thu**. Có cửa sổ nổi che app và màn hình thay đổi trong lúc quan sát; không dùng ảnh cũ để bấm tọa độ. Chưa xác nhận giao món/hủy/giảm giá/thanh toán từ công cụ.

## 4. Quy tắc đã chốt — giữ nguyên

1. Một phiên có nhiều orders và một Bill gốc. Dine-in thanh toán theo Session Bill, không thu riêng từng order; Takeaway theo `orderId`, không tạo Bill entity chỉ để in.
2. Payment và phục vụ độc lập. PAID không tự đóng phiên; chỉ đóng khi Backend xác minh đủ tiền, đủ phục vụ và không còn trạng thái cần đối soát.
3. Sau PAID chặn gọi thêm; hoàn tất phiên rồi mở phiên mới. Không trộn legacy/QR PayFirst với V2.
4. QR chỉ thành công theo bằng chứng Backend/provider; không suy từ redirect, hết spinner hoặc timeout. Không thu Cash chồng lên QR chưa rõ kết quả.
5. Giảm giá thủ công có lý do/người thao tác; không cộng promo, không về 0đ. Sau thêm/hủy món, thu ngân kiểm tra và lưu lại, không tự áp lại phần trăm.
6. CupId giữ ổn định; Kitchen quản lý preparation/custody. Timeout/mất mạng không tự release Claim hoặc reservation.
7. Giai đoạn chuyển món đã chốt chỉ ly chưa pha/chưa Claim, hai phiên OPEN cùng chi nhánh; giữ Order/Ticket/Cup history và bảo toàn nghĩa vụ tiền. Không động Bill PAID.
8. QR chưa phân bổ vào ca thu ngân; báo cáo riêng theo chi nhánh. Không tự bắt buộc mở ca Cash nếu enforcement Backend đang OFF.
9. Bill khách không có dòng “Còn phải thu”; UI Cashier được hiện số dư. In/reprint không đổi Payment. Không thêm thẻ ngân hàng, thuế/phí hoặc QR minh họa.
10. Máy in thật đã được người dùng cho để sau. Không nâng thành task ưu tiên.

## 5. Thứ tự triển khai

### T0 — Chốt baseline và cập nhật đúng trạng thái

**Làm ngay, chỉ đọc trước.**

- Xác minh bảng ở mục 2 bằng Git/source/config hiện tại. Đọc checkpoint mới trước tài liệu audit cũ; rà lại mapping chỉ chỗ source đã thay đổi.
- Kiểm kê WIP, staged files, test fixtures và flags. Bốn file payOS trong worktree tích hợp còn chưa commit; WIP gốc V2 đã được đối chiếu 84 file ở lần bàn giao, con số có thể thay đổi sau đó.
- Không coi WIP là rác. Không `reset --hard`, `clean -fd`, xóa worktree, đổi nhánh đè file hoặc stash toàn bộ tùy tiện.
- Ghi bảng ngắn DONE/PARTIAL/BLOCKED/NOT RUN theo module và source branch. Không viết thêm một bản audit Phase 1 đầy đủ.

**Nghiệm thu:** xác định một source làm việc đúng; phần nào nằm ở worktree nào; không mất WIP hoặc thay database/runtime.

### T1 — Đồng bộ source Mobile và bộ E2E liên repo

**Có thể làm ngay; Git publication cần yêu cầu riêng.**

- Review và hoàn tất WIP Mobile CRUD/recovery đang có, không viết lại. Đối chiếu `main_operations_repository.dart`, hai repository hủy/giảm giá, hai screen tương ứng, common pop scope và ba file test CRUD.
- Backend `--crud` gọi `test/table_crud_live_stack_test.dart` qua biến **`AICOS_MOBILE_WORKSPACE`**. File này hiện chưa được push Mobile; clone Mobile main đơn thuần chưa chạy được test đó. Tài liệu phải ghi rõ dependency và cách chọn workspace.
- Chuẩn bị danh sách commit Mobile chọn lọc; không đưa `.env`, APK/log/dump/DPAPI vào Git. Chỉ commit/push khi người dùng yêu cầu; Backend #50 không tự merge.
- Khi source thay đổi, formatter/analyzer/test liên quan trước; chạy full suite khi cần regression.

**Nghiệm thu:** runner tìm đúng fixture/source; lỗi thiếu workspace rõ ràng trước khi tạo stack; không tuyên bố clean-clone E2E nếu Mobile chưa publish. Không copy Flutter code vào repo BE.

### T2 — Nghiệm thu CRUD hiện có trên máy thật

**Ưu tiên tiếp theo; không cần thiết kế lại API.**

- Dùng `scripts/run-local.ps1`/`check-local.ps1`, xác minh đúng thiết bị, Main API, chi nhánh và USB reverse. Không chạy Compose mặc định toàn stack vì có cấu hình migration khác overlay.
- Điều khiển qua trạng thái UI mới nhất hoặc hướng dẫn người dùng; dừng chạm tự động khi người dùng đang thao tác. Không xử lý cửa sổ ứng dụng khác.
- Kiểm tra Chi tiết bàn, menu ba chấm, form giảm giá, điều kiện hủy, thông báo khóa theo trạng thái, loading/error/retry/back. Mở form trước, không tự xác nhận mutation trên đơn đang dùng.
- Muốn test ghi: trình fixture rõ ràng và xin duyệt trước nếu dùng Docker local đang giữ dữ liệu. Ưu tiên stack disposable/test riêng với tài khoản/phiên/order có nhãn TEST; không sửa/xóa S01 cũ để làm fixture.
- Nghiệm thu ghi trên test: giảm VND/%/gỡ giảm, không promo/0đ, đổi món yêu cầu review; hủy cả đơn trước Bar, sau Bar phải từ chối; mất ACK retry cùng key; quyền/sai chi nhánh; đóng/mở màn và app background.
- Không tự giao món để mở khóa đóng phiên; serving phải theo bằng chứng/nghiệp vụ của fixture.

**Nghiệm thu:** bảng ca thử + API/log thực tế + phân biệt dữ liệu legacy bị chặn với lỗi mạng. Tiền đúng Backend, không payment trùng. Ca nào chưa chạy ghi NOT RUN.

### T3 — Hoàn thiện recovery Mobile qua app kill

**PARTIAL; đọc contract trước khi code.**

- Hiện lệnh hủy/giảm giá chưa rõ kết quả được giữ trong bộ nhớ, chưa bảo đảm qua process kill. Đối chiếu cơ chế tương tự của QR/transfer để tái sử dụng.
- Thiết kế intent/journal tối thiểu nếu cần: operation/key/hash, scope tenant/user/branch/session/order, trạng thái xác minh. Không lưu password/JWT/provider secrets hoặc toàn bộ response tài chính không cần thiết.
- Mở lại phải GET bằng chứng mới; không tự phát lại mutation, tự đánh dấu thất bại hoặc tạo key mới khi kết quả cũ chưa rõ. Không hiện biên nhận cũ như trạng thái mới nhất.
- Nếu cần API lookup/correlation mới hoặc thay đổi thời hạn lưu/quyền phục hồi, trình contract và gate đó trước; tiếp tục các task không phụ thuộc.

**Nghiệm thu:** kill trước gửi, sau commit trước ACK, đổi user/branch, logout/login, hai lệnh đồng thời, response sai scope/version; không sinh lệnh hay thu tiền trùng.

### T4 — Chuyển bàn, Kitchen recovery và Dashboard runtime parity

**Source đã có, chưa coi là thiếu chức năng để viết lại.**

- Đối chiếu durable table-transfer, Kitchen admission, Dashboard/Reporting và Cashier Shift với source/runtime flags. Các dispatcher Admission/Transfer/Cup không được bật bởi gate CRUD vừa qua.
- Xác minh migration/history/ACL và machine auth đã đủ chưa. Nếu thiếu: xuất SQL/diff/backup/rollback plan, chờ gate; không tự tạo lại bảng.
- Chạy test cô lập: chuyển cả phiên sang bàn trống, Kitchen offline, replay/lost ACK, hai người chuyển, add/close/payment cùng lúc. Giữ phiên và Bill gốc; table transfer không phải occupied merge.
- Dashboard: kiểm tra Reporting có thực sự chạy/API flag phù hợp chưa trước khi kết luận Mobile lỗi. Đối soát trên fixture có số tiền biết trước; không ghi lại ledger/fact vận hành cho khớp.
- Cash precheck vẫn do Backend quyết định và revalidate khi thu. QR không vào Cash drawer/ca khi chưa có chính sách mới.

**Nghiệm thu:** source test PASS riêng; runtime activation phải được duyệt riêng; báo rõ flag OFF/permission/data blocker. Không dùng số tổng lịch sử cố định làm kỳ vọng cho dữ liệu hiện tại.

### T5 — CupV1/Serving từng ly và Multi-Staff

**Core đã làm; policy/rollout còn BLOCKED.**

- Đọc `CUP_SERVING_V2_IMPLEMENTATION.md`, conditional approval, Cup UI/usability và code thật. Reuse schema/core 4 Kitchen + 2 Ordering đã có, không dựng lại đề xuất 5+2 cũ.
- Trình chính sách TTL/cadence, evidence và quyền Manager resolve/reassign/reprepare. Không tự thu hồi ly khi timeout/mất mạng; không mở override không audit.
- Chốt Dine-in close eligibility theo Cup obligations, transfer/location version và legacy guard; không sửa Payment/Bill tùy ý để mở feature.
- Kiểm tra Barista accept/start/print, Staff claim/renew/release/pickup/serve, fencing/version và outbox/inbox/reconciliation. Hai Staff chỉ một người claim; người cầm ly không bị tự thay.

**Nghiệm thu sau duyệt:** full HTTP/PG/Redis/Gateway/Mobile E2E, lost ACK/process kill/stale fence/late events/hold/transfer; Web thật chỉ báo PASS khi có source và đã chạy. Giữ feature OFF cho tới gate rollout.

### T6 — Item Transfer V2: chốt và tích hợp WIP

**PARTIAL, ở BE gốc; không làm lại từ design-only report cũ.**

- So sánh `ITEM_TRANSFER_V2_IMPLEMENTATION.md`/code WIP gốc với worktree tích hợp. Đã có unit manifest/prepare/finalize/projection và ba migration trong WIP; chưa được coi đã publish hoặc triển khai.
- Lập patch/dependency list trước khi đưa sang source tích hợp; không copy đè snapshot/migration. Không áp dụng DB vận hành.
- Xác minh một CupId chỉ có một owner chịu tiền; giữ Order/Ticket/Cup source; Quote/Freeze/PAID đúng từng unit, source giảm bằng target tăng, không double count.
- Trình các quyết định còn thiếu: source về 0đ, promo/discount/tax/fee, tem/relabel, WholeOrder/PayFirst, Manager xử lý reservation mơ hồ. Không mở ngoài MVP đã chốt.

**Nghiệm thu:** Gateway HTTP chuyển thật trên test, hai người chuyển, Bar claim/print/serve vs reservation, Cash/QR freeze vs transfer, crash mọi commit boundary, replay/reconcile và close eligibility hai phiên. Chưa đủ các bằng chứng này không báo READY.

### T7 — Hủy từng ly và sửa món đã submit

**BLOCKED: cần duyệt contract/state/schema.**

- Dùng proposal A/B trong `TABLE_CRUD_REMAINING_CONTRACTS_FOR_APPROVAL.md`. CupTask hiện chưa có cancelled state; không dùng Review như cancelled hoặc xóa Cup khỏi manifest bất biến.
- Đề xuất GET eligibility + POST selected CupIds/versions + GET/retry operation; Kitchen reserve/commit/abort, Ordering giữ audit và effective quantity/manifest amendment.
- Sửa món đề xuất cancel eligible unit + replacement có CupId mới; **cần người dùng chốt giá gốc hay giá Menu hiện tại, lượt gọi mới hay replacement và compensation khi một nửa thất bại**.
- Sau thay đổi món, manual discount phải review; không sửa Bill PAID, không reset món đã pha/giao.

**Nghiệm thu sau duyệt:** chọn một trong nhiều ly giống nhau, Bar race, key conflict/lost ACK, không pha/in/claim/serve ly đã hủy, nghĩa vụ tiền và lịch sử nhất quán.

### T8 — Ghép hai phiên có khách

**BLOCKED: người dùng chưa chọn nghĩa của “ghép”.**

- Trình hai lựa chọn: liên kết chỗ ngồi nhưng giữ Bill riêng, hoặc gộp nghĩa vụ về một phiên/Bill sống sót. Không gọi liên kết UI là đã gộp hóa đơn.
- Với gộp thật, cần contract owner Cup/Bill từ T6, trạng thái kết thúc của source Bill/session, eligibility cùng chi nhánh và saga/audit/recovery. Không giả source PAID, không xóa Bill cũ.

**Nghiệm thu sau duyệt:** không mất món/Claim/Sticker, chỉ một nghĩa vụ thu mỗi ly, bất biến tổng tiền, nguồn không còn bị thu sau chuyển, race payment/add/close/Bar và restart từng service.

### T9 — Thu tiền theo nhóm tách

**BLOCKED: draft allocation không phải payment contract.**

- Giữ một Bill gốc. Không mở `paymentAvailable` hoặc tự tính số dư ở Flutter.
- Trình phân bổ discount/phí/thuế, quy tắc làm tròn VND, khi nào freeze toàn Bill, QR PENDING đồng thời, nhóm đã trả có được sửa không và cách thu phần còn lại.
- Chỉ sau duyệt mới làm quote/freeze/Cash/QR/status/settlement theo group revision, audit và chống thu trùng. Không tự mở Refund.

**Nghiệm thu:** tổng net các nhóm đúng root Bill; mixed Cash/QR, duplicate callback/retry, concurrent group payments, không đếm doanh thu hai lần và không thu order riêng ở bàn.

### T10 — Đóng phiên sau khi hủy hết, không còn tiền thu

**BLOCKED: cần chính sách no-charge close.**

- Trình Bill/session terminal states và quyền Cashier/Manager. Đề xuất permit minh bạch sau tất cả cancellation COMPLETED, không custody/attempt/funds/reconciliation và fingerprint mới dưới lock.
- Không tạo Payment 0đ hoặc giả PAID để vượt paid-proof guard hiện tại. Không thay guard đóng phiên chung khi chưa duyệt.

**Nghiệm thu sau duyệt:** hủy hết, pending cancellation, tiền đã nhận, late webhook, add order vs close, hai người đóng; đầy đủ audit/lý do.

### T11 — payOS thật

**Source/test adapter đã có, real-provider setup/transaction chưa hoàn tất.**

- Đọc `PAYOS_LIVE_SETUP_PROGRESS.md`, `PAYOS_STAFF_PAYMENTS.md`, Mobile `PAYOS_STAFF_INTEGRATION.md` và bốn file WIP chưa commit. Không tự thay provider bằng Mock rồi báo tiền thật PASS.
- Chi nhánh được người dùng chọn để thử payOS là **Nguyễn Huệ (Q.1)**; không suy ra được phép bật cho Hồ Con Rùa (Q.3) đang dùng ở lần test điện thoại.
- Chỉ kiểm tra metadata của kho secrets DPAPI; prompt nhập ẩn, không yêu cầu keys qua chat hoặc in keys. Tình trạng keys phải xác minh mới; PID/console cũ trong tài liệu không phải trạng thái hiện tại.
- HTTPS tunnel hiện mới có chuẩn bị; thực thi public ingress từng bị automatic approval review từ chối vì phạm vi trước đó chỉ preparation. Cần gate thực thi rõ ràng; không dùng đường vòng. Chỉ allowlist webhook POST và hai GET return/result đã thiết kế.
- Tách gate: HTTPS ingress → cấu hình kênh/merchant/webhook → bật branch/provider → **duyệt một giao dịch với order/số tiền rõ ràng** → đối soát. Không coi duyệt bước trước là duyệt bước sau.
- Return/result không tự PAID; webhook HMAC/dedup, timeout/status query, concurrent Cash/QR, no double Ledger/Reporting phải đạt trước tiền thật. Không tự Refund hoặc đổi payment cũ.

**Nghiệm thu:** bằng chứng giao dịch provider/ngân hàng thật khớp Payment/Bill/Reporting đúng một lần. Mock và real báo tách biệt; không công khai secrets hoặc chuyển branch scope.

### T12 — In K80, Web compatibility và CI/Git đóng việc

- K80: hoàn thiện phần preview/mock nếu còn lỗi theo `CUSTOMER_RECEIPT_K80.md`; snapshot đúng món/giá/topping, QR chỉ URL thật, tạm tính/PAID tách rõ. **Máy in thật để sau** theo yêu cầu người dùng.
- Web FE chưa clone. Chỉ kiểm tra API contract/legacy guards được; muốn báo Web E2E cần repo và môi trường thật. Không bỏ guard để Web cũ gọi hủy/giao trực tiếp.
- PR #50 từng FAIL Dependency Review với annotation repo chưa hỗ trợ/chưa bật Dependency graph. Chủ repo xử lý quyền/cấu hình; không tắt workflow hoặc bỏ check để merge. Kiểm tra CI mới theo đúng SHA, không dựa trạng thái cũ.
- Khi được yêu cầu Git: chỉ stage phần đã review/test, giữ WIP khác, không push main hoặc merge PR nếu chưa được duyệt. Không đưa secrets/dump/log/generated build vào commit.

## 6. Tài liệu cần đọc theo thứ tự

**Mobile** — đọc mới trước:

1. `AGENTS.md`, `docs/IMPLEMENTATION_LOG.md`.
2. `TABLE_CRUD_COMPLETION.md`, `TABLE_CRUD_LOCAL_RUNTIME.md`, `TABLE_CRUD_MOBILE_UX_VALIDATION.md`.
3. `SAFE_ORDER_CANCELLATION.md`, `SESSION_MANUAL_DISCOUNT.md`, `TABLE_CRUD_RECOVERY.md`.
4. `SESSION_BILL_INTEGRATION.md`, `CASHIER_BILL_PAYMENT_UI.md`, `CASHIER_SHIFT_MANAGEMENT.md`, `CASHIER_HOME_DASHBOARD.md`.
5. `PAYOS_STAFF_INTEGRATION.md`, `ITEM_TRANSFER_V2_INTEGRATION.md`, `MOBILE_CUP_SERVING_USABILITY.md`, `CUSTOMER_RECEIPT_K80.md`.

**Backend worktree tích hợp** — các tên dưới đây ở `docs/`:

1. `TABLE_CRUD_GIT_CHECKPOINT_20261124.md`, `TABLE_CRUD_LOCAL_GATE_RESULT_20261123.md`, `TABLE_CRUD_LOCAL_RUNTIME.md`/JSON.
2. `TABLE_CRUD_E2E_EVIDENCE.json`, `TABLE_CRUD_VALIDATION_20261123.md`, `TABLE_CRUD_REMAINING_CONTRACTS_FOR_APPROVAL.md`.
3. `SAFE_ORDER_CANCELLATION_IMPLEMENTATION.md`, `SESSION_MANUAL_DISCOUNT_IMPLEMENTATION.md`; ba package `proposals/order-cancellation`, `proposals/session-discount`, `proposals/crud-prerequisites`.
4. `SESSION_BILL_IMPLEMENTATION.md`, `CUP_SERVING_V2_IMPLEMENTATION.md`, `KITCHEN_ADMISSION_RECOVERY_IMPLEMENTATION.md`, `CASHIER_SHIFT_MANAGEMENT.md`, `CASHIER_HOME_DASHBOARD.md` nếu hiện có trên branch đã xác minh.
5. `PAYOS_LIVE_SETUP_PROGRESS.md`/script WIP, `PAYOS_STAFF_PAYMENTS.md`.

**BE gốc có WIP V2:** `ITEM_TRANSFER_V2_IMPLEMENTATION.md` và code/migration tương ứng là bản tiếp theo của `ITEM_TRANSFER_TECHNICAL_VALIDATION.md`. Tài liệu design-only cũ không đủ để kết luận V2 chưa có code. Thiếu tài liệu ở branch nào thì tìm đúng worktree, không tự suy ra chức năng không tồn tại.

## 7. Lệnh kiểm tra và tiêu chuẩn hoàn tất mỗi task

Mobile:

```powershell
rtk git status --short --branch
flutter analyze
flutter test --dart-define=AICOS_MAIN_API=false
# Chạy máy thật sau khi Backend/USB đã sẵn sàng:
powershell -ExecutionPolicy Bypass -File scripts/run-local.ps1
```

Format **file Dart vừa sửa**, không format/đổi file cũ ngoài scope tùy tiện. `--dart-define=AICOS_MAIN_API=false` ở full regression là chủ đích cho các test Demo; app thật Main API mặc định true.

Backend: chạy build/test project liên quan, rồi các project regression phù hợp. Kiểm tra 32 mục manifest SQL/EF theo đúng quy ước từng package; không sửa checksum để che thay đổi ngoài review. Chỉ dùng runner PG/Redis có guard cluster/container/network/port/volume/credentials test. Không set connection test sang database vận hành để làm test hết SKIP.

Với task có sửa state/tiền/concurrency cần test thực chất: cùng key/sai body, hai actor, stale version, timeout trước/sau commit, mất ACK, restart/replay, sai quyền/branch, migration repeat/rollback refusal và hồi phục không tạo trùng. Dùng `NOT RUN` nếu chưa có hạ tầng, không đổi tên mock test thành E2E.

Mỗi task trả lại:

1. Đã sửa gì và vì sao; không nhận phần DONE cũ là công việc mới.
2. File/API/flag/schema liên quan và ảnh hưởng Mobile/Web.
3. Test command + count/exit + loại test + phạm vi môi trường.
4. Những gì chưa kiểm tra hoặc còn BLOCKED.
5. Chính xác gate nào cần duyệt tiếp; SQL/diff/tác động/verify/rollback phải cụ thể trước thao tác vận hành.

## 8. Danh sách quyết định cần người dùng duyệt

| Quyết định | Đề xuất để trình, chưa được tự chốt | Chặn task |
| --- | --- | --- |
| Dữ liệu test máy thật | Fixture TEST riêng/stack cô lập; mutation local cần scope rõ | T2 |
| Cup cancellation | Cancel marker/revision và manifest amendment; không xóa Cup | T7 |
| Sửa món đã gửi | Cancel + replacement; cần chọn giá, lượt gọi và compensation | T7 |
| TTL/Manager custody | Không auto-release; evidence/override/audit minh bạch | T5/T6 |
| Ghép bàn | Seating group hay gộp nghĩa vụ; source session/Bill kết thúc thế nào | T8 |
| Split-group payment | Làm tròn, freeze, pending QR, nhóm đã trả, phần còn lại | T9 |
| No-charge close | Trạng thái Bill/session và quyền đóng không thu tiền | T10 |
| payOS thật | Ingress, merchant/webhook, branch, giao dịch/số tiền cụ thể tách gate | T11 |
| Database/feature rollout | Backup/restore, checksum/SQL, ACL, worker và gate runtime riêng | Mọi task cần rollout |
| Xuất bản Git/merge | Scope commit/push và merge riêng; PR #50 hiện giữ mở | T1/T12 |

Kế hoạch này **không phải phê duyệt** các dòng trong bảng. Hoàn thiện tối đa phần đã đủ contract, bảo vệ dữ liệu và báo rõ phần còn chờ quyết định.
