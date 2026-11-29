# Guest/Customer R7 — khoảng trống bản đồ và ưu đãi/AI: khảo sát và đề xuất (29/11/2026)

> **Kết quả (29/11/2026):** D1–D5 được duyệt "Theo khuyến nghị". Phase 1 (endpoint công khai + bản đồ chỉ có bàn) đã làm và thử trên stack cô lập + điện thoại. Người dùng hỏi thiếu lối ra vào/WC/thu ngân nên **Phase 2 (tiện ích) cũng đã làm** (bảng `table_facilities` + API quản lý + đưa vào sơ đồ công khai + app vẽ), chưa có màn quản lý Web và **chưa deploy** (migration cần duyệt riêng). Chi tiết và bàn giao: `CODEX_GUEST_CUSTOMER_R7_COMMIT_HANDOFF_20261129.md`.

Trạng thái: **chỉ khảo sát + đề xuất, chưa code, chưa đổi Backend/DB/Gateway/`aicos-main`.** Theo kế hoạch R7 ("chỉ thiết kế proposal nếu chưa đủ"). Mọi đề xuất cần duyệt riêng trước khi làm. Nguồn: code Backend `main` tại `ba0d434` (đã gồm Gate F và sửa điểm) và code Mobile `main` tại `0c6aec5`.

## 1. Hiện tại app làm gì với bản đồ

- Demo: màn "Bản đồ" vẽ theo `MapFloor` (nhãn tầng, tỷ lệ, tiện ích WC/Bar/Thu ngân/Cầu thang/Lối vào…, bàn với tọa độ chuẩn hóa 0..1, cây trang trí) và "Bạn đang ở đây" từ bàn đã quét.
- Backend thật: `CustomerCapabilities.map = false` ⇒ tiện ích "Bản đồ" ở Home không mở được. Đây là hành vi trung thực, không dùng dữ liệu giả. Không có lỗi nào cần sửa.

## 2. Backend có gì (đã đọc code, không chạy)

| Có | Chi tiết |
| --- | --- |
| Khu vực | `TableAreas`: `Name`, `SortOrder`, theo chi nhánh. Có thể xem mỗi khu như một "tầng/khu" của bản đồ. |
| **Tọa độ bàn** | `DiningTable.PositionX/PositionY` (số nguyên, `null` được, 0–10000), lưu bằng `PUT /tables/floor-plan/layout` (quyền Management); một ô của khu không được hai bàn dùng chung. Dữ liệu mẫu dùng dạng lưới cột/hàng (ví dụ 2 cột × 5 hàng). |
| Sơ đồ cho nhân viên | `GET /tables/floor-plan?branchId=…` (**Staff**): khu + bàn kèm `Status`, `QrToken`, `QrCodeUrl`. |
| Tra QR công khai | `GET /tables/public/qr/{token}` (ẩn danh): chỉ `TableCode`, `AreaName`, `CanOrder`, `BranchId`, `TableId`. |

**Đính chính tài liệu mapping cũ** (`GUEST_CUSTOMER_BACKEND_MAPPING.md` dòng 19 ghi "không có tọa độ"): Backend **đã có tọa độ bàn** theo lưới. Cái chưa có là phần còn lại bên dưới.

## 3. Khoảng trống để làm bản đồ cho khách

| # | Cần | Có chưa | Ghi chú |
| --- | --- | --- | --- |
| G1 | Đọc sơ đồ **công khai** (khách chưa đăng nhập, chưa quét) | **Chưa** | `floor-plan` chỉ cho Staff và trả `QrToken` (bí mật, không được lộ cho khách). Cần endpoint công khai riêng, không có `QrToken`. |
| G2 | Kích thước mặt bằng/tỷ lệ | Chưa | Có thể suy ra từ ô lớn nhất của lưới (không cần đổi schema); sai lệch nhỏ chấp nhận được. |
| G3 | Tiện ích (WC, Bar, Thu ngân, Cầu thang, Lối vào…) | **Chưa, cần schema** | Không có bảng nào. Cần bảng + màn quản lý cho Manager. |
| G4 | Phiên bản bố cục để app biết khi nào tải lại | Chưa | Có thể dùng `ETag`/ngày sửa; hoặc để phase 2. |
| G5 | Bàn đang dùng/trống cho khách | Có ở Staff (`Status`) | Lộ tình trạng kinh doanh ra công khai; không nên mặc định. |
| G6 | "Bạn đang ở đây" | Có sẵn | Quét QR trả `TableCode` và `AreaName`; khớp với bàn trên sơ đồ. |

## 4. Đề xuất

**Phase 1 (khuyến nghị, không đổi schema, không migration):**

- **Backend:** thêm `GET /api/v1/tables/public/branches/{branchId}/floor-plan` (ẩn danh, cùng kiểu với `GET /menu/public/branches/{branchId}/menu`; chi nhánh phải Active, cache ngắn, giới hạn tần suất). Trả: các khu (`Id`, `Name`, `SortOrder`) và bàn (`TableCode`, `Capacity`, `PositionX`, `PositionY`, `AreaId`). **Không** trả `QrToken`, `QrCodeUrl`, `Status`, `Id` bàn nội bộ nếu không cần. Bàn chưa có tọa độ không trả vị trí.
- **Mobile:** `MainCustomerRepository` thêm bản đồ từ endpoint này: mỗi khu là một tầng; tọa độ chuẩn hóa theo hộp bao của lưới của khu; tỷ lệ suy ra từ hộp bao; "Bạn đang ở đây" khớp theo mã bàn; **không** có tiện ích nên chú giải ẩn phần đó; `capabilities.map = true` chỉ khi chi nhánh có ít nhất một bàn có tọa độ; bàn thiếu tọa độ liệt kê "chưa có vị trí" thay vì đoán; tình trạng "đang dùng" không hiện ở bản thật.
- Kiểm chứng: test hợp đồng + giao diện (8 viewport × 3 cỡ chữ), stack cô lập PostgreSQL + Redis, thử trên điện thoại; **không** triển khai lên `aicos-main` trước khi được duyệt riêng (đây là endpoint mới, không có migration).

**Phase 2 (cần duyệt riêng, làm sau):** bảng tiện ích theo khu (`type`, vị trí, kích thước, ghi chú) + phiên bản bố cục + màn quản lý cho Manager trên Web; app đọc thêm tiện ích. Có đổi schema ⇒ cần kế hoạch backup/migrate/rollback riêng như Gate F.

**Phương án khác:** giữ nguyên (ẩn tiện ích Bản đồ ở bản thật). Rủi ro bằng không, nhưng khách không có bản đồ.

## 5. Ưu đãi chung và gợi ý AI (kết luận: giữ ẩn, không làm trong R7)

- **Ưu đãi chung cho khách:** Backend không có API công khai cho khuyến mãi. Chỉ có voucher cá nhân của thành viên (`/customers/me/vouchers`, đã đọc ở R5) và ô mã khuyến mãi khi checkout của thành viên. R6 đã ẩn bộ lọc "Ưu đãi" ở bản thật. Cần Backend thêm API khuyến mãi công khai (và chính sách hiển thị) mới làm được.
- **Gợi ý AI:** dịch vụ AI trong Gateway hiện là placeholder (501) cho chat/dự báo; dịch vụ `ai-models` có `/recommendations` nhưng chạy riêng, chưa nối Gateway, và chưa có chính sách đồng ý/dữ liệu cá nhân. Hàng "Gợi ý" ở bản thật giữ rỗng, **không** ghi là AI. Không đề xuất làm lúc này.

## 6. Quyết định cần bạn chọn (mỗi mục có đề xuất)

| # | Câu hỏi | Đề xuất |
| --- | --- | --- |
| D1 | Làm Phase 1 (endpoint công khai + bản đồ chỉ có bàn)? | **Có**: giá trị thật, không migration, rủi ro thấp. |
| D2 | Endpoint mới đặt ở đâu? | Dịch vụ Table, `tables/public/...`, ẩn danh, cùng mẫu menu công khai, **không** lộ `QrToken`/`Status`. |
| D3 | Hiện bàn đang dùng/trống cho khách? | **Không** ở bản thật (lộ tình trạng kinh doanh); chỉ hiện chú giải trong Demo. |
| D4 | Tiện ích (WC/Bar…) làm khi nào? | Phase 2, sau khi có phản hồi dùng thật và duyệt schema. Chưa làm bây giờ. |
| D5 | Ưu đãi chung và gợi ý AI? | Giữ ẩn, ghi trong báo cáo R9 là "chưa có API", không làm trong R7. |

## 7. Chưa làm / rủi ro

- Chưa chạy gì với dữ liệu thật; dữ liệu thật của `aicos-main` chưa kiểm xem bàn đã có tọa độ chưa (Docker Desktop đang tắt khi soạn). Nếu bàn thật chưa có tọa độ thì Phase 1 cho bản đồ rỗng cho tới khi quản lý đặt vị trí bàn.
- Bản đồ vẽ từ lưới cột/hàng chỉ là sơ đồ ước lượng, không phải mặt bằng đo đạc.
- Endpoint công khai là bề mặt mới: cần giới hạn tần suất, không trả dữ liệu nội bộ, và có test để `QrToken` không bao giờ xuất hiện trong phản hồi.
