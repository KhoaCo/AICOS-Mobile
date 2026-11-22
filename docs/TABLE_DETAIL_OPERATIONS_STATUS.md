# Thao tác ba chấm Chi tiết bàn — 19/11/2026

## Tiếp tục 22/11/2026: chuyển bàn và CRUD nhóm nháp

Đã bổ sung lối khôi phục chuyển bàn timeout/ACK muộn khi bàn nguồn không còn
session, đọc lịch sử theo bàn để phục hồi sau mở lại và kiểm tra session đích
trước điều hướng. Nhóm tách bill nháp thêm bảo vệ thay đổi chưa lưu, tải lại sau
409 và GET mới nhất sau receipt PUT. Không mở thanh toán nhóm hoặc bật runtime.
Chi tiết và giới hạn: [TABLE_CRUD_RECOVERY.md](TABLE_CRUD_RECOVERY.md).

## Mới: hủy cả đơn an toàn trước-Bar

Source Backend/Mobile đã triển khai hủy có xác minh Kitchen, audit và retry; xem [SAFE_ORDER_CANCELLATION.md](SAFE_ORDER_CANCELLATION.md). Menu mở màn kiểm tra, chưa tự hủy khi nhấn. Đã nhận/pha/giao, CupV1 và voucher/promo không được hủy trực tiếp. Runtime chưa bật: hai migration/ACL cần duyệt riêng. Phần ghi “chưa có luồng an toàn” bên dưới là trạng thái lịch sử trước thay đổi này.

## Phạm vi đã sửa

- Cập nhật tiếp theo: đã code giảm giá Backend/Mobile theo chính sách người dùng chốt, **chưa áp migration hoặc triển khai lên runtime**. Xem `SESSION_MANUAL_DISCOUNT.md`; mô tả notice-only ban đầu bên dưới là tiến độ trước khi triển khai này.
- Main Table Detail trước đây chỉ đưa Chuyển bàn/Lịch sử vào `availableTableActions`, khiến những mục còn lại bị lọc khỏi menu. Card order dùng repository read-only nên chưa nối sửa/hủy món.
- Menu Main giờ có Chuyển bàn, Ghép bàn (chưa khả dụng), Tách bill (nhóm nháp), Giảm giá/điều chỉnh bill (chưa khả dụng), Lịch sử và Kết thúc phiên.
- Chuyển bàn/Lịch sử giữ adapter thật hiện có, không đổi cơ chế idempotency hoặc xác nhận đồng bộ Kitchen.
- Tách bill refresh đúng phiên, lấy Bill Backend đã kiểm tra scope rồi mở `MainSplitBillScreen` hiện có. CRUD **nhóm phân bổ nháp** dùng API đã có; không phải thanh toán riêng từng nhóm. Backend flag chưa bật trả 503 và khóa lưu; không tự bật flag hoặc tạo Bill giả.
- Kết thúc phiên mở màn Bill thật để xem điều kiện và thực hiện xác nhận hiện có. Nhấn menu không tự đóng hoặc ghi nhận thanh toán.
- Ghép bàn/giảm giá hiện thông báo nêu rõ contract thiếu, không chạy Demo mutation. Menu order đổi nhãn từ “Chưa kết nối” thành “Backend chưa hỗ trợ/Chưa có luồng an toàn”, không giả vờ sửa/hủy đã thành công.
- Không đổi UI Demo hoặc chính sách tài chính. Không thêm màn Bill/Shift trùng lặp.

## Chính sách giảm giá người dùng đã chọn

Thu ngân nhập phần trăm **hoặc** số tiền, bắt buộc lý do; chưa tự áp theo hạng khách hàng. Chỉ cho thay đổi trước thanh toán; phải khóa đồng thời với checkout, kiểm tra quyền/chi nhánh và ghi audit Backend.

Đã triển khai form/API giảm giá thật trong source: %/VND, lý do, revision/fingerprint, idempotency, audit và guard thu tiền. **Runtime hiện tại chưa có migration/image/flags mới nên chưa dùng được ngay.** Không trừ tiền ở Flutter vì Quote/Freeze/PAID và Reporting phải dùng cùng số tiền.

Implementation mới: `AICOS-BE/docs/SESSION_MANUAL_DISCOUNT_IMPLEMENTATION.md`, worktree `be/cashier-dashboard-main-sync`. Reuse cột discount_amount, thêm một bảng audit, không cần cột Order mới. Migration đã sinh và kiểm thử trên PostgreSQL cô lập; chưa apply runtime. Người dùng chốt không cộng dồn/không 0đ và phải duyệt lại sau thêm/hủy món.

## Chưa hoàn thành

| Chức năng | Trạng thái thực tế |
|---|---|
| Chuyển nguyên phiên sang bàn trống | Giữ API đã tích hợp; không phải ghép bàn có khách |
| Xem/tạo/sửa/xóa nhóm tách nháp | Đã nối từ menu; cần Backend bật feature đã có để lưu thật |
| Thu tiền từng nhóm | BLOCKED, không thuộc API nháp hiện tại |
| Sửa/hủy riêng món đã gửi Bar | BLOCKED: cần contract Item/Cup, Bar acknowledgement, version/idempotency/audit |
| Hủy Order CupV1 | BLOCKED: whole-order cancellation không được bỏ qua Cup custody |
| Ghép hai phiên có khách | BLOCKED: chưa có API và chưa chốt quyền sở hữu Bill/Session sau ghép |
| Giảm giá thủ công thật | Source đã code/test; BLOCKED deployment: chưa duyệt migration/GRANT và bật local |

Không xóa vật lý đơn/món hoặc thanh toán cũ. Không mở API hủy legacy như một cách né các guard mới.

## Kiểm tra

- `main_table_menu_test.dart`: 7 widget tests với MockClient (không phải PostgreSQL/Gateway E2E), gồm 360/393/430px, notice không phát sinh mutation, route tách nháp với 200/503, route đóng phiên không tự đóng, role không được mở menu.
- Targeted menu/transfer/split/Demo: 14 PASS; regression 6 file liên quan: **72 PASS** (có chồng lặp, không cộng thành 86). Analyzer **0 issues**, formatter và `git diff --check` PASS. Không chạy lại toàn bộ suite hoặc PostgreSQL/Gateway E2E trong task này.
- Không thay database/config/flags vận hành, không deploy hoặc commit/push; chưa kiểm thử thao tác thật trên điện thoại trong task này.
