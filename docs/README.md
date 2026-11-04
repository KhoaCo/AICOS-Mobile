# Tài liệu triển khai AICOS-Mobile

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

Mặc định Mobile chạy UI với dữ liệu demo cục bộ. Chế độ Backend main mới đã có
adapter Identity/bàn/menu/order/Kitchen, xem [trạng thái hiện tại](MAIN_BACKEND_SYNC_STATUS.md)
và [cách chạy](MAIN_BACKEND_INTEGRATION.md).
Phần kết nối Backend cũ đã được gỡ; xem
[Gỡ kết nối Backend cũ](BACKEND_DETACHMENT.md). Các tài liệu tích hợp API trước
2026-11-02 được giữ làm lịch sử, không phải hướng dẫn chạy hiện tại.
