# T1 — Đồng bộ source Mobile và bộ E2E liên repo (24/11/2026)

Giữ nguyên WIP CRUD/recovery đã có, không viết lại. Chưa commit/push/merge (cần yêu cầu riêng).

## 1. Review WIP Mobile

| Hạng mục | Kết quả | Loại kiểm tra |
| --- | --- | --- |
| `dart format --output=none --set-exit-if-changed` trên 13 file Dart sửa/mới | 0 thay đổi, exit 0 | Formatter |
| `flutter analyze` | **0 issues** | Static analysis |
| `table_crud_ui_safety_test.dart` + `table_crud_command_recovery_test.dart` | **20 PASS** (10 + 10), 0 FAIL | Widget/repository, MockClient; không phải live E2E |
| Quét tên file ứng viên commit | Không có `.env`, APK, log, dump, key, DPAPI | Quét tĩnh |
| Quét nội dung diff/file mới | Không thấy mật khẩu/API key/token cố định | Quét `grep`, không phải secret scanner |

Chưa chạy lại full suite vì lượt này không đổi Dart. Kết quả lịch sử **762 PASS / 10 SKIP** (24/11) được giữ nguyên, không tính là lượt chạy mới. Không có thay đổi code Flutter trong T1.

## 2. Phụ thuộc E2E liên repo

Runner Backend `scripts/tests/session-billing-stack.mjs --crud` (worktree tích hợp, branch `be/payment-main-integration-20261119`) chạy Flutter test từ repo Mobile:

- Biến **`AICOS_MOBILE_WORKSPACE`** chọn thư mục Mobile. Nếu không đặt, runner mặc định `../../../AICOS-Mobile` so với thư mục script. Từ worktree Temp đường dẫn này **không tồn tại** (kết quả `Temp\AICOS-Mobile`).
- `--crud` gọi `test/table_crud_live_stack_test.dart`; mọi chế độ không phải `--barista` gọi `test/session_bill_live_stack_test.dart`.
- File `table_crud_live_stack_test.dart` **chỉ có trong WIP Mobile chưa publish**. Clone `KhoaCo/AICOS-Mobile` main hiện tại không chạy được `--crud`.
- Flutter SDK được các flow script cố định tại `C:/src/flutter/bin/flutter.bat`.

### Thay đổi đã làm (Backend, chưa commit)

`scripts/tests/session-billing-stack.mjs` thêm preflight chạy **trước** khi tạo thư mục tạm, network, container hoặc database. Nếu thiếu workspace/fixture/Flutter, runner thoát với exit 2 và nêu rõ nguyên nhân. Trước đây lỗi chỉ lộ sau khi stack đã dựng, lúc `flutter test` được gọi với `cwd` không tồn tại.

| Ca thử preflight | Kết quả |
| --- | --- |
| `AICOS_MOBILE_WORKSPACE` trỏ vào thư mục không tồn tại, `--crud` | **PASS**: exit 2, báo thiếu workspace, 0 network `aicos-bill-e2e*` được tạo |
| Workspace có `pubspec.yaml` nhưng thiếu `table_crud_live_stack_test.dart`, `--crud` | **PASS**: exit 2, báo thiếu fixture đó và gợi ý chọn workspace chưa publish |
| `node --check` cú pháp | PASS |
| Workspace hợp lệ, runner tiếp tục dựng stack | **NOT RUN**: sẽ dựng container/DB test, không cần cho T1 |
| Thiếu Flutter SDK | **NOT RUN**: không tạo giả lập thiếu SDK |

Không chạy toàn bộ `--crud` trong T1. Không tuyên bố E2E clean-clone: Mobile chưa publish file test này.

Cách chạy đúng (worktree tích hợp):

```powershell
$env:AICOS_MOBILE_WORKSPACE = 'D:\ki9\sep490\Sep490\AICOS-Mobile'
node scripts/tests/session-billing-stack.mjs --crud
```

## 3. Danh sách commit Mobile chọn lọc (chưa thực hiện)

Gợi ý tách hai commit, chỉ khi người dùng yêu cầu Git:

**A. Mã nguồn + test**
- `lib/repositories/main_operations_repository.dart`, `main_order_cancellation_repository.dart`, `main_session_discount_repository.dart`
- `lib/screens/main_order_cancellation_screen.dart`, `main_session_discount_screen.dart`, `main_table_detail_screen.dart`, `session_bill_detail_screen.dart`
- `lib/widgets/billing/session_discount_form.dart`, `lib/widgets/table_detail/main_table_action_handler.dart`, `lib/widgets/common/` (mới)
- `test/table_crud_command_recovery_test.dart`, `test/table_crud_live_stack_test.dart`, `test/table_crud_ui_safety_test.dart` (mới)

**B. Tài liệu**
- `docs/IMPLEMENTATION_LOG.md`, `docs/README.md`, `docs/SAFE_ORDER_CANCELLATION.md`, `docs/SESSION_MANUAL_DISCOUNT.md`, `docs/TABLE_CRUD_RECOVERY.md`, `docs/TABLE_DETAIL_OPERATIONS_STATUS.md`
- mới: `TABLE_CRUD_COMPLETION.md`, `TABLE_CRUD_LOCAL_RUNTIME.md`, `TABLE_CRUD_LOCAL_SQL_GATE.md`, `TABLE_CRUD_MOBILE_UX_VALIDATION.md`, `CLAUDE_COMPLETION_HANDOFF_PLAN.md`, `CLAUDE_T0_BASELINE_20261124.md`, file này

Lưu ý khi chọn file: `docs/IMPLEMENTATION_LOG.md` hiện còn mục "Máy thật: gỡ chặn Bill bàn S01". Đó là thay đổi dữ liệu local đã được người dùng duyệt (xem T0), cần đưa vào commit B có chủ đích.

## 4. Còn lại / chờ duyệt

- Commit/push Mobile: **chờ yêu cầu Git riêng**. Backend PR #50 giữ mở, không merge.
- Backend: `scripts/tests/session-billing-stack.mjs` sửa trong worktree tích hợp, chưa commit; cùng 4 file payOS WIP vẫn chưa commit.
- E2E clean-clone chỉ khả thi sau khi `table_crud_live_stack_test.dart` được publish lên Mobile.
