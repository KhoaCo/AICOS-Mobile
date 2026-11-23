# CRUD — kết quả Gate SQL local ngày 23/11/2026

**Gate SQL PASS.** Đây là biên bản tại điểm dừng trước runtime. Sau đó người dùng đã duyệt bật API; [runtime local đã smoke PASS](TABLE_CRUD_LOCAL_RUNTIME.md). Các đoạn “ứng dụng vẫn dừng/chưa duyệt” bên dưới ghi trạng thái lịch sử của riêng Gate SQL.

Đích được duyệt: Docker `aicos-main-postgres`, cluster `7703616372368646182`, chỉ hai database `aicos_ordering` và `aicos_kitchen`. Không dùng mô hình `aicos_db.public` của Backend cũ; PostgreSQL Windows không nằm trong gate này.

## Kết quả thực thi

Đã kiểm tra backup mới, restore trên container riêng không publish host port, checksum và preflight trước khi chạy. Tám stage đều exit 0 và được xác minh riêng:

| Stage | Database | File dưới BE `docs/proposals/` |
| --- | --- | --- |
| 1 | Ordering | `crud-prerequisites/01_expand.PROPOSAL.sql` |
| 2 | Ordering | `crud-prerequisites/02_grants.PROPOSAL.sql` |
| 3 | Ordering | `session-discount/01_expand.PROPOSAL.sql` |
| 4 | Ordering | `session-discount/02_grants.PROPOSAL.sql` |
| 5 | Ordering | `order-cancellation/01_ordering_expand.PROPOSAL.sql` |
| 6 | Kitchen | `order-cancellation/02_kitchen_expand.PROPOSAL.sql` |
| 7 | Ordering | `order-cancellation/03_ordering_grants.PROPOSAL.sql` |
| 8 | Kitchen | `order-cancellation/04_kitchen_grants.PROPOSAL.sql` |

| Phạm vi | Trước | Sau |
| --- | ---: | ---: |
| Bảng Ordering / cột | 13 / 167 | 18 / 236 |
| Bảng Kitchen / cột | 12 / 161 | 13 / 171 |
| Tổng bảng / cột | 25 / 328 | 31 / 407 |

Sáu bảng thêm mới đều rỗng: ba prerequisite Apriori từ main, audit giảm giá, journal hủy đơn và Kitchen receipt. Có 6 PK, 5 FK cùng service, 5 CHECK và 21 index hợp lệ. Không tạo FK xuyên service. Đã kiểm tra quyền thực tế, gồm SELECT journal chuyển bàn; audit/receipt không được DELETE/TRUNCATE và các trường bất biến không được UPDATE.

**23 bảng nghiệp vụ / 208 dòng cũ giữ nguyên số lượng và hash.** Metadata 25 bảng gốc giữ nguyên; EF history chỉ thêm đúng bốn marker. Không tạo Order/Payment, không sửa giá hoặc trạng thái Bill/session/ticket.

Backup nằm ngoài Git: `%LOCALAPPDATA%/AICOS/backups/table-crud-20261123-26bb4d2c05/manifest.json`, hai file `.dump.dpapi`. Cần giữ Windows profile/máy hiện tại để giải mã DPAPI CurrentUser. Restore drill xác minh schema/dữ liệu trên cluster riêng `7711217432044699694`; dùng `--no-owner --no-acl`, nên không coi drill là kiểm chứng restore quyền/ownership. Quyền local được kiểm tra riêng sau GRANT. Không rollback trên database đang dùng.

## Kiểm thử và giới hạn

- CRUD Gateway E2E cô lập: **26 PASS / 1 nhóm chính sách BLOCKED**; bao gồm một Flutter real-HTTP widget test PASS, không phải điện thoại thật.
- Flutter full: **752 PASS / 10 SKIP**, analyzer **0 issues**. Test live CRUD tự SKIP khi không chạy bằng stack runner; lượt real-HTTP được báo riêng.
- Backend focused: **51 PASS / 0 SKIP**; exact cancellation SQL PostgreSQL: **1 PASS**. Không cộng các lần chạy có phạm vi chồng lặp.
- Không kiểm thử máy in, Web FE, payOS thật hoặc thao tác trên điện thoại trong gate này.

## Điểm dừng

Chỉ PostgreSQL được khởi động; 14 container còn lại vẫn dừng, không thay ID/image/thời điểm khởi động. `MigrateOnStartup=false`. Không đổi mật khẩu/JWT, chạy seed, bật API hay feature, commit/push hoặc merge PR.

Bước riêng tiếp theo cần duyệt runtime: image phù hợp, machine key hủy đơn ngoài Git, dừng Apriori background, bật guard trước capture/dispatcher và smoke chỉ đọc. Gate SQL hiện tại không cho phép tự thực hiện bước đó.

Sửa/hủy từng ly sau submit, ghép hai phiên có khách, thu tiền nhóm tách và đóng phiên không thu tiền vẫn cần duyệt contract; không được báo toàn bộ CRUD đã hoàn thành. Chi tiết ở Backend `docs/TABLE_CRUD_REMAINING_CONTRACTS_FOR_APPROVAL.md`.

Biên bản đầy đủ: BE worktree `%TEMP%/aicos-payment-main-integration-20261119/docs/TABLE_CRUD_LOCAL_GATE_RESULT_20261123.md`. Xem thêm [tiến độ CRUD](TABLE_CRUD_COMPLETION.md).
