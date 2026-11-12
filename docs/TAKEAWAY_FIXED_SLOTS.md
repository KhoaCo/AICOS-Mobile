# 10 ô Mang về cố định — 2026-11-13

## Quyết định mới của người dùng

Sau phiên bản mỗi đơn một ô, người dùng chốt lại **10 ô MV01–MV10 cố định**: ô trống mở tạo đơn; ô có đơn mở đúng chi tiết. Phần Mang về chỉ xuất hiện khi chọn khu Mang về, không lặp trong Tất cả.

## Đã triển khai

- Luôn dựng 10 vị trí trên lưới dùng chung Demo/API, cùng kích thước card bàn và responsive cũ. Ô chưa có đơn hiển thị Trống / + Tạo đơn.
- `TakeawaySlots` giữ thứ tự theo ID đơn đang hiển thị. Đơn mới lấp vị trí trống, đơn còn hoạt động giữ vị trí khi refresh/reorder; đơn không còn trong tập đã tải trả vị trí hiển thị về trống. Đây không phải thao tác release Claim/custody của Kitchen.
- Khi bấm tạo tại MV03, giữ vị trí giao diện trong lúc mở trang tạo đơn. API callback chỉ ghi nhận ID thật **sau khi submit thành công**; khi quay lại, gắn đúng ID đó vào MV03. Hủy/quay lại hoặc lỗi không tạo đơn giả/không đánh dấu ô có khách. Tắt click lặp trong lúc tạo.
- Demo dùng chênh lệch mã đơn của repository local sau khi đóng trang tạo; API dùng callback `onMainOrderCreated`, không suy đoán ID từ thời gian hoặc tự chọn một đơn do nhân viên khác tạo.
- Khi có hơn 10 đơn, 10 vị trí vẫn giữ nguyên; các đơn vượt số ô xuất hiện dưới mục “Đơn mang về khác”, vẫn mở theo ID thật. Không tạo MV11 hoặc giấu đơn.
- Khi đang tải/lỗi, ô chưa có dữ liệu không cho bấm tạo từ slot. Các guard vai trò và create-order/session/idempotency hiện có vẫn giữ nguyên. Đơn Mang về luôn type Takeaway, không gửi TableId=MVxx.

## Phạm vi lưu trữ

MV01–MV10 là **vị trí sắp xếp trong giao diện đang mở**, không phải 10 bàn Dine-in trong database và không phải mã nhận món. Mã đơn thật luôn hiển thị. Chọn lại khu/remount, đổi chi nhánh hoặc khởi động lại có thể xếp lại vị trí. API hiện tại chưa lưu vị trí MV, nên đây chưa phải sơ đồ giữ chỗ đồng bộ giữa nhiều thiết bị. Nếu cần vị trí giống nhau trên mọi máy, phải thiết kế contract lưu vị trí theo branch và concurrency riêng; không tự đổi schema trong task này.

Không tạo thêm dữ liệu database trong lượt 10 ô này. 30 bàn thật đã thêm ở lượt trước vẫn giữ nguyên, mỗi chi nhánh 40 bàn, tổng 120.

## File và kiểm thử

Model mới `takeaway_slots.dart`; widget `takeaway_empty_slot.dart`; cập nhật `takeaway_map_section.dart`, Demo adapter/router, Main map/router và callback optional của CreateOrderScreen. Không đưa logic Backend vào Mobile.

6 test mới: đúng 10 ô khi chưa có đơn, giữ ID và overflow, hủy tạo, lỗi tạo, trả về ID thật vào đúng ô, mở đơn thứ 11 theo ID. Test nhãn refresh được đổi để kiểm tra tái sử dụng ô trống thay vì tăng MV vô hạn. Nhóm liên quan **44 PASS**, full Flutter **220 PASS / 0 FAIL**, analyzer **0 issues**. Nhóm 44 và 6 test mới đã nằm trong tổng 220; không cộng dồn. Đây là widget/HTTP mock, không phải nghiệm thu multi-device/DB E2E.

Người dùng yêu cầu commit/push các phần đã kiểm tra: Mobile UI/metadata/tests/docs và BE script/báo cáo thêm bàn, lên main từng repo sau khi kiểm tra remote. Không đưa .env, token, APK/build, DPAPI hoặc evidence tạm vào Git. Không triển khai Backend/migration hoặc thay schema khi push.
