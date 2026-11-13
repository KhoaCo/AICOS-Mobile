> Cập nhật source Bill mới: [SESSION_BILL_INTEGRATION.md](SESSION_BILL_INTEGRATION.md). Các kết luận BLOCKED/API chưa có bên dưới thuộc checkpoint trước. Source Cash và QR test đã có; schema vận hành, QR ngân hàng thật và E2E toàn stack chưa được triển khai.

# Yêu cầu API Backend cho UI hiện có

## Source P0 đã sửa — chưa rollout (2026-11-13)

- GET `/orders/qr/sessions/{id}/close-eligibility` đã được code/test phía BE,
  Mobile đã tích hợp tùy chọn vào kiểm tra giao dịch, nhận 404 vẫn unknown.
  Advisory không thay thế POST close; used session còn bị chặn để tránh đóng sai.
- Payments response thêm `requiresReconciliation`; không thu lại khi local
  Expired/Cancelled nhưng provider chưa xác minh. Bill-scoped APIs vẫn thiếu.
- Đã chốt không gọi thêm sau Bill PAID. Chưa có Ordering checkout fence bền vững
  để chống mọi race với thanh toán hoặc Web legacy không tham chiếu session.
- SQL draft 4 bảng Payments nằm tại `AICOS-BE/docs/proposals/session-billing/`.
  Chưa EF migration/Ordering DDL/triển khai; không coi draft là sẵn sàng apply.
- Báo cáo source/test/blocker: `AICOS-BE/docs/SESSION_BILL_P0_IMPLEMENTATION.md`.

## Audit bổ sung Session Bill — 2026-11-13

Bảng API thực tế, source evidence, P0 và phương án chờ duyệt:
[SESSION_BILL_BACKEND_AUDIT.md](SESSION_BILL_BACKEND_AUDIT.md).

- GET settlement hiện có được nối vào thao tác đối soát **chỉ đọc**, không xác nhận
  Bill PAID/close và không tạo một Bill theo từng Order.
- P0 source: PaymentSucceededHandler gọi CloseIfSettledAsync mà chưa kiểm tra
  hoàn tất Serving; explicit close/idle close cũng cần rà soát khóa và eligibility.
- P0 source: CreateAsync online có thể thay pending attempt khác bằng cancel/create;
  không tái sử dụng hành vi này cho Bill khi chưa đối soát.
- GET transaction detail hiện gọi ExpireIfDueAsync (có thể ghi/phát event), nên
  không xem là endpoint smoke/poll chỉ đọc. Mobile mới chỉ dùng GET settlement.
- GET Payments Bill/session, Cash/QR Bill, safe close và print contract tiếp tục
  BLOCKED. Không sửa Backend hoặc database trước khi được phê duyệt.


## Audit cho Session Bill Detail — 2026-11-13

Source Payments main hiện có `/transactions`, `/transactions/cash`, transaction
query, webhooks và order settlement; không có các Bill endpoints dưới đây.
Mobile chưa gọi endpoint giả và chưa thay đổi contract Backend.

| Nhu cầu | Tình trạng | Tác động Mobile |
| --- | --- | --- |
| GET `/api/v1/payments/bills?sessionId=...` | MISSING | Đang đọc Ordering session aggregate, header Chưa xác minh; chưa phân biệt Bill not-found 404 với Bill tồn tại |
| POST `/api/v1/payments/bills/{billId}/payments/cash` | MISSING | Chặn thu tiền theo phiên; không dùng cash order trong vòng lặp |
| POST `/api/v1/payments/bills/{billId}/payments/qr` | MISSING | Chọn QR được ở UI, không tạo QR/giao dịch hoặc tự xác nhận thành công |
| Query/realtime/recovery payment theo Bill | MISSING | Chưa có paymentId gắn Bill để đối soát timeout/reopen/pending |
| Bill ID/status/version/subtotal/discount/tax/fee | MISSING | Chỉ hiển thị trường có dữ liệu; không suy ra PAID hoặc gán khoản thiếu bằng 0 |
| Print job/ack + cấu hình máy in | MISSING | Chỉ preview tạm tính; chưa thể xác nhận in thật hoặc in invoice PAID |
| Close eligibility serving + settlement + concurrency | BLOCKED | Đóng phiên chưa khả dụng; không thu lại khi chỉ close lỗi |

Hợp đồng mới cần review riêng: tenant/branch/session ownership; một session nhiều
order/một Bill; authoritative totals và persisted status; idempotency key/requestId
gắn Bill + expectedVersion; chặn pending giao dịch chưa đối soát; query trạng thái
đáng tin cậy; provider/webhook được xác minh. Không cho Cashier tự đánh dấu QR PAID.
Cash phải ghi nhận amountReceived và trả change/transactionRef từ Backend; retry
cùng định danh, timeout phải đối soát trước thu mới. In không cập nhật payment.

Preview hiện dùng dữ liệu Order snapshot và total aggregate read-only, có nhãn
chưa xác minh và chưa có billId. Chưa có giao thức/thiết bị in được chốt nên chưa
cài plugin, không giả định Bluetooth/TCP/USB hoặc khổ giấy thiết bị.


## Bổ sung từ bố cục Table Detail theo ảnh — 2026-11-13

- Route Mobile Hóa đơn phiên bàn đã có; điều hướng không tạo bill/payment. Chưa có
  persisted Payments Bill API phù hợp nên Cash/QR, in chính thức và đóng phiên vẫn
  BLOCKED. Nút Thanh toán chỉ mở màn kiểm tra bill với thông báo hiện trạng.
- Cần subtotal/discount/total và Bill status/version authoritative; tổng hợp
  Ordering hiện chỉ đủ đọc total/paid/due. Không suy ra PAID hoặc giảm giá 0.
- History hiện chỉ hiển thị timestamp đã có trên session/order. Cần API lịch sử
  phiên tenant/branch-scoped nếu muốn audit đầy đủ tác nhân, gửi Bar, transfer,
  thanh toán/đóng phiên; pagination/cursor cho phiên nhiều sự kiện. Không tạo
  endpoint giả hoặc lịch sử local thay audit Backend.
- Tiến trình thanh toán/đóng phiên ở UI giữ trung tính cho tới khi có bằng chứng
  chính thức từ Payments/Table contracts. Không dùng due=0 để tự đóng bàn.
- Tên người gọi món: current authenticated ID dùng fullName Identity; các ID khác
  dùng staff display-names. Source đã có endpoint nhưng OpenAPI Identity runtime
  local chưa công bố; cần cập nhật runtime riêng nếu muốn tra đủ nhân viên khác.
- Những yêu cầu này chỉ được ghi nhận, chưa đổi Backend/public contract hoặc schema.


## Đối chiếu Backend main — Chi tiết phiên bàn, 2026-11-13

Mục này là kết quả source audit mới nhất cho Table Detail. Các endpoint ở các
mục cũ phía dưới có thể là đề xuất/UI Demo, không mặc định đã có trong main.
Không có migration hoặc API Backend nào được thay đổi trong đợt Mobile này.

| API/contract | Tình trạng thực tế | Mobile |
| --- | --- | --- |
| GET Orders QR sessions + `/{sessionId}/bill` | Có aggregate `sessionId,total,paid,due,orders`; chưa phải persisted Payments Bill | Đọc, xác minh sessionId, hiển thị số Backend trả |
| GET Order + POST `/{orderId}/deliver` | Có WholeOrder idempotent, role counter, Cup guard | Fresh read + xác nhận; không suy diễn từ Payment |
| Payments transactions/cash/query | Theo Order, không đáp ứng một bill nhiều order | Giữ Takeaway; chặn DineIn payment riêng từng order |
| `/hubs/kitchen` JoinPosGroup | Có xác thực role/tenant/branch; Kitchen status/ready hints | SignalR hint → REST refresh; không coi push là nguồn sự thật |
| `/hubs/orders` | QR sessionToken hoặc Customer; không hỗ trợ Staff theo session | Không dùng guest token hoặc giả JWT để vượt guard |
| Payments bill theo session + Cash/QR bill | Chưa có contract phù hợp trong source main | BLOCKED, không gọi endpoint giả |
| Close session đủ serving/settlement/concurrency | Chưa bảo đảm đầy đủ | Disable close tại Chi tiết bàn |
| Identity đa role issuance | Entity/DTO hiện một Role | Nhận optional roles backward compatible, không đổi quyền Backend |

### Ưu tiên Backend đề xuất (chưa triển khai/chưa duyệt)

1. **P0 — Bill theo session:** một session nhiều order/một Bill; service Payments sở hữu
   Bill, đọc Ordering qua service contract thay vì truy cập bảng service khác.
   Đề xuất GET `/api/v1/payments/bills?sessionId=...` trả billId/sessionId,
   subtotal/discount/total/paid/due/currency/status/version và các order thuộc bill.
   Phiên rỗng, đã đóng hoặc không thuộc tenant/branch phải được xử lý rõ.
2. **P0 — Cash/QR bill-scoped:** endpoint mới additive sau đánh giá Web FE;
   request billId/sessionId, expectedVersion, requestId/idempotency key; Cash có
   amountReceived. QR tạo intent PENDING và trả paymentId, expiry, payload/URL từ
   provider; GET query theo paymentId để khôi phục sau mất mạng/mở lại app.
   Backend xác minh bằng chứng/provider callback và chống replay trước SUCCESS;
   không cho client tự đánh dấu thành công. Không dùng existing order cash loop
   để giả thanh toán một Bill.
3. **P0 — Close:** cần kết quả eligibility (reason/version) từ serving và settlement,
   validation authoritative tại close; serialize close và add order theo session,
   idempotency/audit. Payment thành công không tự đóng phiên. Close lỗi không thu lại.
   Quyết định chính sách trả trước/gọi thêm phải được duyệt trước khi code.
4. **P1 — Session progress:** trả CupId/orderItemId/state/custody/deliveredAt hoặc
   snapshot version phù hợp CupV1; chưa có dữ liệu không được map whole-order
   Ready/Completed thành trạng thái từng ly. Provenance source và ảnh optional
   nên bổ sung additive, không thay request/response Web đang dùng.
5. **P1 — Identity/SignalR:** duyệt role canonical/đa role issuance và Staff session
   subscription có tenant/branch guard; không suy diễn role SERVER từ chuỗi bất kỳ.
   Giữ hub khách và legacy contract hiện có.

Điều kiện nghiệm thu cần thêm: nhiều order/một Bill, cancel/refund không sai tiền,
Cash/QR race + retry/lost ACK, QR pending/fail/success thật từ provider, token expiry,
phân quyền/chi nhánh, hai staff add/serve/close đồng thời, tiền đã trả nhưng close
lỗi, reopen app khi payment pending. Dùng database test riêng; không tự tạo schema,
fixture hoặc giao dịch trên database vận hành.

---

Tài liệu này mô tả API cần cho ứng dụng AICOS Staff dùng chung đã triển khai: Đăng nhập,
Home Dashboard, Sơ đồ bàn, Chi tiết bàn, Tạo đơn / Gọi thêm món, Đơn hàng,
Thông báo, Cá nhân/Ca làm việc và nghiệp vụ phát hành/in bill, xác nhận thanh
toán, đóng bill. Đối soát và chốt két cuối ca chưa nằm trong phạm vi hiện tại.

## 1. Thứ tự Backend có thể triển khai

| Ưu tiên | Nhóm API | Có thể làm ngay | Phụ thuộc |
| --- | --- | --- | --- |
| P0 | Quy ước response, enum, lỗi và xác thực JWT | Có | Không |
| P1 | Chi nhánh, đăng nhập, nhân viên và ca làm việc | Có | P0 |
| P1 | Danh sách bàn và chi tiết bàn | Có thể làm song song Auth | P0 |
| P1 | Danh mục món, size và topping | Có thể làm song song Bàn | P0 |
| P2 | Tạo đơn / gọi thêm món | Sau API Bàn và Menu | Auth + Bàn + Menu |
| P2 | Hoàn tất dọn bàn | Sau API Bàn | Auth + Bàn |
| P3 | Dashboard và tiếp nhận yêu cầu hỗ trợ | Sau khi có dữ liệu bàn/order | Auth + Bàn + Order |
| P3 | Theo dõi và phục vụ món tại bàn | Sau API Order | Auth + Order + Staff |
| P3 | Danh sách đơn mang về đang hoạt động | Sau API Order | Auth + Order + Menu |
| P3 | Yêu cầu sửa/hủy order và thao tác phiên bàn | Sau API Order/Bill | Auth + Bàn + Order + Bill |
| P3 | Chuyển/Ghép bàn, Tách/Điều chỉnh bill và audit log | Sau API Order/Bill | Auth + Bàn + Order + Bill |
| P3 | Phát hành/in bill, thanh toán và đóng bill | Sau API Order/Bill | Auth + Order + Bill + Payment |
| P4 | Realtime Bar, bill, thanh toán | Làm sau REST API | Các API P1–P3 |

BE nên bàn giao theo từng lát dọc để Mobile tích hợp sớm:

1. Đăng nhập thật và lấy thông tin ca.
2. Thay mock Sơ đồ bàn và Chi tiết bàn.
3. Thay mock Menu.
4. Gửi order thật và cập nhật lại bàn.
5. Thay mock Home Dashboard.
6. Tích hợp in bill, thanh toán và đóng bill cho Thu ngân.
7. Bổ sung realtime hoặc polling.

## 2. Quy ước dữ liệu chung

- Tiền là số nguyên VND, ví dụ `110000`; không trả chuỗi `110.000đ`.
- Thời gian dùng ISO 8601 có múi giờ, ví dụ
  `2026-10-14T14:15:00+07:00`.
- Không trả chuỗi tương đối như `2 phút trước`; Mobile tự tính từ `createdAt`.
- BE trả mã enum, Mobile ánh xạ sang nhãn tiếng Việt.
- BE tự tính giá từ menu hiện hành, không tin giá hoặc tổng tiền do Mobile gửi.
- Mỗi lệnh tạo order phải hỗ trợ idempotency bằng `requestId` hoặc header
  `Idempotency-Key`.
- Response thành công dùng `data`; response lỗi dùng `error`.

### Enum thống nhất

```text
TableArea: GROUND_FLOOR | FIRST_FLOOR | BALCONY
TableStatus: VACANT | OCCUPIED | CLEANING
BarStatus: WAITING | PREPARING | COMPLETED
OrderItemStatus: WAITING | PREPARING | READY | SERVING | SERVED | CANCELLED
BillPrintStatus: NOT_ISSUED | PRINTING | SUCCEEDED | FAILED
PaymentStatus: UNPAID | AWAITING_CONFIRMATION | PAID | CLOSED
```

Ba trạng thái Bar, in bill và thanh toán phải độc lập. Bar hoàn thành không đồng
nghĩa bill đã in hoặc khách đã thanh toán. Ứng dụng hỗ trợ `WAITER` và `CASHIER`.
Waiter chỉ gửi yêu cầu thanh toán; Cashier có thể phát hành/in bill, ghi nhận thanh
toán và đóng bill. Các quyền nhạy cảm phải do BE kiểm tra từ access token, không
tin role hoặc trạng thái do Mobile gửi lên.

### Mẫu lỗi chung

```json
{
  "error": {
    "code": "PRODUCT_UNAVAILABLE",
    "message": "Một hoặc nhiều món đã tạm hết.",
    "requestId": "api-request-id",
    "fieldErrors": [
      {
        "field": "items[0].productId",
        "message": "Món hiện không khả dụng."
      }
    ]
  }
}
```

Các mã lỗi Mobile cần xử lý trước:

```text
INVALID_CREDENTIALS
SHIFT_NOT_ACTIVE
TOKEN_EXPIRED
FORBIDDEN
TABLE_NOT_FOUND
TABLE_IS_CLEANING
TABLE_CAPACITY_EXCEEDED
TABLE_VERSION_CONFLICT
PRODUCT_UNAVAILABLE
INVALID_PRODUCT_OPTION
ORDER_SUBMISSION_FAILED
SUPPORT_REQUEST_ALREADY_ACCEPTED
BILL_ALREADY_ISSUED
BILL_NOT_PAID
PAYMENT_ALREADY_RECORDED
PAYMENT_PROCESSING
UNPAID_BILL_REMAINS
PRINTER_UNAVAILABLE
```

## 3. P1 — Chi nhánh và đăng nhập

### `GET /api/v1/branches`

```json
{
  "data": [
    {
      "id": "branch_q1",
      "code": "NH-Q1",
      "name": "Nguyễn Huệ",
      "displayName": "AICOS Coffee · Chi nhánh Q.1",
      "active": true
    }
  ]
}
```

### `POST /api/v1/auth/login`

Request:

```json
{
  "branchId": "branch_q1",
  "account": "NV1024",
  "password": "123456",
  "rememberShift": true,
  "deviceId": "android-device-id"
}
```

Response:

```json
{
  "data": {
    "accessToken": "jwt-access-token",
    "refreshToken": "jwt-refresh-token",
    "expiresIn": 3600,
    "staff": {
      "id": "staff_1024",
      "code": "NV1024",
      "name": "Thùy Linh",
      "role": "CASHIER",
      "avatarUrl": null
    },
    "branch": {
      "id": "branch_q1",
      "name": "Nguyễn Huệ",
      "displayName": "AICOS Coffee · Chi nhánh Q.1"
    },
    "shift": {
      "id": "shift_pm",
      "name": "Ca Chiều",
      "startedAt": "2026-10-14T14:00:00+07:00",
      "endsAt": "2026-10-14T22:00:00+07:00",
      "status": "ACTIVE"
    },
    "permissions": [
      "TABLE_VIEW",
      "TABLE_CLEANING_COMPLETE",
      "ORDER_VIEW",
      "ORDER_CREATE",
      "BILL_VIEW",
      "BILL_ISSUE",
      "BILL_PRINT",
      "PAYMENT_VIEW",
      "PAYMENT_CONFIRM",
      "BILL_CLOSE"
    ]
  }
}
```

API bổ trợ cần có: `POST /api/v1/auth/refresh`, `POST /api/v1/auth/logout` và
`GET /api/v1/auth/me`. Response `/auth/me` cần trả cùng cấu trúc `staff`,
`branch`, `shift` và `permissions` để phục hồi màn Cá nhân mà không suy quyền từ
role ở phía Mobile.

## 4. P1 — Sơ đồ bàn và Chi tiết bàn

### `GET /api/v1/tables`

Query hỗ trợ: `branchId`, `area`, `status`, `search`. Response danh sách chỉ cần
dữ liệu tóm tắt để không tải toàn bộ món của mọi bàn.

```json
{
  "data": {
    "summary": {
      "total": 30,
      "vacant": 14,
      "occupied": 13,
      "cleaning": 3
    },
    "tables": [
      {
        "id": "table_s02",
        "code": "S02",
        "area": "GROUND_FLOOR",
        "status": "OCCUPIED",
        "seatCount": 4,
        "guestCount": 3,
        "startedAt": "2026-10-14T14:15:00+07:00",
        "servedBy": {
          "id": "staff_1024",
          "name": "Thùy Linh"
        },
        "activeSessionId": "session_s02_20261014",
        "orderCount": 2,
        "totalAmount": 165000,
        "unpaidAmount": 55000,
        "description": "Gọi lượt 2 · Còn 55.000đ",
        "version": 8
      }
    ]
  }
}
```

### `GET /api/v1/tables/{tableId}`

Response chi tiết phải có phiên phục vụ, các lượt gọi món, danh sách món và ba
trạng thái độc lập:

```json
{
  "data": {
    "id": "table_s02",
    "code": "S02",
    "area": "GROUND_FLOOR",
    "status": "OCCUPIED",
    "seatCount": 4,
    "guestCount": 3,
    "startedAt": "2026-10-14T14:15:00+07:00",
    "servedBy": {
      "id": "staff_1024",
      "name": "Thùy Linh"
    },
    "activeSessionId": "session_s02_20261014",
    "orders": [
      {
        "id": "order_881",
        "code": "BK-881",
        "roundNumber": 1,
        "orderedAt": "2026-10-14T14:15:00+07:00",
        "itemCount": 2,
        "amount": 110000,
        "barStatus": "COMPLETED",
        "bill": {
          "id": "bill_881",
          "code": "BL-881",
          "amount": 110000,
          "printStatus": "SUCCEEDED",
          "paymentStatus": "PAID"
        },
        "items": [
          {
            "id": "item_881_1",
            "productId": "p1",
            "name": "Cà phê Phin Sữa Kem",
            "quantity": 1,
            "unitPrice": 60000,
            "totalPrice": 60000,
            "size": "L",
            "sugar": "FIFTY_PERCENT",
            "ice": "LESS",
            "toppings": [],
            "note": "Kem béo để riêng",
            "barStatus": "COMPLETED",
            "servingStatus": "SERVED"
          }
        ]
      }
    ],
    "totals": {
      "totalAmount": 165000,
      "paidAmount": 110000,
      "unpaidAmount": 55000
    },
    "version": 8
  }
}
```

Khi chưa phát hành bill, vẫn trả trạng thái rõ ràng thay vì để Mobile tự suy
luận:

```json
{
  "id": null,
  "code": null,
  "amount": 55000,
  "printStatus": "NOT_ISSUED",
  "paymentStatus": "UNPAID"
}
```

## 5. P1 — Menu, size và topping

### `GET /api/v1/menu?branchId={branchId}`

```json
{
  "data": {
    "version": "menu-2026-10-14-01",
    "categories": [
      {
        "id": "coffee",
        "name": "Cà phê",
        "displayOrder": 1
      }
    ],
    "products": [
      {
        "id": "p1",
        "name": "Phin Sữa Đá Đậm Vị",
        "categoryId": "coffee",
        "basePrice": 35000,
        "description": "Cà phê phin truyền thống",
        "imageUrl": null,
        "available": true,
        "supportsSugar": true,
        "supportsIce": true,
        "sizes": [
          {
            "id": "size_m",
            "name": "M",
            "extraPrice": 6000
          }
        ],
        "allowedToppingIds": ["thachcf", "whip"],
        "suggestedToppingIds": ["thachcf"]
      }
    ],
    "toppings": [
      {
        "id": "thachcf",
        "name": "Thạch cà phê phin",
        "price": 8000,
        "available": true,
        "maxQuantity": 5
      }
    ],
    "sugarOptions": [
      {"code": "ZERO", "label": "0%"},
      {"code": "FIFTY_PERCENT", "label": "50%"},
      {"code": "ONE_HUNDRED_PERCENT", "label": "100%"}
    ],
    "iceOptions": [
      {"code": "NO_ICE", "label": "Không đá"},
      {"code": "LESS", "label": "Ít đá"},
      {"code": "NORMAL", "label": "Bình thường"}
    ]
  }
}
```

## 6. P2 — Tạo đơn / Gọi thêm món

### `POST /api/v1/tables/{tableId}/orders`

Request:

```json
{
  "requestId": "550e8400-e29b-41d4-a716-446655440000",
  "guestCount": 2,
  "expectedTableVersion": 8,
  "items": [
    {
      "productId": "p1",
      "sizeId": "size_m",
      "sugar": "FIFTY_PERCENT",
      "ice": "LESS",
      "quantity": 1,
      "note": "Kem để riêng",
      "toppings": [
        {
          "toppingId": "thachcf",
          "quantity": 1
        }
      ]
    }
  ]
}
```

Response `201 Created`:

```json
{
  "data": {
    "order": {
      "id": "order_901",
      "code": "BK-901",
      "roundNumber": 1,
      "tableId": "table_s06",
      "tableCode": "S06",
      "orderedAt": "2026-10-14T16:50:00+07:00",
      "barStatus": "WAITING",
      "itemCount": 1,
      "amount": 49000,
      "billPrintStatus": "NOT_ISSUED",
      "paymentStatus": "UNPAID"
    },
    "table": {
      "id": "table_s06",
      "code": "S06",
      "status": "OCCUPIED",
      "guestCount": 2,
      "startedAt": "2026-10-14T16:50:00+07:00",
      "activeSessionId": "session_s06_20261014",
      "version": 9
    }
  }
}
```

BE phải kiểm tra bàn tồn tại, bàn không chờ dọn, số khách không vượt sức chứa,
món còn bán, size/topping thuộc món, mỗi topping tối đa 5 và tự tính lại giá.
Việc tạo order và cập nhật phiên bàn phải nằm trong cùng transaction. Gửi lại
cùng `requestId` phải trả kết quả cũ, không tạo order thứ hai.

### `POST /api/v1/tables/{tableId}/cleaning/complete`

```json
{
  "data": {
    "id": "table_s04",
    "code": "S04",
    "status": "VACANT",
    "guestCount": 0,
    "activeSessionId": null,
    "description": "Bàn sạch sẵn sàng",
    "updatedAt": "2026-10-14T16:42:00+07:00"
  }
}
```

BE phải từ chối nếu bàn vẫn còn phiên khách hoạt động.

## 7. P3 — Home Dashboard

### `GET /api/v1/staff/dashboard`

```json
{
  "data": {
    "serverTime": "2026-10-14T16:40:00+07:00",
    "unreadNotificationCount": 3,
    "readyOrders": [],
    "qrOrders": [
      {
        "id": "qr_order_092",
        "orderCode": "QR-092",
        "tableCode": "S07",
        "source": "CUSTOMER_QR",
        "status": "PENDING_REVIEW",
        "itemCount": 3,
        "totalAmount": 133000,
        "createdAt": "2026-10-14T16:38:00+07:00"
      }
    ],
    "supportRequests": [
      {
        "id": "support_001",
        "tableCode": "S03",
        "type": "SERVICE",
        "title": "Khách gọi phục vụ",
        "description": "Yêu cầu thêm nước lọc & khăn lạnh",
        "status": "PENDING",
        "createdAt": "2026-10-14T16:38:00+07:00"
      }
    ],
    "barOrders": [
      {
        "orderId": "order_887",
        "orderCode": "BK-887",
        "tableCode": "S03",
        "itemCount": 2,
        "barStatus": "WAITING",
        "orderedAt": "2026-10-14T16:36:00+07:00"
      }
    ],
    "metrics": {
      "completedItemCount": 3,
      "completedOrderCount": 2,
      "pendingSupportCount": 2,
      "newGuestTableCount": 1,
      "occupiedTableCount": 13,
      "totalTableCount": 30
    }
  }
}
```

### `POST /api/v1/support-requests/{requestId}/accept`

```json
{
  "data": {
    "id": "support_001",
    "status": "ACCEPTED",
    "acceptedBy": {
      "id": "staff_1024",
      "name": "Thùy Linh"
    },
    "acceptedAt": "2026-10-14T16:40:00+07:00"
  }
}
```

### `POST /api/v1/qr-orders/{orderId}/accept`

Xác nhận nhân viên đã kiểm tra order do khách gửi từ QR. API này không được tự
đánh dấu Bar hoàn tất, không phát hành bill và không xác nhận thanh toán.

```json
{
  "data": {
    "id": "qr_order_092",
    "status": "ACCEPTED",
    "acceptedBy": {
      "id": "staff_1024",
      "name": "Thùy Linh"
    },
    "acceptedAt": "2026-10-14T16:40:00+07:00"
  }
}
```

### Serving task tại bàn

```text
GET  /api/v1/serving-tasks?status=READY|SERVING|SERVED
POST /api/v1/serving-tasks/{taskId}/claim
POST /api/v1/serving-tasks/{taskId}/release
POST /api/v1/serving-tasks/{taskId}/complete
```

Mỗi mutation nhận `expectedVersion` và `Idempotency-Key`. `claim` phải atomic;
nếu nhân viên khác đã nhận, trả `409 SERVING_TASK_ALREADY_CLAIMED` cùng assignee
và version mới nhất. `release`/`complete` chỉ hợp lệ với đúng assignee hoặc tài
khoản quản lý có quyền override.

```json
{
  "data": {
    "id": "serving_item_887_1",
    "tableCode": "S03",
    "orderCode": "BK-887",
    "orderedBy": {
      "id": "staff_2048",
      "name": "Minh Anh"
    },
    "orderedAt": "2026-10-21T14:15:00+07:00",
    "sentToBarAt": "2026-10-21T14:16:00+07:00",
    "barCompletedAt": "2026-10-21T14:24:00+07:00",
    "item": {
      "id": "item_887_1",
      "name": "Phin Sữa Đá",
      "quantity": 2,
      "status": "SERVING"
    },
    "assignee": {
      "id": "staff_2048",
      "name": "Minh Anh"
    },
    "claimedAt": "2026-10-21T14:25:00+07:00",
    "servedAt": null,
    "bill": {
      "code": "BL-887",
      "printStatus": "NOT_ISSUED",
      "paymentStatus": "UNPAID"
    },
    "version": 4
  }
}
```

## 8. P3 — Danh sách đơn mang về

`TAKEAWAY` trong AICOS là khách mua mang về và nhận đồ tại quầy. Phạm vi hiện tại
không có giao hàng: BE không cần địa chỉ nhận, phí giao hàng, tài xế/shipper hoặc
trạng thái vận chuyển.

### `POST /api/v1/orders/takeaway`

Request phải có `Idempotency-Key`. Mobile không gửi địa chỉ giao hàng:

```json
{
  "branchId": "branch_q1",
  "fulfillmentType": "TAKEAWAY_COUNTER_PICKUP",
  "customerName": "Anh Nam",
  "items": [
    {
      "productId": "p1",
      "sizeId": "size_m",
      "quantity": 1,
      "sugar": "FIFTY_PERCENT",
      "ice": "LESS",
      "note": "Ít ngọt",
      "toppings": []
    }
  ]
}
```

Backend tự tính giá và sinh mã nhận tại quầy:

```json
{
  "data": {
    "id": "order_takeaway_904",
    "code": "MV-904",
    "pickupCode": "A15",
    "customerName": "Anh Nam",
    "fulfillmentType": "TAKEAWAY_COUNTER_PICKUP",
    "barStatus": "WAITING",
    "paymentStatus": "UNPAID",
    "totalAmount": 35000,
    "orderedAt": "2026-10-22T17:15:00+07:00"
  }
}
```

Không nhận các field `deliveryAddress`, `deliveryFee`, `driverId` hoặc trạng thái
giao hàng trong phạm vi ứng dụng hiện tại.

### `GET /api/v1/orders/takeaway`

Query hỗ trợ: `branchId`, `status`, `search`. `search` tìm theo mã order, mã
nhận hoặc tên khách.

```json
{
  "data": [
    {
      "id": "order_901",
      "code": "MV-901",
      "customerName": "Anh Minh",
      "pickupCode": "A12",
      "orderedAt": "2026-10-15T15:05:00+07:00",
      "barStatus": "WAITING",
      "itemCount": 2,
      "items": [
        {
          "name": "Phin Sữa Đá",
          "quantity": 1
        },
        {
          "name": "Croissant Bơ Tỏi",
          "quantity": 1
        }
      ],
      "totalAmount": 67000
    }
  ]
}
```

Đơn mang về không có `tableId`, `seatCount`, `guestCount` hoặc trạng thái dọn
bàn. Trạng thái hiển thị hiện tại lấy từ `barStatus`: `WAITING`, `PREPARING`,
`COMPLETED`.

## 9. P3 — Thao tác Chi tiết bàn và order

Các endpoint Mobile cần sau khi UI menu được nối Backend:

```text
POST   /api/v1/tables/{tableId}/transfer-requests
POST   /api/v1/tables/{tableId}/merge-requests
POST   /api/v1/bills/{billId}/split-requests
POST   /api/v1/bills/{billId}/adjustment-requests
POST   /api/v1/orders/{orderId}/bills
POST   /api/v1/bills/{billId}/print-jobs
POST   /api/v1/bills/{billId}/payments
POST   /api/v1/bills/{billId}/close
POST   /api/v1/table-sessions/{sessionId}/end-requests
GET    /api/v1/orders/{orderId}
PATCH  /api/v1/orders/{orderId}/items/{itemId}
DELETE /api/v1/orders/{orderId}/items/{itemId}
DELETE /api/v1/orders/{orderId}
POST   /api/v1/orders/{orderId}/change-requests
```

`PATCH`/`DELETE` trực tiếp chỉ được dùng khi order chưa gửi Bar. Sau khi đã gửi,
Mobile gọi `change-requests` với một trong các loại:

```text
MODIFY_ITEM
CANCEL_ITEM
CANCEL_ORDER
```

Request mẫu:

```json
{
  "type": "CANCEL_ITEM",
  "itemId": "item_885_1",
  "reason": "Khách đổi món",
  "expectedOrderVersion": 3
}
```

Response chỉ xác nhận yêu cầu đang chờ, không trả trạng thái đã duyệt:

```json
{
  "data": {
    "requestId": "change_request_001",
    "orderId": "order_885",
    "type": "CANCEL_ITEM",
    "status": "PENDING_APPROVAL",
    "requiredApprover": "BAR_OR_MANAGER",
    "createdAt": "2026-10-15T16:10:00+07:00"
  }
}
```

BE phải khóa sửa/hủy trực tiếp khi order đã gửi Bar, đang pha, hoàn thành hoặc đã
thanh toán. Thu ngân được ghi nhận thanh toán và đóng bill khi có quyền tương ứng,
nhưng không được tự duyệt yêu cầu sửa/hủy cần Bar hoặc quản lý xác nhận.

### Luồng bill và thanh toán dành cho Thu ngân

Các lệnh ghi phải nhận header `Idempotency-Key`. Mobile không gửi tổng tiền làm
nguồn sự thật; BE lấy số tiền từ bill hiện hành và trả lại trạng thái đã lưu.

Phát hành bill từ một lượt order chưa có bill:

```json
POST /api/v1/orders/{orderId}/bills
{
  "expectedOrderVersion": 3,
  "printAfterIssue": true
}
```

```json
{
  "data": {
    "id": "bill_885",
    "code": "BL-885",
    "amount": 55000,
    "printStatus": "PRINTING",
    "paymentStatus": "UNPAID",
    "version": 1
  }
}
```

In hoặc in lại bill:

```json
POST /api/v1/bills/{billId}/print-jobs
{
  "printerId": "printer_cashier_01",
  "copyReason": "CUSTOMER_REQUEST"
}
```

Response ban đầu chỉ nên trả `QUEUED`/`PRINTING`; không trả `SUCCEEDED` trước khi
nhận kết quả thực tế từ dịch vụ in.

Ghi nhận thanh toán:

```json
POST /api/v1/bills/{billId}/payments
{
  "method": "CASH",
  "receivedAmount": 100000,
  "referenceCode": null,
  "expectedBillVersion": 1
}
```

```json
{
  "data": {
    "paymentId": "payment_885_01",
    "billId": "bill_885",
    "amount": 55000,
    "method": "CASH",
    "receivedAmount": 100000,
    "changeAmount": 45000,
    "status": "PENDING_PROCESSING",
    "createdBy": "staff_1024",
    "createdAt": "2026-10-15T16:20:00+07:00"
  }
}
```

Với QR/thẻ, chỉ chuyển `PaymentStatus` sang `PAID` sau callback/xác nhận thật từ
cổng thanh toán. Với tiền mặt, BE kiểm tra quyền `PAYMENT_CONFIRM` và lưu audit log.

Đóng bill chỉ hợp lệ khi `PaymentStatus = PAID`; kết thúc phiên bàn chỉ hợp lệ khi
mọi bill đã `PAID` hoặc `CLOSED`. Nếu còn nợ, trả lỗi `UNPAID_BILL_REMAINS`.

## 10. P3 — Trung tâm Thông báo

```text
GET  /api/v1/staff/notifications?status=ALL|UNREAD&priority=ALL|URGENT&cursor=...
POST /api/v1/staff/notifications/{notificationId}/read
POST /api/v1/staff/notifications/read-all
```

```json
{
  "data": {
    "items": [
      {
        "id": "notification_001",
        "type": "PAYMENT_REQUEST",
        "priority": "URGENT",
        "title": "Bàn S02 yêu cầu thanh toán",
        "message": "Lượt BK-885 đang chờ Thu ngân xử lý.",
        "isRead": false,
        "createdAt": "2026-10-22T09:20:00+07:00",
        "target": {
          "type": "TABLE_DETAIL",
          "tableCode": "S02",
          "orderId": "order_885"
        }
      }
    ],
    "unreadCount": 3,
    "nextCursor": null
  }
}
```

Deep-link phải dùng mã loại và ID riêng, không gửi route Flutter từ Backend.

## 11. P4 — Realtime, có thể làm sau

Khi REST API ổn định, BE có thể cung cấp WebSocket hoặc SSE cho các event:

```text
TABLE_UPDATED
ORDER_CREATED
ORDER_BAR_STATUS_CHANGED
ORDER_ITEM_STATUS_CHANGED
SERVING_TASK_CLAIMED
SERVING_TASK_RELEASED
SERVING_TASK_COMPLETED
BILL_PRINT_STATUS_CHANGED
PAYMENT_STATUS_CHANGED
SUPPORT_REQUEST_CREATED
SUPPORT_REQUEST_UPDATED
```

Nếu chưa có realtime, Mobile có thể polling Dashboard và Sơ đồ bàn mỗi 10–15
giây trong giai đoạn đầu.

## 12. P3 — Chuyển/Ghép bàn, Tách/Điều chỉnh bill

Các lệnh phải kiểm tra `expectedSessionVersion`, quyền `TABLE_OPERATIONS` và
`Idempotency-Key`. Backend thực hiện transaction và trả lại trạng thái hai bàn.

```text
POST /api/v1/table-sessions/{sessionId}/move
POST /api/v1/table-sessions/{sessionId}/merge
POST /api/v1/bills/{billId}/split-drafts
POST /api/v1/bills/{billId}/adjustment-requests
GET  /api/v1/tables/{tableId}/operation-history?cursor=...
```

Chuyển/Ghép bàn:

```json
{
  "targetTableId": "table_s08",
  "expectedSessionVersion": 7,
  "reason": "Khách yêu cầu đổi vị trí"
}
```

```json
{
  "data": {
    "operationId": "table_op_901",
    "type": "MOVE",
    "status": "COMPLETED",
    "sourceTable": { "code": "S02", "status": "CLEANING" },
    "targetTable": { "code": "S08", "status": "OCCUPIED" },
    "performedBy": { "id": "staff_1024", "name": "Thùy Linh" },
    "performedAt": "2026-10-22T16:30:00+07:00"
  }
}
```

Tách bill phải gửi ID dòng order và số lượng; Backend tự lấy đơn giá/tính tổng:

```json
{
  "expectedBillVersion": 4,
  "lines": [
    { "orderItemId": "order_item_885_01", "quantity": 1 }
  ]
}
```

```json
{
  "data": {
    "draftId": "split_draft_01",
    "status": "DRAFT",
    "sourceBillId": "bill_885",
    "newBillAmount": 55000,
    "remainingAmount": 55000,
    "version": 1
  }
}
```

Điều chỉnh bill luôn tạo yêu cầu chờ duyệt, không trả bill đã đổi ngay:

```json
{
  "amount": -5000,
  "reason": "Khuyến mãi tại quầy",
  "expectedBillVersion": 4
}
```

Response trả `status: PENDING_APPROVAL`, người tạo và thời gian. Chỉ event duyệt
thật từ Backend mới làm thay đổi bill. Các lỗi tối thiểu: `TABLE_NOT_AVAILABLE`,
`INSUFFICIENT_SEATS`, `SESSION_VERSION_CONFLICT`, `BILL_ALREADY_PAID`,
`INVALID_SPLIT_QUANTITY` và `APPROVAL_REQUIRED`.

## 13. Chưa cần làm cho UI hiện tại

- API trang Danh sách đơn riêng.
- Trang Cá nhân và chỉnh sửa hồ sơ.
- Hoàn tiền toàn phần/một phần.
- Hủy giao dịch thẻ/QR đã quyết toán.
- Đối soát và chốt két cuối ca hoàn chỉnh.

Phát hành/in bill, xác nhận thanh toán và đóng bill là nghiệp vụ bắt buộc của
AICOS Staff với role `CASHIER` và thuộc nhóm API P3 nêu trên.
