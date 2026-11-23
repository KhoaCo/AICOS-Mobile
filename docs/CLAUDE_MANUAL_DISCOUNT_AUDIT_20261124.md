# Manual Discount MVP — audit 9 yêu cầu (24/11/2026)

Yêu cầu được dán lại là bản mô tả của tính năng **đã triển khai** (xem [SESSION_MANUAL_DISCOUNT.md](SESSION_MANUAL_DISCOUNT.md)). Theo kế hoạch bàn giao, không viết lại phần DONE: audit từng điều khoản với code/test/tài liệu, bổ sung chỗ thiếu bằng chứng, ghi blocker. Không sửa Backend, database vận hành, không deploy/commit/push.

## Kết quả theo yêu cầu

| # | Yêu cầu | Trạng thái | Bằng chứng | Còn lại |
| --- | --- | --- | --- | --- |
| 1 | Giảm toàn Bill theo % hoặc VND | **DONE** | API `PUT /orders/qr/sessions/{id}/manual-discount`; Mobile form. Stack TEST + máy thật: lưu `PERCENT 10` rồi `AMOUNT 10.000`, rồi `PERCENT 0`; tổng 70.000 → 60.000 → 70.000 (DB `session_discount_events`, phiên bản 1–6) | — |
| 2 | Thu ngân nhập mức giảm + lý do | **DONE** | Form: chuyển Số tiền/Phần trăm, ô lý do bắt buộc 5–250 ký tự (máy thật hiện lỗi khi trống). Mới: nút **Gỡ giảm giá** (xem dưới) | Chọn nhanh mức giảm/lý do: đang chờ người dùng chốt giá trị |
| 3 | Backend kiểm tra quyền, tính lại, lưu lịch sử | **DONE** | Xác minh Identity hiện tại + role, một transaction cho audit + số tiền, phân bổ số nguyên. PostgreSQL scratch 25 PASS, E2E cô lập, bảng audit có actor/revision/mode/value/reason | Không thay đổi trong lượt này |
| 4 | Không cộng dồn promo, không về 0đ | **DONE (source/test)** | Form và Backend chặn ≥ tạm tính, 100%; promo/unknown discount fail closed | **NOT RUN trên máy thật:** nhập số vượt tổng và 100% (đang chờ người dùng thử) |
| 5 | Gọi thêm/hủy món → thu ngân xác nhận lại | **DONE (E2E)** | Fingerprint đổi → `reviewRequired`; Cash bị chặn, Backend từ chối Freeze (E2E CRUD: "Cancellation invalidates discount review; Cash blocked until explicit review") | NOT RUN trên máy thật |
| 6 | Bill đã PAID không sửa được | **DONE (E2E)** | Sau PAID, lưu giảm giá trả 409 (E2E CRUD) | NOT RUN trên máy thật |
| 7 | Tổng tiền trên Cash/QR, Reporting, K80 | **PARTIAL** | Cash/QR dùng chung Bill Quote của Backend (Mobile không tự trừ tiền). K80 phiếu tạm tính: code hiển thị "Giảm giá" + tổng sau giảm; **thêm test mới `estimate shows the Backend manual discount and the net total`** (trước đó chỉ có test "không bịa giảm giá"), PASS. Reporting ghi nhận tiền thực thu (đã trừ giảm giá) | Reporting chưa có chỉ số giảm giá/gross-net: **BLOCKED chính sách** (cùng blocker gross/net trong E2E CRUD). QR thật chưa kiểm với giảm giá (chỉ Mock). Hóa đơn K80 **đã thanh toán** có giảm giá chưa chạy trên máy thật; máy in thật để sau |
| 8 | Chống trùng, retry, thu sai số tiền | **DONE** | `Idempotency-Key` + request hash, lost ACK giữ nguyên body/key, nút "Xác minh yêu cầu cũ", đua giảm giá vs Cash chỉ một bên thắng (E2E), không retry tự động khi 409 | Hủy/giảm giá sau khi app bị kill: PARTIAL (T3) |
| 9 | Dine-in trước, Takeaway sau | **Dine-in DONE; Takeaway BLOCKED** | Tài liệu chốt "chưa giảm giá Takeaway" | Cần contract riêng (Takeaway tính theo `orderId`, không có Session Bill) |

## Thay đổi trong lượt này

- **Mobile (chưa commit):** `lib/widgets/billing/session_discount_form.dart` thêm nút **Gỡ giảm giá**, chỉ hiện khi bàn đang có giảm giá; chỉ kiểm lý do (≥5 ký tự), gọi lại cùng lệnh nhập `0`, vẫn có hộp xác nhận "Gỡ giảm giá?". Backend không đổi. Test mới trong `test/session_discount_test.dart`.
- **Test:** `test/session_estimate_document_test.dart` thêm 1 ca K80 có giảm giá.
- **Kiểm tra:** analyzer **0 issues**; 34 test (`session_discount_test.dart`, `table_crud_command_recovery_test.dart`, `table_crud_ui_safety_test.dart`, `login_error_toggle_test.dart`) PASS; `session_estimate_document_test.dart` 5 PASS (4 cũ + 1 mới). Không chạy full suite.

## Chọn nhanh mức giảm và lý do (đã làm theo "dùng mặc định")

`session_discount_form.dart`: các nút chọn nhanh điền vào đúng hai ô cũ, không đổi quy tắc Backend.

- Chế độ Phần trăm: `5%`, `10%`, `15%`, `20%`. Chế độ Số tiền: `5.000đ`, `10.000đ`, `20.000đ`, `50.000đ`, mức nào lớn hơn hoặc bằng tạm tính thì ẩn.
- Lý do: "Khách thân thiết", "Món lỗi / phục vụ chậm", "Khuyến mãi tại quầy", "Khác" (xóa ô và focus để tự gõ).
- Test mới: `quick picks fill amount and reason and save the same command` và `amount quick picks hide values not below the subtotal`. Một test cũ (`discount reload requires discard...`) phải đổi từ `ensureVisible` sang `scrollUntilVisible` vì form cao hơn làm nút cuối nằm ngoài vùng dựng của danh sách lười; các khẳng định giữ nguyên.
- Kiểm tra: analyzer **0 issues**; 48 test (`session_discount_test`, `table_crud_command_recovery_test`, `table_crud_ui_safety_test`, `main_table_menu_test`, `session_estimate_document_test`, `login_error_toggle_test`) PASS; không chạy full suite.

## Bằng chứng trên máy thật (stack TEST, không phải Docker local)

Đã xác nhận bằng DB của stack TEST, bàn `TEST-GIAM-GIA-2`:

- Giảm % và VND, giá trị mới thay giá trị cũ (revision tăng), gỡ bằng giá trị `0` (revision 6 và 8).
- **Nút chọn nhanh: PASS.** Phiên bản 9 lưu `PERCENT 20.00` với lý do đúng nguyên văn "Khách thân thiết" (nút `20%` + nút lý do), tổng giảm 14.000đ trên 70.000đ.
- Phiên bản 8 (`PERCENT 0`) phù hợp với nút **Gỡ giảm giá** nhưng không chứng minh được là bấm nút hay nhập 0 (lý do được gõ tay), nên ghi là *chưa xác nhận riêng cho nút*.
- Ca vượt tổng/100%, PAID, thêm-hủy món và hóa đơn K80 đã thanh toán có giảm giá vẫn **NOT RUN** trên máy.

## Blocker và quyết định còn chờ

1. Reporting gross/net và phân tích giảm giá: cần chính sách (cùng T9).
2. Takeaway: cần contract riêng.
3. Chọn nhanh mức giảm/lý do (đề xuất mặc định 5/10/15/20%, 5k/10k/20k/50k, 4 lý do): chờ người dùng xác nhận; giới hạn mức giảm theo vai trò (nếu muốn) là quy tắc kinh doanh cần Backend, chưa tự thêm.
4. Giảm giá trên QR thật, K80 máy in thật: để sau theo plan.
