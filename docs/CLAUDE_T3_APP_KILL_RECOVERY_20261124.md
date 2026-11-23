# T3 — Khôi phục lệnh hủy/giảm giá khi app bị tắt (24/11/2026)

Kết luận ngắn: **chưa cần journal lưu trên máy.** Sau khi app bị kill, Backend là nguồn sự thật và đã đủ chặn lệnh trùng. Mình thêm bộ test chứng minh điều đó thay vì thêm lưu trữ. Không đổi code sản phẩm, Backend hay database.

## Hiện trạng đã đọc

- Lệnh chưa rõ kết quả (key + body) chỉ nằm trong bộ nhớ: `MainOrderCancellationRepository` và `MainSessionDiscountRepository`, được giữ theo `(tenant, user, branch, session[, order])` trong `MainOperationsRepository`. Ứng dụng **chưa có** thư viện lưu trữ cục bộ (`pubspec.yaml` không có `shared_preferences`/secure storage/`path_provider`).
- Code ghi rõ: "GET cannot correlate an unknown POST to its idempotency key" (`main_order_cancellation_repository.dart`). Tức Backend không cho tra ngược một key đã mất.

## Vì sao không cần journal để an toàn

| Lệnh | Sau khi kill, app đọc lại thấy gì | Chặn trùng ở đâu |
| --- | --- | --- |
| Hủy cả đơn | `GET .../cancellation` trả `operation` (QUEUED/APPLIED/COMPLETED) kèm id. App dùng `_acknowledged` từ GET để `retry` theo **operation id** (`/{id}/retry`), không cần key cũ. `canRequest=false` nên không tạo yêu cầu hủy mới | Backend: mỗi đơn chỉ một operation; yêu cầu thứ hai bị 409. Mobile: `cancel()` bị từ chối khi `canRequest=false` |
| Giảm giá | `GET .../manual-discount` trả `revision`, `operationId`, `mode`, `value`, tổng đã tính. Giá trị đã lưu hiện ra ngay | Backend: `PUT` bắt buộc `expectedRevision` + `expectedFingerprint`; lệnh dựng từ view trước khi kill bị 409 (stale). Mobile luôn dựng lệnh mới từ view vừa GET |
| Lệnh chưa kịp gửi khi kill | Không có gì ở Backend; GET thấy `canRequest=true`/`revision` cũ | Không có gì để trùng |

Điều **mất** khi kill: key/body gốc (không phát lại được đúng lệnh cũ) và cảnh báo "có yêu cầu chưa rõ kết quả". Người dùng thấy **kết quả thật** từ Backend thay vì cảnh báo. Không có đường nào tự tạo lệnh mới hoặc phát lại với key mới nếu kết quả cũ chưa rõ: lệnh mới luôn đi sau một lần GET.

## Test mới (`test/table_crud_command_recovery_test.dart`, nhóm `app kill`)

Mô phỏng kill bằng **repository mới tinh trên cùng trạng thái máy chủ giả** (không phải kill tiến trình thật trên máy):

1. Kill trước khi gửi: không có lệnh nào chờ, hủy bình thường sau đó (1 POST).
2. Hủy đã commit trước ACK rồi kill: GET thấy operation, `canRequest=false`, `cancel()` lần hai bị từ chối, vẫn chỉ 1 POST tạo; `retry` đi đúng `/operation-id/retry`, kết quả `COMPLETED`.
3. Giảm giá đã commit trước ACK rồi kill: view hiện revision 1 và 10.000đ; lệnh kế tiếp mang `expectedRevision=1`, fingerprint hiện tại và **key mới** (2 key khác nhau).
4. Hai lệnh cùng lúc: lệnh thứ hai bị chặn tại chỗ cho cả hủy và giảm giá, chỉ 1 request đi.

Kết quả: file này **14 PASS** (10 cũ + 4 mới), analyzer **0 issues**. Các ca sau đã có test từ trước: đổi người dùng/chi nhánh, response sai scope/version, trạng thái hủy không lùi, thoát/tải lại. Không chạy full suite.

Giới hạn: 409 stale của Backend được mô tả trong tài liệu Backend và đã đạt ở E2E cô lập, không được mô hình hóa trong test Mobile (double không tự trả 409). Kill thật trên điện thoại: **NOT RUN**.

## Nếu vẫn muốn journal bền vững (cần duyệt trước, chưa làm)

Lợi ích duy nhất: hiện lại cảnh báo "yêu cầu trước chưa rõ kết quả" sau kill. Cái giá:

- Thêm thư viện lưu trữ vào `pubspec.yaml` (ví dụ `shared_preferences`) → kéo theo plugin Android. Kế hoạch cấm tự đổi Gradle; cần duyệt.
- Phải thiết kế vòng đời (hết hạn, xóa khi logout, scope theo tenant/user/branch/session/order), tuyệt đối không lưu mật khẩu/JWT/secret.
- Không phát lại tự động được: Backend không có lookup theo key, nên chỉ có thể hiện cảnh báo, không "đối chiếu" chính xác. Muốn đối chiếu đúng cần endpoint tra operation theo key/hash: đổi contract Backend → gate riêng.

Khuyến nghị: không làm cho đến khi có nhu cầu UX thực tế.
