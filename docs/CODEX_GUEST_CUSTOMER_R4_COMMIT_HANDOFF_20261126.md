# Bàn giao Codex — Guest/Customer R4: đơn cập nhật thời gian thực (26/11/2026)

Claude **không** commit/push. Thay đổi nằm trong worktree Mobile **đã có** từ R2/R3, **chưa commit**, và chỉ chạm Mobile (không đổi Backend/DB/Gateway).

- Worktree: `C:\Users\ASUS\AppData\Local\Temp\aicos-mobile-guest-r2r3-20261125`, nhánh `mobile/guest-r2-r3-20261125`, HEAD hiện là `647eec6` (Codex đã commit R2/R3 ở `6052f70` + docs `647eec6`). **Commit R4 chồng lên đúng nhánh này.**
- Patch dự phòng (áp lên `647eec6`): `mobile-guest-r4-20261126.patch` trong thư mục ghi chú phiên `C:\Users\ASUS\AppData\Local\Claude-Data\claude_pzs8sxrjxfjjc\side-session-notes\local_974046ef-d067-45b7-b89a-d0178eade1c4\`.

## 1. Tóm tắt

Trạng thái đơn của khách tự cập nhật, không cần mở lại hay kéo làm mới. Tin nhắn SignalR từ `/hubs/orders?sessionToken=` chỉ là **gợi ý** (kênh không có con trỏ bền, có thể mất/lặp tin): mỗi gợi ý khiến app đọc lại Bill của phiên qua REST `GET /api/v1/orders/qr/session/bill` rồi mới đổi giao diện. Khi kênh đứt, app tự đọc Bill mỗi 10 giây và thử mở lại kênh mỗi 30 giây. Tab Đơn có chip cho khách biết đang "tự cập nhật" hay đang "tự làm mới".

## 2. File (14 file, +965/−7)

| File | Ý nghĩa |
| --- | --- |
| `lib/services/customer/guest_live_channel.dart` (mới) | `SignalRGuestLiveChannel` (tự nối lại, không ghi log URL/token), `GuestLiveWatcher` (gộp gợi ý 300 ms, không đọc song song, đọc bù khi nối lại, polling 10 s khi đứt, đọc an toàn 20 s khi sống, thử lại 30 s), `LiveTiming` (test rút ngắn) |
| `lib/models/customer/customer_models.dart` | `enum LiveStatus { off, connecting, live, polling }` |
| `lib/repositories/customer/customer_repository.dart`, `demo_customer_repository.dart` | thêm `liveStatus` và `watchSession(id)`; Demo/Unavailable không làm gì (`off`) |
| `lib/repositories/customer/main_customer_repository.dart` | `watchSession`, `_resync` (đọc Bill, chỉ phát `OrderChanged`/`SessionChanged`/`PaymentChanged` khi giá trị đổi, id sự kiện duy nhất), nhận `liveChannel` + `liveTiming` để test |
| `lib/controllers/customer/customer_context_controller.dart` | bắt đầu theo dõi khi vào bàn; dừng khi rời bàn/đổi chi nhánh |
| `lib/controllers/customer/customer_hub.dart` | `hub.live`, `onResumed()`, dừng theo dõi khi `dispose` |
| `lib/controllers/customer/customer_order_controller.dart` | bỏ qua `OrderChangedEvent` của phiên khác |
| `lib/screens/customer/customer_shell.dart` | dừng kênh khi thoát khu vực khách (để không còn timer), theo dõi lại khi quay vào lúc còn ngồi ở bàn, làm mới khi app quay lại foreground |
| `lib/screens/customer/customer_orders_tab.dart` | chip `orders-live-status` |
| `test/customer/guest_live_test.dart` (mới, 12) | kênh giả: gợi ý → đổi trạng thái, URL hub mang token, 6 gợi ý → 1 lần đọc, không lùi trạng thái, đứt → polling → live lại, hub không tới được → thử lại, đọc lỗi rồi hồi phục, đóng bàn, Bill bị khóa, rời bàn dừng hẳn, theo dõi cùng bàn hai lần chỉ một kênh, Demo |
| `test/customer/table_ordering_fixtures.dart`, `table_ordering_ui_test.dart` | `FakeLiveChannel`, `backend.channels`, `kitchenSets()`; 2 test chip (có chip theo trạng thái; Demo không có chip) |
| `test_live/guest_live_status_test.dart` (mới) | opt-in, **chỉ với stack cô lập**: kênh thật + barista đổi phiếu bằng REST; thêm kịch bản "hub không tới được → polling" |

Gợi ý commit: một commit `feat(mobile): guest orders update by themselves (SignalR hint + REST resync + polling fallback)` gồm tất cả file trên. Nếu muốn tách: (1) model/repository/watcher + test; (2) controller/shell/chip + test UI.

## 3. Đã kiểm chứng

- `flutter analyze`: 0 vấn đề.
- `flutter test test/customer`: **311 PASS**.
- Toàn bộ `flutter test` (trước khi thêm 2 test chip): 1097 PASS / 10 SKIP / **22 FAIL**. 22 test lỗi đều là Staff (`test/login_layout_test.dart` 1, `test/widget_test.dart` 21); chạy lại hai file đó trên commit `647eec6` **không có thay đổi R4** vẫn fail đúng 22 → **có sẵn từ trước, không do R4**. Chưa tìm nguyên nhân (ví dụ `Thu ngân: NV1024` không thấy sau khi đăng nhập demo); nên xem riêng.
- **Hub thật** (stack cô lập, Gateway 18090, `-GuestBillLater true -Billing`, ứng dụng chạy mã thật + SignalR thật): barista nhận phiếu qua REST → khách thấy "Đang pha chế" sau **741 ms**; barista chuyển "ReadyForPickup" → khách thấy "Đã pha xong" sau **413 ms**; kênh `live`; test không gọi refresh. Dưới ngưỡng polling 10 s nên là kênh đẩy.

- **Polling dự phòng trên hub thật** (27/11/2026, stack cô lập dựng lại, `test_live/guest_live_status_test.dart`): **2/2 PASS**. Qua hub: 822 ms / 464 ms (kênh `live`); SignalR thật trỏ cổng chết (chu kỳ polling 2 s): 1855 ms / 2017 ms (kênh `polling`). Analyze 0 vấn đề, `test/customer` 311 PASS.
- **Vòng đời bàn trên hub thật** (kịch bản thứ ba, có thu ngân thật: giao → thu tiền mặt Bill phiên → đóng phiên): đóng phiên → app khách thấy "đã đóng" sau ~0,5 s. **Phát hiện:** hub **không gửi gợi ý khi thu tiền** (lần đầu "đã thanh toán" chỉ hiện sau 60,6 s theo chu kỳ đọc an toàn). Mobile xử lý bằng chu kỳ đọc an toàn khi kênh sống **20 s** (đo lại: 18,8 s). Gốc ở Backend: cần phát `OrderChanged` khi `PaymentStatus` đổi; đã ghi ở mục 6b của `docs/BACKEND_BRIEF_GUEST_QR_ORDERING_GATE_C_20261125.md` (file này cũng là của Guest, stage cùng). Diff hiện 14 file, +1126/−7; patch dự phòng đã làm mới.
- **Điện thoại thật** (OPPO CPH2333, stack cô lập): quét QR, đặt món → chip "Trạng thái đơn tự cập nhật"; barista nhận phiếu → điện thoại tự hiện "Đang pha chế" (ảnh chụp sau ~3 giây), chuyển ReadyForPickup → tự hiện "Đã pha xong". Ảnh trong `docs/screenshots/guest-customer/r4-real/` (5 ảnh PNG, nên commit cùng docs). Đã kiểm thêm: app ở nền (Home) rồi mở lại → thấy "Đã phục vụ"; khóa màn hình, khách khác cùng bàn đặt thêm → mở khóa thấy đơn "Lượt 2" đang pha chế. Ảnh chụp sau khi mở lại nên không phân biệt tin SignalR với `onResumed()`; kết quả không lỗi thời.

## 4. Chưa kiểm chứng

- `SessionClosed` thật khi thu ngân đóng phiên (mới qua kênh giả); nhiều khách cùng bàn; điện thoại thật khi **đổi mạng** (nền và khóa màn hình đã kiểm, xem mục 3); thông báo đẩy (R6).
- Điện thoại OPPO vẫn đang cài bản trỏ vào gateway cô lập (nay đã tắt) và còn đăng nhập thu ngân; cài lại bằng `scripts\run-local.ps1` để dùng Backend dev thường.

## 5. Điểm cần chú ý khi commit

1. **Chỉ commit trong worktree trên** (nhánh `mobile/guest-r2-r3-20261125`). Cây Mobile chính có WIP khác (payOS/K80/T5).
2. Không đổi `pubspec.*` (dùng `signalr_netcore` đã có từ Staff `lib/services/kitchen_refresh_channel.dart`).
3. `git add -N` trong worktree chỉ để xuất patch; `git add` bình thường là được. CRLF/LF cảnh báo là bình thường.
4. `docs/IMPLEMENTATION_LOG.md` ở cây chính lẫn WIP khác: dùng `git add -p`, chỉ lấy mục mới trên cùng "R4 theo dõi đơn thời gian thực". `docs/GUEST_CUSTOMER_PROGRESS.md`: dòng R4 trong bảng mục 6; file bàn giao này cũng thuộc Guest.
5. Không stage `docs/README.md`, `docs/CODEX_COMMIT_PUSH_HANDOFF_20261124.md`, `docs/PAYOS_STAFF_INTEGRATION.md`, `docs/REAL_PAYOS_*`, `docs/CLAUDE_REAL_PAYOS_PAYMENT_PLAN.md`, `docs/CLAUDE_T5_*` (WIP khác).

## 6. Tái chạy kiểm hub thật (chỉ stack cô lập)

Cần Docker Desktop bật, rồi: `docker start aicos-ge-postgres aicos-ge-redis`, chạy `start-services.ps1 -GuestBillLater true -Billing` (thư mục `gate-e/` trong ghi chú phiên; bản chạy được nằm ở scratchpad `ge\`), `node live_table.mjs` (tạo bàn mới, ghi `live.json`), rồi:

```powershell
flutter test test_live/guest_live_status_test.dart --dart-define=GE_BASE=http://127.0.0.1:18090 --dart-define=GE_TENANT=<mã thương hiệu> --dart-define=GE_QR=<token QR bàn mới> --dart-define=GE_BARISTA=<đăng nhập barista> --dart-define=GE_BARISTA_PW=<mật khẩu>
```

Không đưa giá trị secret vào lệnh được lưu hay commit.

## 7. Trạng thái môi trường

Stack cô lập (7 tiến trình .NET) đã dừng; hai container `aicos-ge-*` đã dừng (không xóa). `aicos-main` (cổng 8081) không bị đụng.


## Codex local commit validation (2026-11-27)

This document records the earlier handoff. The current commit pass ran no deployment or migration and did not push or merge. Backend: 820 PASS / 69 SKIP, offline EF model check and plan PASS. Mobile R4: analyzer 0; full Demo 1121 PASS / 10 SKIP (311 customer tests included), commit `94e09a83c7a7e80c712c984cce8ec6107e016f31`. Staff fix: clean-prefix analyzer 0 and 29 PASS, commit `0254c2bd5b4fc7b9edd2f8e278b550a81ed31060` on main. See IMPLEMENTATION_LOG.md for local Backend SHAs and limitations.
