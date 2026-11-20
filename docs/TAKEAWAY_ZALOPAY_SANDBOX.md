# QR Takeaway — ZaloPay sandbox

Cập nhật 20/11/2026: đây là contract V2/consumer sandbox được giữ để tương thích và kiểm thử tường minh. Main Takeaway hiện chọn PayOS V3 theo yêu cầu tiền thật, vẫn bị Backend gate khi chưa cấu hình; xem [trạng thái payOS](PAYOS_STAFF_INTEGRATION.md). Các mô tả nối Main Order Detail với V2 bên dưới là mốc triển khai trước đó, không phải lựa chọn provider hiện tại.

Đã nối source Mobile với adapter Backend V2; chưa bật/deploy trên runtime, chưa có chứng cứ giao dịch ZaloPay bên ngoài.

- Chi tiết đơn mang về → QR: dùng `/api/v1/payments/staff/takeaway/{orderId}/online`, giữ UI hiện tại.
- Backend quyết định khả dụng và CanCreate. Mobile không tự mở ca, tự chọn production, tự xác nhận PAID hoặc tạo Bill mới.
- Tải lại định kỳ chỉ GET; nút đối soát riêng gọi POST query. Đóng/mở lại màn phục hồi theo orderId, giữ nguyên nghĩa vụ thanh toán.
- QR là URL trang checkout HTTPS `qcgateway.zalopay.vn`; thông báo rõ SANDBOX. Mock V1 vẫn có cho consumer/test cũ, không dùng để giả danh ZaloPay.
- Khi Backend chưa triển khai/bật/cấu hình, cho xem thông báo và trạng thái nhưng không tạo giao dịch. Không tự chuyển provider hoặc bỏ guard để bật nút.
- Hết hạn/mất mạng/mất checkout URL không cho phép tự tạo lại. Nếu provider vẫn pending mà URL chưa phục hồi được thì cần đối soát; Mobile không tự coi thất bại.

File: `lib/repositories/main_takeaway_qr_repository.dart`, `lib/screens/main_order_detail_screen.dart`, `lib/screens/takeaway_qr_payment_screen.dart`, `test/takeaway_sandbox_test.dart`.

Backend code chỉ trong worktree `be/payment-main-integration-20261119`; xem `docs/TAKEAWAY_ZALOPAY_SANDBOX.md`, `docs/LOCAL_SCHEMA_REVIEW_20261119.md` trong worktree đó. Adapter không cần migration mới; bảy migration pending do các phần khác của bản BE tích hợp vẫn phải được duyệt riêng.

Chưa xử lý QR provider cho Bill phiên bàn, production, Refund hoặc thanh toán nhóm. Chưa chạy Gateway/điện thoại thật/provider sandbox bên ngoài. Kết quả kiểm thử thực tế được ghi trong IMPLEMENTATION_LOG; không lấy Fake provider hoặc SQL thật làm chứng cứ bank E2E.
