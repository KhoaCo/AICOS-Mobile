# QR Mang về — đối chiếu source và phần cần duyệt (17/11/2026)

Checkpoint tiếp theo: người dùng đã duyệt triển khai Mock/test cô lập. Phần admission/recovery và UI đang được triển khai theo [TAKEAWAY_QR_INTEGRATION.md](TAKEAWAY_QR_INTEGRATION.md). Báo cáo bên dưới là audit trước triển khai, không còn có nghĩa chưa có endpoint Staff mới. Provider thật và chính sách thu lại sau FAILED vẫn BLOCKED.

Trạng thái **BLOCKED phần tích hợp mới**, không bật lựa chọn QR Mang về. Báo cáo này sửa rõ cách hiểu: Backend có online-payment API, nhưng chưa có contract staff capability/idempotency đủ để nối an toàn theo yêu cầu hiện tại. Không cần tạo Bill/Session giả cho Takeaway.

## Đã có và nên giữ

Trong Backend reviewed worktree:

- `PaymentEndpoints.cs`: POST `/api/v1/payments/transactions/`, GET danh sách theo `orderId`, GET theo `paymentId`, POST cancel/query/simulate và webhook hiện có. Không xóa/đổi tên các endpoint đang phục vụ Web FE.
- `OnlinePaymentCreation.CreateAsync`: khóa theo Order, kiểm tra tenant/branch/giá thật/trạng thái, lưu attempt PENDING và reference trước khi gọi provider; không giữ DB transaction khi gọi HTTP. Cùng actor/provider/amount/branch được trả attempt PENDING cũ; có unresolved khác thì 409. Giữ các bảo vệ này.
- `OrderSettlementEndpoints.GetAsync`: snapshot READ ONLY theo Order, tách Pending/AwaitingOrderSync/Settled/ReconciliationRequired. Dùng làm dữ liệu đối soát, không coi là permit tự đóng phiên.
- Cash capability hiện chỉ công bố `cashCollectionVersion/cashIdempotency/cashBlocksPendingOnline`. Không suy ra khả năng QR từ các field Cash.

## Thiếu hoặc có rủi ro

1. Online create chưa nhận durable idempotency key riêng cho intent của Mobile. Dedup theo PENDING không tương đương same-key replay qua mọi terminal state: nếu lần đầu mất response rồi attempt đã FAILED, gửi lại create có thể tạo attempt mới. Không tự giải quyết bằng retry POST từ UI.
2. Chưa có staff capability/version xác nhận provider nào thực sự được phép cho Takeaway, môi trường nào chỉ là Mock và cơ chế khôi phục attempt sau timeout. Không dùng local feature flag hoặc danh sách provider enabled làm bằng chứng đã tích hợp ngân hàng.
3. GET `/transactions/{id}` gọi `ExpireIfDueAsync` và có thể SaveChanges. **Không coi GET này là read-only** khi chuẩn bị smoke test vận hành. GET list và settlement là các đường đọc cần ưu tiên; contract status mới phải nói rõ side effect.
4. `MerchantResolver` có fallback cho Mock enabled khi không có merchant setting. Cần chốt guard Mock test-only phía Backend cho luồng staff Takeaway, tương tự hạn chế rõ ở SessionBilling; Mobile không tự chọn Mock để thu tiền thật.

## Phương án tối thiểu xin duyệt

- Mở rộng additive staff capabilities: phiên bản online admission, durable replay guarantee, provider code/khả dụng/test-only và status read contract. Tên field/DTO cụ thể phải review với Backend/Web FE, chưa mặc định đã tồn tại.
- Tái sử dụng online-create hiện có với idempotency header hoặc endpoint staff additive nếu không thể giữ tương thích. Bind key với tenant, actor, branch, order, provider và request hash; replay trả đúng attempt kể cả đã FAILED/SUCCEEDED, payload drift 409. Không gọi lại provider Create trên retry.
- Có đường GET read-only khôi phục attempt theo durable request identity; không cần Cash Precheck/ca OPEN cho QR. Không cho cashier bấm simulate hoặc tự mark-paid ở Mobile.
- Giữ xác minh provider/webhook, duplicate receipt guard, Cash/QR race lock và settlement hiện có. QR không vào Cash drawer; báo cáo theo chi nhánh theo chính sách đã chốt. Không triển khai Refund hay thay đổi doanh thu gross/net.
- Rà EF model/index hiện có trước khi quyết định migration; nếu thiếu chỗ lưu key/hash/unique phải trình SQL additive + rollback. **Chưa đề xuất schema cụ thể là đủ và chưa được apply vào database chính.**

## Kiểm thử cần có khi được duyệt

PostgreSQL/Redis/Gateway cô lập: tạo PENDING, duplicate concurrent create, lost response trước/sau provider I/O, same-key replay sau FAILED/SUCCEEDED, actor/branch/payload mismatch, QR/Cash race, callback trùng/đến trễ, provider chưa cấu hình, Mock bị cấm ngoài test, read-only status không ghi dữ liệu, Dashboard/Reporting không đếm đôi và QR không cộng két. Flutter kiểm tra cùng các trạng thái lỗi và không tự PAID.

Không sửa code service/API, schema hoặc dữ liệu vận hành trong lần rà soát này. Cần duyệt Backend contract trước khi viết luồng QR Mang về mới.
