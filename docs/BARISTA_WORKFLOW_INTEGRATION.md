# Barista: tiếp nhận, pha chế và in

Checkpoint 17/11/2026: runtime smoke mới đã đưa Barista OFF nên điện thoại nhận 503. Đã khôi phục **riêng API Barista local ON**, giữ **worker in OFF** và giữ Admission/CupV1/SessionBilling OFF. Migration cũ và quyền vẫn đủ, không chạy lại SQL. Health/Gateway 200, auth GET thiếu/sai token 401; fingerprint toàn bộ bảng Kitchen và các container khác không đổi. Chưa thao tác tiếp nhận/pha/in bằng tài khoản trên điện thoại. Chi tiết Backend: `docs/BARISTA_API_RUNTIME_RESTORE.md`, `docs/BARISTA_API_RUNTIME_RESTORE_RESULT.json`.

Checkpoint: 14/11/2026. Sau phê duyệt bổ sung, Barista đã bật trên Backend **local `aicos-main`**, với schema `aicos_kitchen.kitchen` đã nâng cấp. Default Backend chung vẫn OFF; không triển khai production. Kết quả thực tế: `AICOS-BE/docs/BARISTA_LOCAL_DEPLOYMENT.md`.

## Màn hình và luồng

- Tài khoản Barista thuần vào `MainBaristaScreen`: Trang chủ, Đơn pha chế, Bàn chỉ xem, Lịch sử, Thống kê. Giữ theme AICOS; không có chấm công, thu tiền hay đóng phiên. Tài khoản kiêm nhiệm có quyền pha chế mở màn này bằng nút **Quầy Barista**, vẫn giữ luồng thu ngân hiện tại.
- Danh sách phân trang 30 phiếu, bộ lọc trạng thái và bàn; Trang chủ giới hạn năm phiếu chờ. Thống kê/số phiếu theo bàn lấy aggregate Backend riêng, không đếm từ trang hiện tại. API lỗi không tự chuyển dữ liệu Demo.
- `BaristaTicketScreen`: trước tiếp nhận chỉ có nút tiếp nhận; sau tiếp nhận mới mở in tem/in lại và pha chế. Refresh 15 giây và kéo tải lại chỉ GET, không tạo job in.
- Bottom sheet chọn món/số tem mặc định bằng số ly. Hủy không gửi request. Xác nhận gửi đúng itemId/copies; Backend giới hạn tổng 200 tem. Tem không có giá hoặc số thứ tự ly.
- Theo đơn `WholeOrder`: chỉ hoàn thành toàn phiếu sang READY. `CupV1`: dùng API Start/Ready và timestamp từng CupId có sẵn; không biến WholeOrder thành phục vụ từng ly, không thêm Claim/Serve của Barista.
- Giờ UTC hiển thị UTC+7. Giờ đặt lấy Ordering, giờ xuống Bar lấy Kitchen, không đánh đồng hai mốc. Chi tiết lấy khu vực hiện tại từ Backend sau chuyển bàn; không dùng tên khu vực cũ đã truyền lúc mở màn hình. Tên hoàn thành tra Identity, không hiển thị ID thay tên.

## API và xử lý lỗi

`MainBaristaRepository` đọc `/api/v1/kitchen/barista/tickets`, `/summary`, `/table-summary`; lỗi thống kê không giấu danh sách đã tải thành công. Lỗi sơ đồ bàn không khóa chức năng pha chế. Hiển thị chưa xác minh khi thiếu metadata.

`BaristaTicketRepository` đọc `/tickets/{id}`, `/print-jobs/{id}/preview`, gửi `/accept`, `/labels`, `/reprint-slip`. Request có idempotency key và body cố định; mất ACK chỉ cho gửi lại yêu cầu cũ. Không retry bằng nhân viên khác sau đăng xuất; 409 yêu cầu tải lại. Không gửi tác vụ khi dữ liệu chi tiết chưa được xác minh hoặc đang gửi.

Trạng thái in: QUEUED / PRINTING / PRINTED / FAILED / UNKNOWN. UNKNOWN không tự gửi lại. In lại phiếu cần xác nhận rủi ro nếu kết quả cũ chưa xác định, tạo job mới có liên kết audit. Preview/sao chép HTML không gửi máy in. Kết quả test hiện rõ **MOCK**, không báo đã in máy thật.

Feature Backend OFF trả 503 và UI giải thích chưa bật luồng; không tự bật feature hoặc chạy migration. Demo Mode và UI thu ngân hiện tại vẫn độc lập.

## File chính

- Model: `lib/models/barista_ticket.dart`.
- Repository: `lib/repositories/main_barista_repository.dart`.
- Screens: `lib/screens/main_barista_screen.dart`, `lib/screens/barista_ticket_screen.dart`.
- Widgets: `lib/widgets/barista/` (card, thống kê, chọn tem và preview).
- Navigation: `lib/navigation/app_router.dart`, điểm mở từ `main_staff_screen.dart` cho tài khoản kiêm nhiệm.
- Preview tem cũ: giữ dữ liệu CupId/index trong model để tương thích, bỏ số thứ tự khỏi phần hiển thị tem.

## Kiểm thử và giới hạn

- Flutter regression cuối: **309 PASS / 1 SKIP**, analyzer **0 issues**. Test live-stack Bill opt-in bị skip khi thiếu môi trường, không tính là đã chạy.
- Barista riêng: **13/13 PASS**; HTTP mock, có retry mất ACK, chống retry sau đăng xuất, lỗi thống kê, không in khi mở/hủy sheet, số tem và responsive toàn màn Home/Detail, thống kê/chọn tem ở **360/393/430px**. Đây không phải E2E trên điện thoại thật.
- Backend regression checkpoint: **548 PASS / 51 SKIP**. Kiểm thử backend Barista/CupV1/adapter **16/16 PASS** với InMemory/mock, không dùng để chứng minh transaction PostgreSQL.
- PostgreSQL/Redis + Gateway + printer Mock cô lập: **24 nhóm PASS / 0 BLOCKED**, đã kiểm tra cả giờ đặt từ Ordering và khu vực hiện tại. Xem bằng chứng cuối tại `AICOS-BE/docs/BARISTA_STACK_TEST_EVIDENCE.json` và báo cáo Backend. Container vận hành giữ nguyên; container/network test đã được dọn.
- Cần duyệt migration `20261114041318_KitchenBaristaWorkflow` và quyền mới trước khi bật Backend. Chưa apply database vận hành; chưa kết nối/in thử máy thật, chưa hiệu chuẩn giấy/tem và chưa kiểm tra Web FE thực tế.

Chi tiết Backend và SQL: `AICOS-BE/docs/BARISTA_WORKFLOW_IMPLEMENTATION.md`, `AICOS-BE/docs/migrations/barista-workflow/README.md`. Không deploy, commit hoặc push trong task này.
