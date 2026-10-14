# Yêu cầu API Backend cho UI hiện có

Tài liệu này chỉ mô tả API cần cho các màn Flutter đã triển khai: Đăng nhập,
Home Dashboard, Sơ đồ bàn, Chi tiết bàn và Tạo đơn / Gọi thêm món. Các màn Đơn
hàng, Thông báo, Cá nhân, Đổi/Gộp bàn và nghiệp vụ thu ngân chưa nằm trong phạm
vi tích hợp hiện tại.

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
| P4 | Realtime Bar, bill, thanh toán | Làm sau REST API | Các API P1–P3 |

BE nên bàn giao theo từng lát dọc để Mobile tích hợp sớm:

1. Đăng nhập thật và lấy thông tin ca.
2. Thay mock Sơ đồ bàn và Chi tiết bàn.
3. Thay mock Menu.
4. Gửi order thật và cập nhật lại bàn.
5. Thay mock Home Dashboard.
6. Bổ sung realtime hoặc polling.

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
BillPrintStatus: NOT_ISSUED | PRINTING | SUCCEEDED | FAILED
PaymentStatus: UNPAID | AWAITING_CONFIRMATION | PAID | CLOSED
```

Ba trạng thái Bar, in bill và thanh toán phải độc lập. Bar hoàn thành không đồng
nghĩa bill đã in hoặc khách đã thanh toán. Role `WAITER` chỉ có
`PAYMENT_VIEW`, không có `PAYMENT_CONFIRM` hoặc `PAYMENT_CLOSE`.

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
      "role": "WAITER",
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
      "PAYMENT_VIEW"
    ]
  }
}
```

API bổ trợ cần có: `POST /api/v1/auth/refresh`, `POST /api/v1/auth/logout` và
`GET /api/v1/auth/me`.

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

## 8. P4 — Realtime, có thể làm sau

Khi REST API ổn định, BE có thể cung cấp WebSocket hoặc SSE cho các event:

```text
TABLE_UPDATED
ORDER_CREATED
ORDER_BAR_STATUS_CHANGED
ORDER_ITEM_STATUS_CHANGED
BILL_PRINT_STATUS_CHANGED
PAYMENT_STATUS_CHANGED
SUPPORT_REQUEST_CREATED
SUPPORT_REQUEST_UPDATED
```

Nếu chưa có realtime, Mobile có thể polling Dashboard và Sơ đồ bàn mỗi 10–15
giây trong giai đoạn đầu.

## 9. Chưa cần làm cho UI hiện tại

- API trang Danh sách đơn riêng.
- Trung tâm Thông báo đầy đủ.
- Trang Cá nhân và chỉnh sửa hồ sơ.
- Đổi bàn hoặc gộp bàn.
- API Waiter xác nhận thanh toán hoặc đóng bill.
- API Waiter xác nhận in bill.

Các nghiệp vụ thanh toán và in bill có thể thuộc app/quyền Thu ngân; AICOS Staff
hiện tại chỉ cần đọc trạng thái để hiển thị.
