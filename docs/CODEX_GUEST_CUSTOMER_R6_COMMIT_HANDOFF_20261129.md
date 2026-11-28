# Bàn giao Codex — Guest/Customer R6: thông báo (29/11/2026)

Claude **không** commit/push. R6 nằm trong worktree riêng, chưa commit, chỉ chạm Mobile (không đổi Backend/DB/Gateway/`aicos-main`).

- Worktree: `C:\Users\ASUS\AppData\Local\Temp\aicos-mobile-guest-r6-20261128` (detached tại `27c26d5` = đầu nhánh `mobile/guest-r2-r3-20261125`, đã gồm R5). **Commit R6 chồng lên `mobile/guest-r2-r3-20261125`** (hoặc lên `main` sau khi Mobile PR #1 được merge).
- Patch dự phòng (áp lên `27c26d5`): `mobile-guest-r6-20261129.patch` ở thư mục ghi chú phiên.
- Kế hoạch và quyết định đã duyệt ("Theo khuyến nghị" D1–D5): `docs/GUEST_CUSTOMER_R6_CONTRACT_AND_PLAN_20261128.md`.

## Làm gì

Tab Thông báo có hai nguồn, **không bao giờ hiện lẫn nhau**:

- **Khách vãng lai** (chưa đăng nhập): Backend không có hộp thư cho khách, nên app tự tạo thông báo từ những gì nó thấy (đơn của bàn đổi trạng thái, bàn đã thanh toán), mỗi trạng thái một lần, **chỉ lưu trên máy này và mất khi đóng ứng dụng** (ghi rõ trên màn hình). Bàn đã có sẵn lịch sử đơn không bị đổ hàng loạt thông báo cũ.
- **Thành viên** (đã đăng nhập): hộp thư của máy chủ `GET /api/v1/customers/me/notifications` (50 mới nhất), "đã đọc" `POST …/{id}/read` và `…/read-all`, cập nhật lạc quan và **hoàn lại + báo lỗi** nếu máy chủ từ chối. Đăng xuất hoặc refresh token bị từ chối → hộp thư thành viên rỗng (bàn/giỏ giữ nguyên), thông báo cục bộ của khách trở lại. Đổi tài khoản không bao giờ thấy hộp thư của người trước.
- Cập nhật hộp thư thành viên: khi mở tab, khi app quay lại (`onResumed`), và khi kênh trực tiếp của bàn báo đơn/thanh toán đổi (D1: không có realtime xuyên bàn, không timer). Đọc lại lỗi thì **giữ danh sách đang hiện**.
- Bấm thông báo của thành viên: đơn còn ở bàn hiện tại → mở đơn; đơn đã thanh toán/phiên bàn đã đóng → mở màn **Chi tiết thông báo** riêng của thông báo đó (`NotificationTargetKind.history` → `CustomerNotificationDetailScreen`: tiêu đề, giờ, nội dung, và đơn tương ứng trong lịch sử khớp theo `orderCode`, kèm nút tới Lịch sử đơn hàng). Trước đó là màn "không còn hiệu lực", rồi từng mở chung một danh sách lịch sử cho mọi thông báo; người dùng thử trên máy thấy cụt/giống nhau nên đã đổi. `CustomerNotification` có thêm `orderCode`. Thông báo của khách vẫn có màn hết hạn.
- Điểm/hạng thành viên **đọc lại** khi mở tab Tài khoản, khi app quay lại và khi hộp thư có thông báo mới (`refreshIdentity(force: true)`), vì điểm được cộng sau thanh toán chứ không phải lúc đăng nhập (R5 chỉ đọc một lần nên máy hiện 3 trong khi máy chủ là 8). Có chốt `_disposed` cho `CustomerContextController`.
- Không có khuyến mãi (D3): bộ lọc "Ưu đãi" ẩn ở Backend thật; không có OS push/FCM (D5).

## File (11 sửa + 3 test mới, +425/−52 và file mới)

| File | Ý nghĩa |
| --- | --- |
| `lib/controllers/customer/customer_notification_controller.dart` | hai nguồn tách biệt, `load/refresh`, `markRead/markAllRead` bất đồng bộ có hoàn lại, `resolve`, an toàn sau dispose |
| `lib/repositories/customer/customer_repository.dart`, `demo_customer_repository.dart` | thêm `markNotificationRead`, `markAllNotificationsRead`; `tableOrdering()` có `notifications=true` |
| `lib/repositories/customer/main_customer_mappers.dart`, `main_customer_repository.dart` | ánh xạ thông báo máy chủ và thông báo cục bộ (trạng thái đơn, bàn đã thanh toán), gọi hộp thư thành viên |
| `lib/controllers/customer/customer_hub.dart`, `lib/screens/customer/customer_shell.dart` | đọc lại hộp thư khi quay lại app và khi mở tab |
| `lib/screens/customer/customer_notification_detail_screen.dart` (mới), `lib/models/customer/customer_models.dart` | màn chi tiết thông báo thành viên; `orderCode` trong model |
| `lib/screens/customer/customer_notifications_tab.dart` | ghi chú cho khách, ẩn lọc Ưu đãi, lỗi thao tác, tự dựng lại khi quyền năng tới |
| `test/customer/member_notifications_test.dart` (mới, 15), `member_notifications_ui_test.dart` (mới, 28), `table_ordering_fixtures.dart`, `main_customer_repository_test.dart`, `main_table_ordering_repository_test.dart` | máy chủ giả có hộp thư theo tài khoản; hợp đồng, đọc/đọc hết/hoàn lại, UI 8 viewport × 3 cỡ chữ |
| `test_live/member_notifications_live_test.dart` (mới) | opt-in, chỉ stack cô lập |

Commit gợi ý: `feat(mobile): notifications tab — guest status alerts on the device, member inbox from the Backend`.

## Kiểm chứng

- `flutter analyze` 0 vấn đề; `flutter test test/customer` → **407 PASS** (trong worktree R6).
- **Stack cô lập thật** (Gateway 18090, Identity + Ordering + Kitchen + Payment + CustomerEngagement), `test_live/member_notifications_live_test.dart` **1/1 PASS**:
  - khách: "Đã nhận đơn" rồi "Đang pha chế" xuất hiện trên điện thoại qua kênh trực tiếp khi barista nhận đơn; đọc hết → 0 chưa đọc;
  - thành viên: sau khi barista nhận đơn hộp thư vẫn rỗng (Backend **không** tạo thông báo "đang pha chế"); khi pha xong → "Đơn đã sẵn sàng" tới **không cần gọi làm mới**; thu tiền mặt Bill phiên → "Đã thanh toán", "Hoàn tất"; đọc một, đọc hết, đọc lại từ máy chủ đều khớp.

## Phát hiện/giới hạn đã biết

- **Backend chỉ tạo thông báo thành viên cho Sẵn sàng / Đã thanh toán / Hoàn tất** (ít nhất các loại đã quan sát; không có "đã nhận" hay "đang pha chế"). Khách vãng lai vì vậy thấy nhiều bước hơn thành viên. Muốn đồng nhất cần Backend thêm loại thông báo, ngoài phạm vi R6.
- Số chưa đọc tính từ danh sách đã tải (50 mới nhất), **không** dùng endpoint `unread-count` (lệch so với chữ trong kế hoạch).
- Thông báo thành viên do Backend tạo bất đồng bộ qua event bus: có thể trễ vài giây sau khi đơn đổi, và sự kiện phát sau commit chưa bền (đã ghi ở đề xuất outbox).
- Thành viên chỉ thấy thông báo mới khi mở tab / quay lại app / có tín hiệu đơn-thanh toán của bàn đang ngồi; đơn đổi trạng thái ở bàn khác (chưa ngồi) chỉ thấy lúc mở tab.

## Chưa kiểm chứng

- Điện thoại thật (Android, bản tích hợp cây chính + R2–R6, trỏ stack cô lập): **đã thử và ổn** (29/11/2026) — khách thấy "Đã nhận đơn / Đang pha chế / Đã pha xong / Đã phục vụ" theo từng bước bếp, thành viên thấy "Đơn đã sẵn sàng / Đã thanh toán / Hoàn tất" không cần làm mới, màn chi tiết từng thông báo đúng đơn, đọc/đọc hết còn sau khi đăng nhập lại, đăng xuất làm hộp thư biến mất, điểm 8 khớp máy chủ. Tắt app rồi đăng nhập lại: đã đọc còn. Thư mục tích hợp cũ `aicos-mobile-integration-20261128` đã hỏng sau dọn `%TEMP%`; bản dùng là `aicos-mobile-integration-20261129` (cây chính + file R2–R6).
- Chưa thử trên `aicos-main` (dịch vụ khách của nó đang dừng, DB chưa có khách).
- Thông báo hủy đơn/hoàn tiền của thành viên (loại chưa quan sát), nhiều thành viên cùng bàn, mạng yếu/chuyển mạng, iOS.

## Lưu ý khi commit

- Không stage `linux/` và `macos/` generated plugin files; `git checkout -- linux macos lib/widgets/billing` nếu xuất hiện (`dart format` đổi nhầm `cashier_shift_summary.dart`).
- **Commit từ worktree R6**, không từ cây chính: worktree đã chứa cả code lẫn docs R6 (`docs/CODEX_GUEST_CUSTOMER_R6_COMMIT_HANDOFF_20261129.md`, `docs/GUEST_CUSTOMER_R6_CONTRACT_AND_PLAN_20261128.md`, dòng R6 ở `GUEST_CUSTOMER_PROGRESS.md`, mục R6 ở `IMPLEMENTATION_LOG.md`, nền là bản docs của nhánh). **Không chép đè** `GUEST_CUSTOMER_PROGRESS.md`/`IMPLEMENTATION_LOG.md` từ cây chính `AICOS-Mobile/docs`: bản đó cũ hơn bản trên nhánh.
- File mới cần `git add` (ngoài docs): `lib/screens/customer/customer_notification_detail_screen.dart`, 2 test trong `test/customer/` và `test_live/member_notifications_live_test.dart`.


## Codex local commit verification (2026-11-29)

- Source/test commit: `d9fd11b663a69f6b020e3b569d2caf0cd7c4b315`, parent exactly `27c26d5`, on `mobile/guest-r2-r3-20261125`; 17 approved Dart files. Only the live-test file needed formatter output changes.
- Actual rerun: **flutter analyze: 0 issues; flutter test test/customer --concurrency=2: 407 PASS / 0 SKIP / 0 FAIL**. The live test was not executed, and real-device/isolated-stack evidence above is the earlier handoff validation, not a new Codex E2E run.
- Docs are taken from this R6 worktree; no older primary docs were copied over them. No Backend access/change, main WIP change, deployment, migration, push or PR edit in this pass. linux/, macos/ and cashier_shift_summary.dart are excluded. Push awaits separate user approval.
