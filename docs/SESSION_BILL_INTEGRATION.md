# Hóa đơn phiên bàn — Backend Bill và Mobile

## Cập nhật payOS 20/11/2026

Đã tích hợp source provider PayOS theo Bill và query xác minh riêng; xem [contract, kết quả test và gate bật tiền thật](PAYOS_STAFF_INTEGRATION.md). Backend mặc định OFF, chưa có URL webhook công khai/khóa thật hoặc ngân hàng E2E. Các mục Mock và kết quả cũ bên dưới là lịch sử, không phải cấu hình runtime hiện tại.

## Cashier Order Detail — kết quả mới nhất 2026-11-14

- Đơn Dine-in mở đúng Bill theo `tableSessionId` gốc, không thu riêng từng order; UI Bill có mở rộng món và lịch sử thu tiền qua API history mới. Form Cash dùng chung, retry gắn actor/key/body, PAID giữ nguyên khi close eligibility lỗi.
- Flutter **318 PASS, 1 SKIP**, analyzer **0 issues**; 19 test Cashier/Cash chạy lại PASS với chữ lớn. Backend **550 PASS, 51 SKIP**; stack thật PostgreSQL/Redis/Gateway **29 nhóm PASS, 1 BLOCKED**, Flutter HTTP live **1/1 PASS**.
- BLOCKED vẫn là Reporting/ca, provider QR thật, Bill Takeaway theo orderId và rollout migration/ACL/machine contract vận hành. SessionBilling runtime vẫn OFF; không apply migration vận hành trong task này.
- Danh sách API/file và giới hạn: [CASHIER_ORDER_DETAIL_AND_BILL.md](CASHIER_ORDER_DETAIL_AND_BILL.md). Các số kiểm thử ở phần dưới là checkpoint cũ.

## Cập nhật kiểm thử 2026-11-14

- Đã chạy stack test riêng với PostgreSQL/Redis, Identity/Menu/Table/Ordering/Kitchen/Payments và Gateway thật; có thêm Reporting/Workforce để đo chênh lệch doanh thu.
- Live Flutter test đăng nhập, tải repository và render PAID bằng HTTP thật: **1/1 PASS**. Regression thường **296 PASS, 1 SKIP**, analyzer **0 issues**. Đây là widget test trên host, chưa phải thao tác trên điện thoại/máy in thật.
- Stack: **28 nhóm PASS, 1 BLOCKED**; PostgreSQL Bill **7/7 PASS**. Race Started/Ready khiến Order lùi về Preparing đã được sửa ở Backend và kiểm thử lại; không phát sinh migration mới.
- Reporting/ca chưa đồng bộ tiền Bill: fixture cuối Bill PAID/CLOSED tổng 210.000đ nhưng báo cáo gross và sổ ca vẫn 0. Feature vận hành tiếp tục OFF. Không sửa cách tính doanh thu khi chưa có hợp đồng được duyệt.
- Hai migration/SQL/checksum cũ được giữ nguyên, chỉ chạy trong cluster test cô lập; backup/restore và rollback trên bản sao đã kiểm chứng. Xem báo cáo mới trong `AICOS-BE/docs/SESSION_BILL_MIGRATION_AND_E2E_VALIDATION.md`.

## Đã triển khai trong source

- Một phiên nhiều lượt gọi món, một Bill tổng hợp. Màn hình lấy số tiền và dòng món từ snapshot của Payments, không tự suy ra PAID từ trạng thái Order.
- Repository riêng `lib/repositories/main_session_bill_repository.dart` quản lý tải lại, thanh toán, retry, hóa đơn đã thu và đóng phiên. Model `lib/models/session_backend_bill.dart` kiểm tra scope, số tiền, tổng dòng và bằng chứng PAID.
- Cash: nhập tiền nhận, bắt buộc thu ngân đánh dấu đã nhận đủ tiền, Backend xác nhận. Chặn nhấn trùng; request chưa rõ kết quả giữ nguyên body và Idempotency-Key khi retry.
- QR: giữ PENDING đến khi GET Backend xác nhận; không có nút tự đánh dấu đã nhận tiền. QR hiện chỉ có Mock trong test cô lập; môi trường vận hành chưa có QR ngân hàng thật, UI không cho chọn khi Backend không hỗ trợ.
- Hóa đơn PAID: lấy endpoint invoice, hiển thị snapshot món/số lượng/đơn giá/thành tiền, phương thức và mã giao dịch; xuất HTML xem trước/sao chép. Bản cho khách không có “Còn phải thu”. Chưa kết nối máy in thật.
- Thu tiền và phục vụ độc lập. PAID vẫn chờ phục vụ đủ; chỉ cho đóng khi Backend trả đủ điều kiện. Mobile xác minh cả Bill CLOSED và Ordering session Closed, không tự giải phóng bàn.
- Gọi thêm bị khóa theo `checkoutLocked`; đóng phiên xong mới mở phiên mới. Backend đã khóa ngay từ bước đóng băng checkout, bao gồm QR PENDING; không tự mở khóa do mất mạng/timeout.
- Giữ Demo Mode, theme và các phần UI hiện có. Widget tách vào `lib/widgets/billing/`; lỗi API/schema chưa triển khai hiển thị không khả dụng, không chuyển sang giả lập thanh toán thành công.

## API đã kết nối

| API | Mục đích |
| --- | --- |
| GET `/api/v1/payments/bills?sessionId=...` | Bill tổng hợp và trạng thái giao dịch |
| POST `/api/v1/payments/bills/{id}/payments/cash` | Cash, xác nhận nhận đủ tiền, Idempotency-Key |
| POST `/api/v1/payments/bills/{id}/payments/qr` | Tạo intent QR, chỉ khi `qrAvailable` |
| GET `/api/v1/payments/bills/{id}/invoice` | Hóa đơn PAID/CLOSED đã xác minh |
| GET `/api/v1/orders/qr/sessions/{id}/close-eligibility` | Điều kiện đóng, chỉ mang tính tư vấn |
| POST `/api/v1/orders/qr/sessions/{id}/close` | Backend kiểm tra lại và đóng |

Cash/QR/invoice yêu cầu CASHIER, BRANCH_MANAGER hoặc BRAND_ADMIN, đúng tenant/branch. SERVER+CASHIER được dùng quyền thu ngân; SERVER đơn thuần không thu tiền. Không đưa Backend code vào Mobile.

## Kiểm thử thực tế

- Flutter: **296 PASS**, analyzer **0 issues**. Bộ mới có 13 test dùng HTTP mock; không phải giao dịch ngân hàng hoặc E2E thiết bị thật.
- Kiểm tra timeout và retry cùng key/body, phục hồi qua GET không POST lại, QR chưa xác minh, nhấn trùng, API không khả dụng, hóa đơn PAID không có số dư cần thu, đóng phiên phải có xác nhận từ cả hai service.
- Responsive 360/393/430px đã kiểm tra trong widget tests.
- Backend: xem `AICOS-BE/docs/SESSION_BILL_IMPLEMENTATION.md` và `docs/migrations/session-billing/README.md` trong repository Backend. PostgreSQL Bill cô lập chạy thật 6/6 PASS, tách biệt với các test hạ tầng bị SKIP ở regression mặc định.

## Chưa bật vận hành / cần duyệt

1. Hai EF migration mới và quyền của năm bảng mới chưa áp dụng database vận hành. Feature flags mặc định OFF. Backend đang chạy bản cũ hoặc thiếu schema sẽ báo chưa khả dụng; đây chưa phải lỗi để Mobile tự bỏ guard.
2. Backend main mới dùng database/schema riêng của service (`aicos_ordering.ordering`, `aicos_payment.payment`), khác kiến trúc `aicos_db.public` cũ. Cần xác minh target và migration history trước khi duyệt. Container PostgreSQL main đang dừng ở lần đọc history cuối; không tự khởi động lại.
3. QR ngân hàng thật, refund Bill, báo cáo/ca thu ngân theo ledger mới, giải phóng checkout bị đóng băng và hóa đơn tổng bằng 0 còn cần hoàn thiện/chốt chính sách.
4. Chưa chạy E2E toàn stack qua Gateway/Identity/Redis, Web FE, máy thật hoặc máy in. Chưa production-ready.

Không deploy, không apply migration lên database vận hành, không commit/push.
