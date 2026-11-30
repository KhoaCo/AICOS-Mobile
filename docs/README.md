# Tài liệu triển khai AICOS-Mobile

- [Bàn giao Claude: payOS thật — audit, gate cấu hình/HTTPS, pilot và đối soát](CLAUDE_REAL_PAYOS_PAYMENT_PLAN.md)
- [payOS thật R0/R1: baseline, QR ngân hàng (VietQR) cộng thêm, blocker](REAL_PAYOS_R0_READINESS.md)
- [payOS thật: kết quả test an toàn (Backend 801 PASS, Mobile 837 PASS)](REAL_PAYOS_TEST_RESULTS.md)
- [payOS thật: runbook Gate A/B/C/D với lệnh cụ thể, dừng và rollback (chưa chạy gate nào)](REAL_PAYOS_ACTIVATION_RUNBOOK.md)
- [payOS thật: đề xuất schema `bank_qr_payload` (chưa áp dụng) và SQL expand](REAL_PAYOS_SCHEMA_PROPOSAL.md)
- [Bàn giao Claude: kế hoạch phần chưa hoàn chỉnh, thứ tự làm và các gate cần duyệt](CLAUDE_COMPLETION_HANDOFF_PLAN.md)
- [T0 baseline đã xác minh: source, flag, trạng thái module](CLAUDE_T0_BASELINE_20261124.md)
- [T1 đồng bộ source Mobile và phụ thuộc E2E liên repo](CLAUDE_T1_SOURCE_SYNC_20261124.md)
- [T2 nghiệm thu CRUD trên máy thật: bảng ca thử và gate](CLAUDE_T2_DEVICE_ACCEPTANCE_20261124.md)
- [Audit Manual Discount MVP theo 9 yêu cầu: trạng thái, bằng chứng, blocker](CLAUDE_MANUAL_DISCOUNT_AUDIT_20261124.md)
- [T3 khôi phục lệnh hủy/giảm giá khi app bị tắt: kết luận và test](CLAUDE_T3_APP_KILL_RECOVERY_20261124.md)
- [Bàn giao Codex: danh sách commit/push Mobile và Backend, phần phải loại ra](CODEX_COMMIT_PUSH_HANDOFF_20261124.md)
- [T4 chuyển bàn, Kitchen recovery và Dashboard runtime: đối chiếu source/flag, gate bật](CLAUDE_T4_RUNTIME_PARITY_20261124.md)
- [T10 đóng phiên không thu tiền: thiết kế, code, test, lựa chọn triển khai](CLAUDE_T10_NO_CHARGE_CLOSE_20261124.md)
- [T12 đóng việc: full suite Mobile, K80, CI/Git, task còn chờ quyết định](CLAUDE_T12_CLOSEOUT_20261124.md)
- [T8 ghép bàn: hai phương án, A (liên kết chỗ ngồi) đã làm source + test, B còn chờ](CLAUDE_T8_TABLE_MERGE_OPTIONS_20261124.md)
- [T7 hủy bớt món trước Bar: lựa chọn, thiết kế được duyệt, code + test (cờ tắt)](CLAUDE_T7_ITEM_CANCEL_OPTIONS_20261124.md)
- [T5 phục vụ từng ly: chính sách được duyệt, Manager resolve, worker quá hạn, Mobile (cờ Cup tắt)](CLAUDE_T5_CUP_POLICY_OPTIONS_20261124.md)

- [CRUD Mobile: giữ lý do khi mất mạng, phân biệt lỗi 503 và kiểm tra chữ lớn](TABLE_CRUD_MOBILE_UX_VALIDATION.md)

- [CRUD: Backend local đã bật hủy đơn/giảm giá, runtime smoke PASS](TABLE_CRUD_LOCAL_RUNTIME.md)
- [CRUD: biên bản Gate SQL local đã PASS trước khi bật runtime](TABLE_CRUD_LOCAL_SQL_GATE.md)
- [CRUD Chi tiết bàn: triển khai, kết quả test và phần còn BLOCKED](TABLE_CRUD_COMPLETION.md)

- [CRUD Chi tiết bàn: phục hồi chuyển bàn, nhóm nháp, retry và những phần còn chặn](TABLE_CRUD_RECOVERY.md)

- [Responsive điện thoại/tablet, xoay ngang, chữ lớn và bàn phím](RESPONSIVE_MOBILE.md)

- [payOS Bill tại bàn/Mang về: API, retry, kiểm thử và điều kiện cấu hình thật](PAYOS_STAFF_INTEGRATION.md)

- [QR mang về ZaloPay sandbox: API V2, retry/recovery và điều kiện chưa bật runtime](TAKEAWAY_ZALOPAY_SANDBOX.md)

- [Hủy cả đơn an toàn trước-Bar: API, retry, UI và migration cần duyệt](SAFE_ORDER_CANCELLATION.md)

- [Barista: UI, tiếp nhận, in phiếu/tem, API và giới hạn kiểm thử](BARISTA_WORKFLOW_INTEGRATION.md)

- [Serving/Claim: conditional approval, schema 4+2, phần đã code/test và blocker](../../AICOS-BE/docs/CUP_SERVING_CONDITIONAL_APPROVAL_REVIEW.md)

- [Đề xuất Serving từng ly và Multi-Staff Claim — schema/business đang chờ duyệt](ITEM_LEVEL_SERVING_AND_MULTI_STAFF_PROPOSAL.md)

- [GAP hiện tại và kết quả hoàn thiện Staff Operations: tem ly, transfer, tests và BLOCKED](STAFF_ORDER_REMAINING_OPERATIONS_AUDIT.md)

- [Menu thật 50 món: danh sách, giá và dữ liệu 3 chi nhánh](MENU_50_PRODUCTS.md)

- [Tiến độ Staff Order phi thanh toán, Phase A–F và các BLOCKED](STAFF_ORDER_OPERATIONS_PROGRESS.md)
- [Kiểm thử PostgreSQL/Redis thật: PASS, FAIL, NOT RUN và BLOCKED](STAFF_OPERATIONS_INTEGRATION_TEST_RESULTS.md)
- [Thiết kế P0 phục hồi Kitchen ticket: outbox, ACK, inbox và reconciliation](KITCHEN_ORDER_ADMISSION_RECOVERY_P0_DESIGN.md)
- [Thiết kế MVP Serving/Claim/Order change/Merge/Event recovery](SERVING_MULTI_STAFF_AND_RECOVERY_DESIGN.md)

- [Thiết kế state machine P0: phiên bàn, phục vụ, bill và thanh toán](STAFF_ORDER_P0_STATE_MACHINES.md)
- [Task sửa P0: source, API, ảnh hưởng Web, migration và test](STAFF_ORDER_P0_IMPLEMENTATION_PLAN.md)

- [GAP và kế hoạch hoàn thiện Staff Order → Barista → Serving → Bill → Payment](STAFF_ORDER_FLOW_GAP_AND_COMPLETION_PLAN.md)

- [Thu tiền mặt Cash v1, chống trùng và phục hồi xác nhận](CASH_PAYMENT_MAIN_INTEGRATION.md)

- [Topping thật đầy đủ hơn và kết thúc phiên qua API](MENU_TOPPINGS_AND_SESSION_CLOSE.md)

- [Barista local và luồng Cashier → Bar bằng API thật](BARISTA_LIVE_FLOW.md)

Tài liệu được chia theo từng màn hình để dễ theo dõi:

- [Khôi phục UI tùy chỉnh món Backend về thiết kế Mobile ban đầu](MAIN_PRODUCT_UI_PARITY.md)
- [Menu thật 28 món, thức ăn/combo và nhập số khách](MENU_AND_GUEST_COUNT.md)
- [Tài khoản Cashier local và tên thu ngân đăng nhập](CASHIER_TEST_ACCOUNTS.md)
- [Card bàn gọn, 10 bàn/khu và khu vực riêng theo chi nhánh](COMPACT_TABLES_AND_AREA_DATA.md)
- [Chọn chi nhánh đăng nhập và dữ liệu Sơ đồ bàn thật](MAIN_BRANCH_AND_FLOOR_PLAN.md)
- [Tích hợp Backend main: đối chiếu UI và tiến độ](MAIN_BACKEND_INTEGRATION.md)
- [Trạng thái đồng bộ Backend main, các luồng đã/chưa nối và kiểm thử](MAIN_BACKEND_SYNC_STATUS.md)
- [Rà soát API theo Tables → Menu → Orders → Bar → Payment](MAIN_API_FUNCTION_REVIEW.md)

- [Audit hệ thống Mobile – Backend – Database](SYSTEM_AUDIT.md)
- [Phân tích Database.sql](DATABASE_ANALYSIS.md)
- [Audit migration Backend với PostgreSQL](BACKEND_MIGRATION_AUDIT.md)
- [Backend API Gap đã xác minh từ source](BACKEND_API_GAP.md)
- [Trạng thái vận hành trên Sơ đồ bàn](TABLE_OPERATIONAL_STATUS_IMPLEMENTATION.md)
- [Màn hình đăng nhập](LOGIN_IMPLEMENTATION.md)
- [HTTP client xác thực dùng chung](AUTHENTICATED_API_CLIENT.md)
- [Tích hợp Table API](TABLE_API_INTEGRATION.md)
- [Tích hợp Catalog API](CATALOG_API_INTEGRATION.md)
- [Tích hợp Table Session và Ordering API](ORDERING_API_INTEGRATION.md)
- [Chi tiết bàn bằng Ordering API](TABLE_DETAIL_API_INTEGRATION.md)
- [Home Dashboard với Kitchen Queue API](KITCHEN_QUEUE_API_INTEGRATION.md)
- [Home Dashboard](HOME_DASHBOARD_IMPLEMENTATION.md)
- [Sơ đồ bàn](TABLE_MANAGEMENT_IMPLEMENTATION.md)
- [Chi tiết bàn](TABLE_DETAIL_IMPLEMENTATION.md)
- [Tạo đơn / Gọi thêm món](CREATE_ORDER_IMPLEMENTATION.md)
- [Audit UI Tạo đơn / Gọi thêm món](CREATE_ORDER_UI_AUDIT.md)
- [Yêu cầu API Backend cho UI hiện có](BACKEND_API_REQUIREMENTS.md)
- [Phân tích source và lộ trình phát triển](SOURCE_AUDIT_AND_ROADMAP.md)
- [Phân quyền Staff / Thu ngân](ROLE_PERMISSION_IMPLEMENTATION.md)
- [Order Tracking và Phục vụ món](ORDER_TRACKING_SERVING_IMPLEMENTATION.md)
- [Bill và Thanh toán mock](BILLING_PAYMENT_IMPLEMENTATION.md)
- [Trung tâm Thông báo](NOTIFICATIONS_IMPLEMENTATION.md)
- [Lưu và khôi phục đơn nháp](ORDER_DRAFT_IMPLEMENTATION.md)
- [Nghiệp vụ Chuyển/Ghép bàn, Tách/Điều chỉnh bill](TABLE_OPERATIONS_IMPLEMENTATION.md)
- [Sửa và hủy order](ORDER_CHANGE_IMPLEMENTATION.md)
- [Tạo đơn mang về tại quầy](TAKEAWAY_ORDER_IMPLEMENTATION.md)
- [Cá nhân và Ca làm việc](PROFILE_SHIFT_IMPLEMENTATION.md)
- [Đồng bộ dữ liệu Home – Bàn – Đơn hàng](SHARED_OPERATIONS_DATA_IMPLEMENTATION.md)
- [Nhật ký tổng hợp](IMPLEMENTATION_LOG.md)

Mỗi tài liệu nêu phạm vi UI, file liên quan, dữ liệu demo, điểm chờ tích hợp và
kết quả kiểm tra gần nhất của hạng mục.

Mặc định Mobile chạy Backend main (`AICOS_MAIN_API=true`); dùng
`--dart-define=AICOS_MAIN_API=false` để vào Demo Mode. Backend main mới đã có
adapter Identity/bàn/menu/order/Kitchen, xem [trạng thái hiện tại](MAIN_BACKEND_SYNC_STATUS.md)
và [cách chạy](MAIN_BACKEND_INTEGRATION.md).
Phần kết nối Backend cũ đã được gỡ; xem
[Gỡ kết nối Backend cũ](BACKEND_DETACHMENT.md). Các tài liệu tích hợp API trước
2026-11-02 được giữ làm lịch sử, không phải hướng dẫn chạy hiện tại.
