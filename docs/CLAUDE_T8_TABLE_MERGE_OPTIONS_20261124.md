# T8 — Ghép hai phiên có khách: hai lựa chọn để duyệt (24/11/2026)

Trạng thái: **người dùng chọn "A trước, B sau" (24/11/2026).** Phương án A (liên kết chỗ ngồi) đã có code + test, cờ TẮT, migration **chưa áp** vào database nào, ảnh Docker chưa build lại (mục 6). Phương án B (gộp hóa đơn thật) vẫn BLOCKED, chờ T6 chốt chủ nợ từng ly và duyệt riêng.

## 1. Hiện trạng (đọc từ source Backend tích hợp và Mobile)

- Một bàn chỉ có **một phiên mở** (`TableSession`: `TableId`, `TableCode`, trạng thái `Open/Closed`, lý do đóng `Paid/Staff/Expired`). Mọi order thuộc một phiên.
- Mỗi phiên có tối đa **một Bill** (`session_bills`, chỉ mục duy nhất `(TenantId, SessionId)`), kèm `Fingerprint`, `QuoteJson`, `session_bill_orders` (đơn nào nằm trong Bill), attempt thu tiền, journal.
- "Chuyển bàn" (T4, đã chạy thật) chỉ chuyển **cả phiên sang bàn trống**; bàn đích có phiên mở bị từ chối với mã `table.target_occupied` (`DurableTableTransferService.cs`). Không có API ghép, không có bảng liên kết phiên, không có lý do đóng "đã ghép".
- Mobile: mục "Ghép bàn" ở menu bàn chỉ hiện thông báo "API chưa có" (`main_table_action_notice.dart`); UI Demo cũ nói "Khách, order và bill của S01 sẽ ghép vào S02" tức kỳ vọng sản phẩm là **gộp thật**.
- Các ràng buộc đã có và phải giữ: giảm giá thủ công theo revision/fingerprint, hủy đơn an toàn, guard đóng phiên cần bằng chứng đã trả, Cup/serving (T5/T6) chưa chốt chủ nợ từng ly.

## 2. Lựa chọn A — Liên kết chỗ ngồi, giữ Bill riêng

Hai bàn được đánh dấu là một nhóm ngồi (ví dụ S01 + S02 cho đoàn đông). Mỗi phiên vẫn có order, Bill, thanh toán riêng; không phiên nào kết thúc vì ghép.

- Thay đổi: một bảng liên kết nhóm (Ordering), API tạo/gỡ liên kết, hiển thị nhóm trên Mobile (nhãn "S01 + S02", mở nhanh hóa đơn của từng bàn).
- **Không đụng** Payments, Bill, giảm giá, Kitchen, tiền. Rủi ro thấp, làm nhanh.
- Giới hạn: khách vẫn nhận hai hóa đơn; không phải "gộp hóa đơn". UI phải nói rõ "liên kết", không dùng chữ "ghép hóa đơn".
- Hợp với: nhóm khách muốn ngồi chung nhưng trả riêng.

## 3. Lựa chọn B — Gộp nghĩa vụ về một phiên/Bill sống sót

Phiên nguồn (ví dụ S01) bị gộp vào phiên đích (S02): order chuyển sang phiên đích, Bill đích là Bill duy nhất, phiên nguồn kết thúc.

Đề xuất MVP an toàn (cần duyệt từng điểm):

1. Điều kiện: cùng chi nhánh, cả hai phiên `Open`, bàn Dine-in; nguồn **chưa chạm tiền** (không Bill có attempt/payment, không giữ QR PENDING), không có hủy đơn đang chờ, không có chuyển bàn đang chạy; Bill nguồn nếu đã tạo thì phải ở trạng thái chưa có attempt và bị "đóng" bằng bản ghi hợp lệ, **không giả PAID**, không xóa.
2. Giảm giá thủ công: nếu nguồn có giảm giá, phải gỡ trước (hoặc quản lý duyệt lại sau gộp); sau gộp Bill đích đổi fingerprint nên giảm giá của đích cũng phải xem lại.
3. Order: cập nhật phiên của order sang phiên đích bằng saga có outbox/recovery; Kitchen cập nhật mã bàn như chuyển bàn; tem/claim/ly đã pha giữ nguyên owner, chỉ số bàn đổi. **Phụ thuộc T6** để chắc mỗi ly chỉ một chủ nợ.
4. Phiên nguồn kết thúc với lý do mới (ví dụ `Merged`) và trỏ tới phiên đích; cần migration nhỏ ở Ordering và bảng journal ghép.
5. Kiểm: tổng tiền sau gộp = tổng hai bên; chỉ thu một lần mỗi ly; race thanh toán/thêm món/đóng/Bar; restart từng service.

- Rủi ro cao hơn nhiều, đụng Ordering + Payments + Kitchen, cần migration và rollout riêng.
- Hợp với: khách ghép bàn rồi trả một hóa đơn.

## 4. Khuyến nghị

Nếu nhu cầu thật là "khách ngồi chung, trả chung" thì **B**, nhưng làm theo từng bước: làm **A trước** (an toàn, giá trị ngay), rồi B sau khi T6 chốt chủ nợ từng ly. Nếu cần chọn một thì chọn theo cách khách trả tiền.

## 5. Chưa làm cho đến khi được duyệt

Phương án B: không viết API gộp, không đổi Payments/Bill/Kitchen. Áp migration, build/chạy ảnh mới và bật cờ của phương án A cũng chưa làm (mục 6).

## 6. Phương án A đã làm (source + test, chưa chạy thật)

**Backend (Ordering)**

- `TableSession.SeatingGroupId` (Guid?, null = không liên kết) + `JoinSeatingGroup/LeaveSeatingGroup`; chỉ mục lọc `(tenant_id, seating_group_id)`.
- Migration `20261124114509_OrderingSeatingLink`: thêm cột `seating_group_id uuid null` và chỉ mục; sinh bằng `dotnet ef` offline (design factory, không kết nối DB). **Chưa áp.** Cột nullable, bảng không bị khóa lâu; Down xóa chỉ mục rồi cột.
- API (`Features/Qr/SeatingLinkEndpoints.cs`), cờ `TableSeatingLink:Enabled` mặc định `false` (tắt → 503), vai trò Cashier/BranchManager/BrandAdmin, đọc lại tài khoản qua `IDiscountActorVerifier`:
  - `GET /api/v1/orders/qr/sessions/{id}/seating-link` → `{sessionId, groupId?, members[]}` (chỉ phiên đang mở; nhóm còn một bàn thì coi như không có nhóm).
  - `POST` `{targetSessionId}` → liên kết. Từ chối `409`: `seating.session_closed`, `seating.different_branch`, `seating.same_table`, `seating.already_linked` (hai nhóm khác nhau không tự gộp), `seating.group_full` (tối đa 6 bàn); gọi lại cho cặp đã cùng nhóm là no-op.
  - `DELETE` → rời nhóm; nhóm còn một bàn mở thì tự giải tán.
  - Khóa tư vấn theo chi nhánh cho mọi thay đổi liên kết.
- **Không đụng** order, Bill, Payments, Kitchen, đóng phiên. Đóng phiên không cần sửa: bàn đã đóng tự rơi khỏi danh sách thành viên mở.
- Test `SeatingLinkTests` (10): nhóm hai bàn thấy từ hai phía; liên kết không đổi order/Bill/trạng thái phiên; idempotent + bàn thứ ba vào nhóm; hai nhóm không tự gộp; tối đa 6; gỡ bàn và nhóm hai bàn giải tán; phiên đã đóng rơi khỏi nhóm và không liên kết được; khác chi nhánh/chính nó bị từ chối; chỉ quầy có tài khoản hợp lệ đổi được; cờ tắt → 503. Toàn bộ `AICOS.Services.IntegrationTests`: **774 PASS / 69 SKIP / 0 FAIL** (trước: 764). Là HTTP TestServer + EF InMemory, **không phải PostgreSQL/Gateway E2E**; khóa tư vấn Postgres và đua hai thu ngân chưa chạy.

**Mobile**

- Menu "Ghép bàn · Giữ hóa đơn riêng" mở bảng chọn (`SeatingLinkSheet`): bàn khác đang có khách để liên kết, hoặc "Gỡ liên kết". Xác nhận trước khi gửi; nói rõ không gộp món/tiền.
- Backend chưa bật (404/503) → hộp thoại "Ghép bàn chưa được bật" (có nói gộp hóa đơn thật chưa có). Chỉ gọi GET/POST/DELETE `seating-link`; không có lệnh order/Bill/thanh toán.
- Test mới `seating_link_test.dart` (9) + sửa `main_table_menu_test.dart`. Analyzer 0 issues; **toàn bộ test Mobile 788 PASS / 10 SKIP / 0 FAIL**.

**Rollout (chưa làm, cần duyệt riêng)**: sao lưu DB Ordering → áp migration (thêm cột nullable) → build ảnh Ordering mới → bật `TableSeatingLink__Enabled=true` → thử trên máy thật với hai bàn có khách. Rollback: đặt cờ về `false`; cột để nguyên (null) vô hại.

**Chưa kiểm tra**: nhóm hiện chỉ xem được trong bảng chọn của menu, chưa có nhãn nhóm trên sơ đồ bàn (có thể làm sau).

## 7. Đã triển khai và thử trên máy thật (người dùng duyệt kế hoạch 24/11/2026)

| Bước | Kết quả |
| --- | --- |
| Backup | `pg_dump -Fc aicos_ordering` ra `D:\ki9\sep490\backups\seatinglink-20261124-185738\` (ngoài Git, header PGDMP hợp lệ, có danh sách bảng khi `pg_restore -l`), kèm file SQL đã áp (SHA256 `16387A7F…DBACB`). Chưa thử khôi phục sang DB tạm |
| Migration | Áp bằng `psql` một transaction từ SQL do `dotnet ef migrations script` sinh offline: `ALTER TABLE ordering.table_sessions ADD seating_group_id uuid` (nullable) + chỉ mục lọc + 1 dòng `__ef_migrations_history` (`20261124114509_OrderingSeatingLink`). Kiểm lại: cột có (`uuid`, nullable), chỉ mục có, history đúng; số phiên/đơn không đổi, 0 dòng có nhóm |
| Ảnh Ordering | `aicos-main/order:seating-20261124-55b06d45`, build từ cây làm việc chưa commit (chứa cả T10); đổi ảnh trước với mọi cờ giữ nguyên (container cũ giữ: `aicos-main-order-before-seating-img-0c0a4462`), 0 lỗi |
| Bật cờ | `TableSeatingLink__Enabled` `(không có) → true` (container cũ giữ: `aicos-main-order-before-seating-on-15f2a458`); `SessionNoChargeClose__Enabled=true` giữ nguyên |
| App | Cài lại bản có menu liên kết, người dùng đăng nhập lại |
| Thử thật | Người dùng tạo đơn thử ở S01 (`6c817957…`, Pending, Unpaid), mở S03 → "Ghép bàn · Giữ hóa đơn riêng": log Ordering ghi `GET seating-link` 200 → `POST seating-link` 200 (liên kết S03↔S01) → `GET` 200 → `DELETE seating-link` 200 (gỡ). Sau khi gỡ: 0 phiên có nhóm. Phiên S01 và S03 vẫn `Open` |
| Không đụng tiền/đơn | Payments: 8 Bill, 4 Payment (không đổi); đơn mới duy nhất là đơn thử S01; không lỗi trong log |
| Chưa kiểm tra | Trạng thái DB **giữa** lúc liên kết và gỡ (tôi chỉ đọc sau khi đã gỡ; việc ghi nhóm dựa vào test tự động + 200 của POST); thông báo/giao diện hiển thị cho người dùng; nhóm 3+ bàn; thử hai thu ngân đồng thời; khóa tư vấn Postgres |

Rollback: đặt `TableSeatingLink__Enabled=false` (tạo lại container). Cột và chỉ mục để nguyên vô hại; muốn gỡ hẳn: `DROP INDEX ordering.ix_table_sessions_tenant_id_seating_group_id; ALTER TABLE ordering.table_sessions DROP COLUMN seating_group_id; DELETE FROM ordering.__ef_migrations_history WHERE migration_id='20261124114509_OrderingSeatingLink';` (chỉ khi không dùng nữa, và sau khi hạ cờ + đổi lại ảnh cũ).
