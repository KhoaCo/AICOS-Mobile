# R6 — Thông báo (khách vãng lai và thành viên): contract và kế hoạch (28/11/2026)

**Implementation update (2026-11-29):** D1-D5 were approved as recommended; R6 is committed locally as `d9fd11b663a69f6b020e3b569d2caf0cd7c4b315`, not pushed/deployed. The proposal below is retained for context. The implementation counts unread items from the 50 loaded notifications, without cross-table member realtime or OS push; see the handoff for measured behavior.

## 1. Contract Backend đã đọc (nền `c20a77e`, qua Gateway `/api/v1`)

| Việc | Endpoint | Ghi chú đã xác minh trong code |
| --- | --- | --- |
| Danh sách | `GET /customers/me/notifications?unreadOnly&page&pageSize` | **Chỉ vai trò Customer**, lọc theo tenant và user. Trang `{items,page,pageSize,totalCount}`; mỗi dòng: `id, kind, title, body, orderId, orderCode, createdAtUtc, readAtUtc, isRead` |
| Số chưa đọc | `GET /customers/me/notifications/unread-count` | `{unread}` |
| Đánh dấu đã đọc | `POST /customers/me/notifications/{id}/read` | trả lại thông báo; 404 nếu không phải của mình |
| Đọc tất cả | `POST /customers/me/notifications/read-all` | trả `{unread: 0}` |
| Ai tạo thông báo | `OrderStatusNotificationHandler` (Customer service) | từ `OrderStatusChangedIntegrationEvent` của đơn **có `CustomerId`**; **một thông báo cho mỗi đơn và mỗi loại** (`DedupeKey`); nội dung từ `OrderStatusTexts` |
| Đẩy tức thời | hub `/hubs/orders` (Ordering) | nhóm theo phiên bàn (token phiên, R4 đã dùng) và **nhóm thành viên** (JWT khách, nhận mọi đơn của thành viên ở mọi bàn); Backend ghi rõ màn hình hiện toast ngay rồi **tải lại danh sách/số chưa đọc từ REST** |
| Khách vãng lai | — | **không có hộp thư REST** (chỉ vai trò Customer) |
| Khuyến mãi công khai/cá nhân | — | **không có endpoint danh sách** (chiến dịch CRM chỉ gửi, chưa có API đọc cho app) |

Lưu ý quan trọng: thông báo thành viên được tạo **bất đồng bộ** sau khi đơn đổi trạng thái (qua bus sự kiện), nên ngay sau gợi ý từ hub danh sách có thể chưa có dòng mới trong vài trăm mili giây. Thông báo "đã thanh toán" của đơn thu theo Bill phiên phụ thuộc bản sửa Backend vừa triển khai (trước đó Ordering không phát sự kiện thanh toán).

## 2. Hiện trạng Mobile

- Màn Thông báo và bộ điều khiển đã có (lọc tất cả/đơn/ưu đãi, huy hiệu chưa đọc, mở sang đơn hoặc màn "hết hạn"), nhưng **toàn bộ là cục bộ**: `markRead` và `markAllRead` chỉ đổi trong bộ nhớ; `load()` gọi `repository.notifications()` mà bản Main trả "không khả dụng"; nguồn duy nhất của `NotificationEvent` là Demo.
- R4 đã phát `OrderChangedEvent` cho bàn đang ngồi (kênh SignalR theo token phiên + đọc lại Bill). R5 đã có token thành viên trong bộ nhớ và `AccountExpiredEvent`.
- `capabilities.notifications` đang `false` ở chế độ Main nên tab hiện "chưa khả dụng".

## 3. Thiết kế đề xuất

- **Khách vãng lai (không có hộp thư thật):** thông báo giao dịch được **sinh ngay trên máy** từ các thay đổi trạng thái đơn mà R4 đã thấy ("Đơn ORD-… đang pha chế / đã pha xong / đã phục vụ / bàn đã thanh toán"). Id xác định (`đơn:trạng thái`) nên lặp không nhân đôi; gắn nhãn rõ "chỉ lưu trên máy này, mất khi đóng app" và **không** hứa lịch sử bền.
- **Thành viên:** hộp thư lấy từ **REST** (nguồn thật), làm mới khi đăng nhập, khi mở tab, khi app quay lại, và sau mỗi gợi ý đổi trạng thái từ hub (chờ khoảng 1 giây rồi đọc, thử lại một lần nếu chưa thấy). `đọc` và `đọc tất cả` gọi Backend (lạc quan, hoàn lại nếu lỗi); huy hiệu lấy từ `unread-count`.
- **Không trùng:** khi đã đăng nhập, **chỉ dùng hộp thư REST** (bỏ bản cục bộ) — hai nguồn không bao giờ cùng hiện một thông báo. Đăng xuất: xóa hộp thư thành viên, giữ lại phần cục bộ của bàn.
- **Cô lập:** hộp thư gắn với id thành viên; đổi tài khoản không lẫn; hết phiên (`AccountExpiredEvent`) thì xóa.
- **Nối lại:** khi hub nối lại hoặc app quay về, đọc lại hộp thư (đã có hook `onResumed`).
- **Chưa làm ở R6:** khuyến mãi/ưu đãi (không có API), đẩy tức thời xuyên bàn qua nhóm thành viên của hub (xem quyết định), thông báo hệ thống của hệ điều hành (push FCM).

## 4. Quyết định cần bạn chốt

| # | Quyết định | Khuyến nghị |
| --- | --- | --- |
| D1 | Đẩy tức thời cho thành viên ở **mọi bàn** (nối hub bằng token thành viên) | **Chưa**: R6 dùng kênh theo bàn của R4 + làm mới khi mở tab/quay lại app. Nhóm thành viên là bước riêng (cần giữ thêm một kết nối và vòng đời token) |
| D2 | Thông báo cục bộ cho khách vãng lai | **Có**, dán nhãn "chỉ lưu trên máy này" |
| D3 | Khuyến mãi/ưu đãi trong thông báo | **Chưa**: không có API; mục "Ưu đãi" của bộ lọc ẩn ở bản Main (không dùng fixture) |
| D4 | Môi trường kiểm chứng | **Stack cô lập** (đã có dịch vụ khách và bản sửa điểm); không bật dịch vụ khách ở `aicos-main` |
| D5 | Push của hệ điều hành (FCM) | **Chưa**: cần dịch vụ phát và quyền riêng, ngoài phạm vi |

## 5. Các bước (sau khi chốt)

1. **R6a — nguồn cục bộ cho khách:** ánh xạ `OrderChangedEvent` → `NotificationEvent` trong repository Main (chỉ khi chưa đăng nhập), nhãn "chỉ lưu trên máy này".
2. **R6b — hộp thư thành viên (REST):** `notifications()`, `unread-count`, `read`, `read-all`; làm mới theo mục 3; hoàn lại khi lỗi; bỏ bản cục bộ khi đã đăng nhập.
3. **Huy hiệu và lọc:** huy hiệu từ `unread-count` cho thành viên, từ danh sách cục bộ cho khách; bộ lọc "Ưu đãi" ẩn ở bản Main.
4. **Test:** hợp đồng bằng `MockClient` (phân trang, đọc/đọc tất cả có hoàn lại, 401 → làm mới token, đổi tài khoản không lẫn, không trùng REST/cục bộ), giao diện 8 viewport × 3 cỡ chữ; sau đó chạy thật trên stack cô lập (thành viên đặt món → bếp đổi trạng thái → thấy thông báo + huy hiệu → đánh dấu đã đọc → đọc tất cả), rồi trên điện thoại.

Nhánh code: worktree mới từ nhánh Guest đã có R5 (`mobile/guest-r2-r3-20261125`); Claude không commit.


## Codex local commit verification (2026-11-29)

- Source/test commit: `d9fd11b663a69f6b020e3b569d2caf0cd7c4b315`, parent exactly `27c26d5`, on `mobile/guest-r2-r3-20261125`; 17 approved Dart files. Only the live-test file needed formatter output changes.
- Actual rerun: **flutter analyze: 0 issues; flutter test test/customer --concurrency=2: 407 PASS / 0 SKIP / 0 FAIL**. The live test was not executed, and real-device/isolated-stack evidence above is the earlier handoff validation, not a new Codex E2E run.
- Docs are taken from this R6 worktree; no older primary docs were copied over them. No Backend access/change, main WIP change, deployment, migration, push or PR edit in this pass. linux/, macos/ and cashier_shift_summary.dart are excluded. Push awaits separate user approval.
