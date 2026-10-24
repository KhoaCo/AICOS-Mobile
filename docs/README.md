# Tài liệu triển khai AICOS-Mobile

Tài liệu được chia theo từng màn hình để dễ theo dõi:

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

Mobile hỗ trợ Demo Mode mặc định và API Mode bật bằng `--dart-define`; chi tiết
Base URL máy thật và Identity login nằm trong tài liệu màn hình đăng nhập.
