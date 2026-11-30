# Customer đặt trước, đến chi nhánh nhận món — Kế hoạch và quyết định chính sách

Ngày: 2026-11-30. Phạm vi: app Flutter Guest/Customer. Backend không đổi trong lượt này. Chi tiết API: `CUSTOMER_PICKUP_API_MAPPING.md`. Tiến độ: `CUSTOMER_PICKUP_IMPLEMENTATION_PROGRESS.md`.

## 1. Mục tiêu và ranh giới

Khách chọn chi nhánh và giờ lấy, chọn món/tùy chọn, xác nhận, thanh toán theo chính sách được duyệt, theo dõi đơn, rồi đến chi nhánh đưa mã đơn để nhân viên giao. **Không** quét QR bàn, **không** dùng Table Session/Session Bill, **không** chạm luồng Dine-in. Kiến trúc microservices giữ nguyên.

Ngoài MVP (không mở): trả khi nhận (pay-later), hoàn tiền, phạt no-show mới, chia bill, chuyển món V2.

## 2. Kết luận audit (tóm tắt)

- Backend **đã có** gần đủ nền tảng: khung giờ theo luật chi nhánh, tạo đơn bằng `POST /orders/pickup` với giá do server tính, giữ chỗ và tự hủy khi quá hạn, hủy bởi khách trước giờ khóa, thanh toán theo orderId với kiểm số tiền, giao hàng bởi thu ngân với kiểm `Ready`, báo cáo/điểm/thông báo qua sự kiện sẵn có.
- Có **6 khoảng trống** (GAP-1…6 trong mapping). Hai cái nặng: sức chứa slot không an toàn khi chạy nhiều instance Ordering (GAP-4) và đơn đã trả nhưng hẹn xa vẫn lọt vào hàng "pha ngay" của bar (GAP-6).
- Phía Mobile: có sẵn giao diện chọn món/tùy chọn (`ProductCustomizationSheet`, `CartItem`), tab Đơn hàng, đăng nhập thành viên, Demo Mode. Chưa có khái niệm đặt trước. Đơn tại bàn gắn chặt vào Table Session nên **đặt trước dùng bộ điều khiển và giỏ riêng**, không trộn với giỏ bàn.

## 3. Quyết định chính sách cần bạn duyệt

**Trạng thái: bạn đã duyệt "theo khuyến nghị" cho cả P1–P6 (2026-11-30).** Phần Mobile theo đúng các đề xuất dưới đây. Phần Backend cần schema hoặc chính sách tiền vẫn phải duyệt riêng, xem `CUSTOMER_PICKUP_BACKEND_PROPOSAL.md`.

| # | Câu hỏi | Đề xuất | Hệ quả |
|---|---|---|---|
| P1 | Ai được đặt trước? | Chỉ **Customer đã đăng nhập**. Khách vãng lai xem chi nhánh/menu, chọn món, bấm đặt thì được yêu cầu đăng nhập; giỏ nháp được giữ qua đăng nhập, không tạo đơn trùng | Backend đã bắt buộc role Customer; endpoint khung giờ cũng cần đăng nhập |
| P2 | Trả trước hay trả khi nhận? | **Trả trước** qua nhà cung cấp online có sẵn, theo orderId. Không mở trả khi nhận | Giữ nguyên Payment; không cần phạt no-show vì tiền đã thu |
| P3 | Giữ chỗ bao lâu; QR còn PENDING khi hết hạn? | Giữ **10–15 phút** (cấu hình `HoldMinutes`, hiện mặc định 15). Giao dịch PENDING chưa hết hạn ở nhà cung cấp: **không hủy đơn ngay**, chờ kết quả tối đa thêm một khoảng ngắn | Cần Backend (GAP-5). Đến khi duyệt: app báo rõ "hết hạn là hủy" và không cho trả đơn đã hủy |
| P4 | Quán bắt đầu pha trước giờ hẹn bao lâu? | **10 phút** (cấu hình). MVP không cần schema: đặt `AdvanceDays = 0` (đặt trong ngày) để hạn chế đơn hẹn xa lọt vào hàng pha; cổng giờ pha đúng nghĩa là đề xuất Backend (GAP-6) | Cần duyệt cấu hình khung giờ trên môi trường thật nếu muốn đổi |
| P5 | Đến muộn, không đến, khách hủy? | Hủy: khách tự hủy **đơn chưa trả** trước giờ khóa slot. Đơn đã trả: **app không cho hủy**, hướng dẫn liên hệ chi nhánh (vì sinh luồng hoàn tiền). Không đến: nhân viên đóng NoShow sau thời gian chờ theo chính sách brand; **không hoàn, không phạt thêm** | Đúng với những gì Backend đang có |
| P6 | Tiền về sau khi đơn đã hết hạn/bị hủy? | Đánh dấu cho nhân viên xử lý (đối soát/hoàn thủ công), không tự cộng điểm, không tự hồi sinh đơn | Backend hiện bỏ qua im lặng; cần quy trình hoàn tiền ⇒ ngoài MVP, cần duyệt |

## 4. Thiết kế Mobile

- **Luồng:** Trang chủ/Menu → thẻ "Đặt trước đến lấy" → chọn chi nhánh → menu/tùy chọn của chi nhánh → giỏ đặt trước → chọn giờ (khung "Sớm nhất" lấy từ Backend) → xác nhận (tổng tiền do Backend xác nhận) → thanh toán theo P2 → theo dõi trong tab Đơn hàng.
- **Hai chế độ tách biệt:** giỏ bàn (`CustomerOrderController`) và giỏ đặt trước (`PickupController`) là hai danh sách riêng. Đổi chi nhánh hoặc đổi chế độ khi giỏ đang có món ⇒ hộp thoại xác nhận trước khi xóa.
- **Màn hình:** `PickupBranchScreen`, `PickupMenuScreen` (dùng lại thẻ sản phẩm và sheet tùy chọn), `PickupCartScreen`, `PickupSlotScreen`, `PickupConfirmScreen`, `PickupOrderDetailScreen`; tab Đơn hàng thêm nhóm "Đặt trước/Mang về".
- **Trạng thái tách đôi:** thanh toán và chế biến luôn hiển thị thành hai dòng (xem mapping mục 2).
- **Demo Mode:** tương tác đầy đủ — slot giả có chỗ/đầy/khóa, đặt, "thanh toán thử (chỉ để test)", tiến trình pha, đến nhận, hết hạn. Bảng điều khiển Demo có nút kích trạng thái. Mọi nhãn Demo ghi rõ là thử nghiệm.
- **Main API:** đọc thật khung giờ (sau đăng nhập) và danh sách đơn đặt trước của tôi. **Tạo đơn và thanh toán ở Main API chưa mở** cho đến khi P2/P3 và các GAP liên quan được duyệt; app hiển thị "Chưa khả dụng ở bản này", tuyệt đối không giả thành công.
- **Ngoại tuyến/lỗi:** trạng thái đang tải, rỗng, lỗi có nút thử lại, mất mạng; slot đầy hoặc quá hạn khóa ⇒ tải lại danh sách và báo rõ; tạo đơn mất kết nối ⇒ đóng băng giỏ, tra cứu lại theo khóa trước khi cho gửi lại.

## 5. Ranh giới an toàn lượt này

Nhánh/worktree riêng từ `main` mới nhất; không động `aicos-main`, không migration/seed, không triển khai, không commit/push, không bật cờ production, không thêm tài khoản/JWT vào môi trường vận hành. Không dùng API Staff với token Customer.
