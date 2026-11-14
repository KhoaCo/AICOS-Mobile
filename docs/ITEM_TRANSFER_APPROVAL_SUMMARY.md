# Chuyển món thật — MVP đã đồng ý nguyên tắc, đang xác minh kỹ thuật

Theo lựa chọn của bạn, không làm CRUD yêu cầu nháp để thay cho chuyển món thật. Ngày 15/11/2026, bạn đã đồng ý các nguyên tắc MVP. Hiện chưa đăng ký API chuyển món hoặc chạy migration vận hành; đã kiểm chứng schema/transaction prototype trên PostgreSQL/Redis cô lập.

Báo cáo source, contract V2 và kiểm thử: `AICOS-BE/docs/ITEM_TRANSFER_TECHNICAL_VALIDATION.md`. Bằng chứng: `AICOS-BE/docs/ITEM_TRANSFER_DESIGN_TEST_EVIDENCE.json`.

## Luồng đề xuất

Ví dụ bàn 05 có ba ly cà phê, chuyển một ly sang bàn 08:

1. Thu ngân chọn đúng ly có CupId ổn định và phiên bàn đích đã mở, cùng chi nhánh.
2. Backend kiểm tra trạng thái, quyền, phiên, Bill và số tiền gốc; trả xem trước tiền bàn nguồn giảm, bàn đích tăng cùng một giá trị.
3. Kitchen giữ chỗ chuyển cho đúng ly bằng version/fencing, chặn pha chế hoặc nhận ly đồng thời trong lúc chuyển.
4. Ordering lưu quyết định chuyển phân bổ giữa hai phiên trong một transaction của chính nó, rồi gửi lệnh đồng bộ Kitchen bằng outbox.
5. Kitchen ghi nơi giao mới và ACK sau commit. Mất ACK được retry cùng operation; không tạo lại món, Order, ticket hoặc tem.
6. Khi đủ bằng chứng hai bên, hiển thị hoàn tất. Trong lúc chưa đồng bộ, chặn thanh toán/đóng hai phiên; không tự báo thành công hoặc hủy do timeout.

Giữ nguyên OrderItemId, CupId, ticket, lịch sử Claim và nơi tạo ban đầu. Chỉ thay đổi nơi giao hiện tại và phân bổ tính tiền. Mỗi phiên vẫn có một Bill gốc; tổng tiền hai phiên không đổi.

## Các chính sách đề nghị bạn duyệt

| Nội dung | Phương án MVP đề xuất |
| --- | --- |
| Quyền | Cashier, BranchManager, BrandAdmin trong phạm vi branch; Barista không chuyển phần tính tiền |
| Món được chuyển | Chưa pha, chưa Claim, chưa Pickup/Serve, không Recovery Hold |
| Món đang pha/đã xong/đã nhận | Chặn trước; chưa tự đặt quy trình Manager override |
| Phiên/Bill | Hai phiên đang mở, chưa freeze, PENDING, PAID, refund hay đối soát |
| Giá | Giữ giá/options khi gọi; chưa cho chuyển món có khuyến mãi, giảm giá, thuế/phí cần phân bổ khi chưa chốt quy tắc |
| Bàn đích | Phiên Dine-in đã mở cùng chi nhánh; chưa tự mở phiên hoặc đổi sang Mang về |
| Chuyển hết món nguồn | Tạm chặn đến khi duyệt cách xử lý phiên/Bill về 0đ |
| Hủy/chỉnh sau khi chuyển | Không sửa lịch sử đã commit; chuyển ngược phải là tác vụ bù mới có kiểm tra |
| Mất mạng/timeout | Giữ trạng thái chờ xác minh; không tự release custody hoặc tạo request mới |

Các nguyên tắc chưa pha/chưa Claim, cùng chi nhánh/OPEN, giữ nguồn và bảo toàn tiền đã được đồng ý. Chi tiết PayFirst, tem mơ hồ, khuyến mãi/thuế/phí, phiên về 0đ và override vẫn cần xử lý riêng. Tính năng chưa kích hoạt; không sửa Payment/Bill vận hành theo suy đoán.

## Vì sao cần schema và contract mới

- Quote hiện lấy toàn bộ Order theo SessionId; không thể chuyển một trong ba ly chỉ bằng đổi TableId.
- Ordering cần phân bổ theo đơn vị món, phiên đang chịu tiền và journal/outbox chuyển có audit.
- Kitchen cần nơi giao hiện tại tách khỏi nguồn admission bất biến, reservation/fencing và receipt xử lý trùng.
- Snapshot phục vụ hiện tổng hợp theo Order; cần bằng chứng theo đơn vị và nơi giao để không đóng nhầm phiên còn món chưa phục vụ.
- Tái sử dụng inbox/outbox và khóa sẵn có nếu phù hợp; không tạo FK hoặc transaction xuyên database của service khác.
- Tách/gộp nhóm Bill đã lưu phải thành stale nếu nguồn món đổi; không tự chỉnh nhóm đã PAID.

## Kiểm thử phải đạt

Chuyển một phần số lượng giống nhau; tiền hai phiên bảo toàn; hai Cashier tranh cùng ly; Barista pha cùng lúc; thanh toán/đóng phiên đồng thời; request trùng; mất ACK; service/Redis restart; event đảo thứ tự; quyền khác chi nhánh; legacy Serving không bypass; tem và Recovery Hold không bị reset.

Thiết kế kỹ thuật đầy đủ, API/DTO, trạng thái saga, dữ liệu, rủi ro và rollback: `AICOS-BE/docs/ITEM_TRANSFER_DESIGN_FOR_APPROVAL.md`.

## Kết quả xác minh và bước tiếp theo

- Quote hiện vẫn lấy toàn Order theo phiên gốc. PAID receiver hiện đánh dấu toàn Order/ticket, không thể tái sử dụng nguyên trạng để trả tiền một phần ly.
- Thiết kế mới giữ Order/OrderItem bất biến; Ordering có một phân bổ hiện tại cho mỗi CupId, Payments freeze một manifest unit duy nhất. Cùng OrderId có thể được tham chiếu ở hai Bill nhưng tập CupId phải rời nhau.
- Ví dụ kiểm thử: nguồn 150.000đ → 100.000đ; đích 40.000đ → 90.000đ; tổng giữ 190.000đ. Không tạo Order/ticket/tem mới.
- Backend integration regression: **561 PASS, 51 SKIP**; focused CupV1/Bill/compatibility: **48 PASS, 9 SKIP**. PASS của compatibility probes xác nhận giới hạn V1, không có nghĩa API chuyển món đã hoạt động.
- PostgreSQL/Redis prototype: **15 nhóm PASS, 2 BLOCKED, 1 NOT RUN**. Đây là SQL/Entity/admission replay thật, chưa phải HTTP E2E chuyển món.
- Cần triển khai Quote/Freeze/PAID theo unit, guard reservation tại Barista/Serving, đồng bộ phục vụ V2 và điều kiện đóng phiên theo unit trước khi đề xuất bật tính năng.
- Sáu bảng SQL proposal chỉ thử trên database design mới; chưa có EF migration V2 hoặc thay đổi schema vận hành. Chưa deploy, bật feature, commit/push.

Migration và kích hoạt vận hành vẫn cần phê duyệt riêng. Không dùng kết quả prototype để tuyên bố production-ready.
