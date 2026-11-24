# T12 — Đóng việc: K80, Web, CI/Git (24/11/2026)

Phạm vi: chỉ phần T12 không cần người dùng duyệt thêm. Không đổi database, flag, source nghiệp vụ; không commit/push.

## 1. K80 (preview/mock) — PASS, không có lỗi mới

| Kiểm tra | Kết quả |
| --- | --- |
| `flutter analyze` | 0 issues |
| Nhóm hóa đơn/giảm giá/đóng phiên (`customer_receipt_k80_test`, `customer_receipt_api_test`, `session_estimate_document_test`, `session_discount_test`, `session_no_charge_close_test`) | 39 PASS, 0 FAIL |
| **Toàn bộ test Mobile** (`flutter test --dart-define=AICOS_MAIN_API=false`), lần đầu sau các thay đổi trong ngày (hủy đơn, giảm giá + chọn nhanh + gỡ giảm giá, phục hồi CRUD, sửa `Duplicate keys`, T10) | **779 PASS, 10 SKIP, 0 FAIL** (mốc trước: 762 PASS / 10 SKIP) |

- Tài liệu K80 (`CUSTOMER_RECEIPT_K80.md`) khớp code hiện tại ở các điểm kiểm được: tạm tính ghi "PHIẾU TẠM TÍNH – CHƯA THANH TOÁN", có test tạm tính kèm giảm giá, chỉ in khoản có dữ liệu, QR PENDING không in như PAID.
- 10 test SKIP là các live test cần stack thật; không tính PASS.
- **NOT RUN**: máy in K80 thật (người dùng nói để sau), tiếng Việt/logo/độ dài giấy trên thiết bị in, iOS/macOS.

## 2. Web FE — không kiểm được

Web FE chưa có source local, nên không báo Web E2E. Phía Backend, các guard legacy vẫn nằm trong bộ test tích hợp (764 PASS / 69 SKIP / 0 FAIL ở lần chạy T10), không phải kiểm thử bằng Web thật.

## 3. CI PR #50 — chưa kiểm được theo SHA mới

- Máy này không có `gh` trong PATH, và nhánh `be/e2e-device-hold-20261124` (HEAD `a378d19`, gồm sửa `scripts/smoke-docker.sh`) **chưa lên remote** lúc kiểm tra (`git ls-remote` rỗng). Nên chưa có CI nào chạy cho bản sửa smoke test; trạng thái cũ (FAIL "Compose stack smoke test", FAIL Dependency Review) không được dùng làm kết luận cho SHA mới.
- Việc của chủ repo: bật Dependency graph (Dependency Review fail do repo chưa bật, không liên quan code). Không tắt workflow, không bỏ check để merge.
- Sau khi Codex push, xem check của đúng SHA; không merge PR #50 khi "Compose stack smoke test" chưa xanh.

## 4. Git

Codex làm theo [CODEX_COMMIT_PUSH_HANDOFF_20261124.md](CODEX_COMMIT_PUSH_HANDOFF_20261124.md). Số test full suite ở trên thay cho "chưa chạy full suite" trong file đó.

## 5. Task còn BLOCKED (cần người dùng quyết, chưa làm)

T5 (TTL/Manager custody), T6 (Item Transfer V2 WIP + reservation mơ hồ), T7 (hủy từng ly, sửa món đã gửi), T8 (nghĩa của "ghép bàn"), T9 (thu theo nhóm tách), T11 (payOS thật: ingress, branch Nguyễn Huệ, giao dịch cụ thể).
