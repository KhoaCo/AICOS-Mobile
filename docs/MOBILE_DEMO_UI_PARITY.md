# Đối chiếu UI Demo và API — 2026-11-12

Nguyên tắc: dùng lại widget Demo khi cùng dữ liệu/nghiệp vụ, không dựng lại một thiết kế khác. Backend là nguồn trạng thái; nút chưa có nghiệp vụ được giữ disabled thay vì chạy Demo mutation trong phiên thật.

## Chi tiết bàn: phần đã chỉnh

MainTableDetailScreen tiếp tục dùng chính TableDetailScreen: AppBar, thông tin bàn, thông báo Bar, các lượt, menu ba chấm, tổng tiền và action bar. Chi tiết lượt dùng chính OrderDetailSheet (xem ORDER_ROUND_UI_PARITY.md).

- Header nhận tên chi nhánh từ MainStaffController, không dùng areaName làm tên chi nhánh hoặc hardcode Q.1. Khi chưa có tên chỉ hiện AICOS Coffee.
- TableInformationCard giữ thiết kế cũ, nhưng hiển thị Ngừng phục vụ đúng trạng thái nguồn thay vì Chờ dọn khi adapter dùng presentation fallback. Nhân viên chưa có dữ liệu không bị kết luận là chưa phân công.
- TableTotalCard dùng cùng nhãn Tổng tiền; không đưa tên service Ordering vào UI. Giá trị total/due vẫn lấy session bill, không sửa công thức tài chính.
- Action bar giữ hai vị trí/nút như Demo. Bill action API giữ disabled khi chưa hỗ trợ, Gọi thêm món giữ handler/session guard cũ. Demo defaults vẫn bật theo quyền cũ.
- Nút/menu sửa-hủy/ghép/tách chưa có workflow an toàn không được mở chỉ để tạo cảm giác giống Demo.

## Các trang khác: đối chiếu hiện tại

| Trang | Widget/data hiện tại | Kết luận |
| --- | --- | --- |
| Đăng nhập | LoginScreen/form chung, API identity/branch thật | Giữ UI chung; không thay credentials |
| Sơ đồ bàn | MainTableMapView dùng TableScreenHeader/TableCard/takeaway area chung | Giữ các widget chung; khu/chi nhánh từ API |
| Menu/Tạo đơn/Giỏ | CreateOrderScreen/ProductCatalog/ProductCustomizationSheet/Cart dùng chung; option groups thật | Đã dùng chung nền UI; không bỏ validation để giống dữ liệu mẫu |
| Chi tiết lượt tại bàn | OrderDetailSheet chung | Đã nối lại đúng sheet, không tự chuyển màn xử lý |
| Home | Header/QuickActions chung, MainHomeView còn layout/data riêng | PARTIAL: shift, QR queue, support data chưa đầy đủ; không giả số liệu; chỉ đổi nhãn kỹ thuật sang ngôn ngữ người dùng trong lượt này |
| Đơn hàng/Serving | API Order/Kitchen queue khác Demo ServingTask từng món | PARTIAL: cần phân biệt Order, ticket, cup; không map aggregate status thành claim từng ly giả. Cup rollout vẫn có gate riêng |
| Hồ sơ/ca làm | MainBackendAccountScreen riêng; chức năng ca có khoảng trống API | PARTIAL, chưa chứng nhận UI/flow parity toàn bộ |
| Thông báo | API staff notifications riêng | Cần kiểm tra loại dữ liệu/điều hướng thực tế trước parity sâu |

Không tuyên bố tất cả trang đã giống Demo. Đây là đợt sửa Chi tiết bàn và đối chiếu các trang còn lại; các nhóm PARTIAL vẫn cần triển khai từng bước. Không phá các chức năng API đang đúng hoặc thay dữ liệu giả để lấp khoảng trống.

## Xác minh và Git

Test bổ sung điều hướng MainTable → sheet Demo → explicit processing; kiểm tra branch thật và bill action disabled. Nhóm liên quan 15 PASS. Full suite/analyzer cuối và kết quả Git ghi trong IMPLEMENTATION_LOG.md.

Người dùng đã yêu cầu commit/push Mobile, ghi đè giới hạn mặc định không tự commit của AGENTS.md trong phạm vi này. Bao gồm các thay đổi Mobile đã làm và đang chờ trước lượt này (Serving/Cup adapter, UI, retry/cart, tests, docs, local runner), không commit repository Backend. Ảnh AVD đen do lỗi hệ thống được loại bỏ, không công bố làm ảnh nghiệm thu. Không đưa fixture entry tạm, .env, APK hoặc credentials vào Git.
