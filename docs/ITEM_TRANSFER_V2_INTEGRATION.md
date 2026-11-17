# Chuyển món theo CupId V2 — tích hợp Mobile

Cập nhật 2026-11-16. Trạng thái **PARTIAL**, chưa bật vận hành.

## Phần Mobile đã nối

- `MainCupServing` đọc `route` tùy chọn từ API Kitchen: bàn đích, phiên hiện tại, route version và reservation. Payload V1 không có route vẫn đọc được.
- Card từng ly hiển thị bàn đang phục vụ. Khi ly đang chuyển, các thao tác bị khóa; không tự bỏ Claim, không cho Staff vượt qua reservation.
- Intent Claim/Pickup/Serve gửi `expectedRouteVersion` khi API cung cấp. Retry sau lỗi mạng giữ nguyên idempotency key và payload; lỗi stale 409 yêu cầu tải lại, không tự thực hiện bằng phiên bản mới.
- Bổ sung thông báo tiếng Việt cho phiên legacy, capture/protocol chưa bật, bill đã khóa, ly đang chuyển, route cũ và chuyển cả bàn chưa được hỗ trợ.
- Nút “Chuyển món · Chưa bật” còn bị khóa. Chưa có màn tạo/preview/theo dõi lệnh chuyển; không mô phỏng đã chuyển thành công.

## Quy tắc chuyển tiếp đã duyệt

Không trộn đơn legacy hoặc QR PayFirst vào phiên Staff V2. Backend quyết định và kiểm tra trước commit; Mobile chỉ hiển thị lỗi hướng dẫn hoàn tất phiên cũ. Không tự chuyển đơn cũ, không đổi nghĩa vụ thanh toán tại client.

## Backend và schema

Backend chỉ đặt trong repository `AICOS-BE`; không có Backend trong Mobile. Sáu bảng mới và ba migration additive thuộc Ordering/Kitchen/Payments chỉ được áp dụng trong test cô lập. Feature flags mặc định OFF.

Thiết kế, API và giới hạn tại `AICOS-BE/docs/ITEM_TRANSFER_V2_IMPLEMENTATION.md`. Bằng chứng HTTP qua Gateway tại `AICOS-BE/docs/ITEM_TRANSFER_V2_STACK_EVIDENCE.json`; đó là kiểm thử Backend thật, không phải thao tác chuyển món trên thiết bị Flutter.

## Kiểm thử

- Full Flutter regression: **360 PASS, 7 SKIP**, analyzer **0 issues**.
- Lượt cuối sau bổ sung thông báo: formatter không đổi file, analyzer **0 issues**, `main_cup_serving_test.dart` **9 PASS**.
- Card ở 360/393/430px không overflow; reservation khóa thao tác, request giữ route version, stale 409 và retry giữ payload đã được kiểm tra bằng widget/repository tests.
- Test sử dụng HTTP doubles không được tính là PostgreSQL/Redis hoặc Android E2E. Các live tests không có môi trường được ghi SKIP.

## Còn thiếu trước khi bật

1. Màn tạo/preview/theo dõi transfer, dữ liệu Order/chi tiết bàn theo nghĩa vụ hiện tại và settlement coverage khi một Order có ly thuộc nhiều phiên.
2. Chính sách Manager xử lý reservation mơ hồ và in/relabel theo CupId. Không tự release custody khi timeout.
3. Kiểm thử Web FE thực tế (chưa clone), Mobile trên thiết bị, ma trận process crash/ACK đầy đủ.
4. Review SQL/ACL/backup/rollout riêng. Không đổi database vận hành, deploy hoặc commit/push trong task này.
