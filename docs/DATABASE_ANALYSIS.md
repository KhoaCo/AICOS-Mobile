# Phân tích `Database.sql`

Nguồn đọc ngày 2026-10-22: `D:\ki9\sep490\db\Database.sql`.

File có 35 bảng PostgreSQL theo mô hình schema logic dùng chung. Kiểm tra runtime
ngày 2026-10-23 xác nhận `aicos_db` có đủ 35 bảng trong schema `public`; Backend
microservices chưa dùng trực tiếp mô hình ownership này.

## Identity, tenant và nhân sự

| Bảng | Primary key | Quan hệ/chức năng chính |
| --- | --- | --- |
| `tenants` | `id` | Gốc tenant; `code` unique, `status` |
| `branches` | `id` | `tenant_id -> tenants`; unique tenant/code |
| `users` | `id` | Tài khoản; `email` unique |
| `roles` | `id` | Vai trò; `code` unique |
| `tenant_users` | `id` | Liên kết tenant, user, role |
| `staff_assignments` | `id` | Liên kết branch và tenant user |
| `shifts` | `id` | Ca theo branch |
| `shift_attendances` | `id` | Nhân sự theo ca |
| `cash_closings` | `id` | Chốt tiền theo ca |

Mobile không triển khai chấm công/lịch làm/chốt két trong phạm vi hiện tại. Login cần user, tenant user, staff assignment, branch và role/permission; schema chưa có refresh token/device session hoặc permission table.

## Bàn và phiên bàn

| Bảng | Primary key | Quan hệ/chức năng chính |
| --- | --- | --- |
| `table_areas` | `id` | Khu vực theo branch |
| `cafe_tables` | `id` | Bàn theo area; unique area/table number và QR token |
| `table_sessions` | `id` | Phiên theo branch, opened/closed time |
| `table_session_tables` | `id` | Liên kết session/table với joined/left time |

Một phiên có thể gắn nhiều bàn, tạo nền tảng cho ghép/chuyển bàn. Chưa có constraint bảo đảm một bàn chỉ thuộc một phiên đang mở; thiếu guest count, served-by, version và operation audit.

## Menu và khả dụng

| Bảng | Primary key | Quan hệ/chức năng chính |
| --- | --- | --- |
| `categories` | `id` | Danh mục theo tenant |
| `products` | `id` | Sản phẩm theo tenant/category |
| `product_variants` | `id` | Size/giá; unique product/size |
| `product_option_groups` | `id` | Nhóm option với min/max select |
| `product_options` | `id` | Topping/option và extra price |
| `branch_products` | `id` | Availability theo branch/product |

Schema hỗ trợ size và topping. Chưa có version menu/giá, max quantity option hoặc availability ở cấp variant/option.

## Ordering và fulfillment

| Bảng | Primary key | Quan hệ/chức năng chính |
| --- | --- | --- |
| `orders` | `id` | Branch, optional session/customer; DINE_IN/TAKEAWAY |
| `order_items` | `id` | Order + variant; snapshot tên/giá/status |
| `order_item_options` | `id` | Snapshot option của item |
| `order_item_events` | `id` | Audit event/status theo món và actor |

`orders.session_id` cho phép nhiều lượt order trong một phiên. `order_item_events` hỗ trợ lịch sử pha chế/giao món, nhưng thiếu version, assignee, claimed/served timestamps và idempotency key. `orders` chưa có `created_by`, nguồn QR/staff hoặc pickup code cho đơn mang về.

## Bill, payment và refund

| Bảng | Primary key | Quan hệ/chức năng chính |
| --- | --- | --- |
| `bills` | `id` | Optional session/order; code, status, total |
| `bill_items` | `id` | Bill + order item; quantity/amount |
| `payments` | `id` | Bill; method/status/amount/transaction ref |
| `refunds` | `id` | Payment; amount/reason/status |

`bill_items` tạo nền cho tách bill, nhưng quy tắc giữa `bills.session_id` và `bills.order_id` chưa rõ. Thiếu print job/status, received/change amount, provider callback, bill version, adjustment/approval và audit actor.

## Ngoài workflow Staff P0

`loyalty_accounts`, `loyalty_transactions`, `rewards`, `reward_redemptions`, `feedbacks` và `feedback_analyses` phù hợp Customer Engagement/AI hơn và chưa nằm trong Mobile hiện tại.

## Khả năng nghiệp vụ

| Tình huống | Đánh giá |
| --- | --- |
| Nhiều order/gọi thêm món | Có nền tảng; thiếu concurrency/idempotency |
| Chuyển/ghép bàn | Có nền tảng; thiếu rule và audit operation |
| Tách bill | Có nền tảng qua `bill_items`; contract chưa rõ |
| Sửa/hủy món | Có event log; thiếu change-request/approval model |
| Giao món | Thiếu serving task/claim/assignee |
| Thanh toán | Có bảng; thiếu callback/idempotency/audit/version |
| Đóng phiên | Có status/time; thiếu constraint và business rule |
| Nhiều nhân viên đồng thời | Thiếu optimistic concurrency token/lock contract |

## Tương thích microservices

SQL dùng foreign key chéo toàn bộ domain trong một schema logic. Backend quy định mỗi service chỉ truy cập schema riêng và không join chéo service. Hai mô hình chưa tương thích trực tiếp; Backend team cần chốt ownership, thay FK chéo service bằng ID reference/event projection phù hợp và tạo migration thật. Mobile không sửa schema này.

## Audit PostgreSQL runtime ngày 2026-10-23

Audit được chạy bằng transaction/read query, không thay đổi cấu trúc hoặc dữ liệu.

| Hạng mục | Kết quả |
| --- | --- |
| PostgreSQL | 18.4, database `aicos_db` |
| Schema nghiệp vụ | Chỉ có `public` |
| Bảng / cột | 35 / 208 |
| Primary key | 35; tất cả bảng đều có PK |
| Foreign key | 50; tất cả đã validate, đều DEFERRABLE INITIALLY IMMEDIATE |
| Unique | 8 unique constraint + 8 unique index nghiệp vụ |
| Check constraint | 0 |
| Index | 51; không có hai index cùng định nghĩa |
| Dữ liệu | Cả 35 bảng đều có 0 bản ghi |
| Duplicate/orphan | Không có vì database đang rỗng |
| Service schema/role | Chưa có schema `identity`, `ordering`, ...; chỉ có login role `postgres` |

Runtime khớp `Database.sql` về danh sách 35 bảng, 208 cột, PK, FK và unique
constraint/index. Chưa phát hiện bảng hoặc cột phát sinh ngoài file SQL.

### Thiếu ràng buộc và index

- Có 41 foreign key chưa có index bắt đầu bằng cột FK. Đây là rủi ro hiệu năng
  khi join, kiểm tra delete/update hoặc lọc theo parent ID.
- Không có check constraint cho status, `order_type`, `payment.method`, số lượng,
  số tiền, capacity, rating hoặc min/max option.
- `users.email` unique có phân biệt hoa/thường; có thể tồn tại hai tài khoản chỉ
  khác casing sau khi có dữ liệu.
- Chưa có optimistic concurrency token, idempotency record hoặc outbox.
- Chưa có constraint bảo đảm một bàn chỉ thuộc một phiên mở và chưa chốt quy tắc
  `bills.session_id`/`bills.order_id`.

Không đề xuất thêm 41 index trực tiếp vào schema `public` khi kiến trúc đích là
schema-per-service. Index cần được tạo trong migration của service sở hữu bảng.

## Đối chiếu migration hiện có

Backend hiện chỉ có `InitialIdentitySchema`; chín service .NET còn lại chưa có
entity/migration nghiệp vụ. Không được apply migration Identity hiện tại trước
khi chỉnh các khác biệt sau:

- Migration tạo lại sáu bảng Identity trong schema `identity`, trong khi sáu bảng
  cùng chức năng đã tồn tại ở `public`.
- Migration dùng `timestamp with time zone` và NOT NULL cho audit timestamps;
  schema `public` dùng `timestamp without time zone` và phần lớn nullable.
- Migration mặc định branch là `ACTIVE`; `Database.sql` mặc định `INACTIVE`.
- EF relationship hiện sinh cascade delete; `Database.sql` dùng NO ACTION. Cascade
  tenant/branch/user có thể xóa dây chuyền nên phải đổi sang Restrict/NoAction.
- Migration có thêm một số index FK cần thiết; đây là điểm tốt nên giữ ở schema
  service-owned.

## Phương án làm sạch an toàn đề xuất

1. Trước mọi thay đổi, tạo `pg_dump` custom-format toàn database và schema-only,
   kiểm tra file backup đọc được.
2. Sửa model/migration Identity theo NoAction, branch mặc định INACTIVE, email
   chuẩn hóa case-insensitive và UTC timestamp.
3. Tạo service schema/role theo `infra/postgres/init`; không hardcode password.
4. Apply migration từng service sau khi build/test và review SQL idempotent.
5. Giữ `public` làm legacy staging trong thời gian chuyển đổi; không để service
   mới ghi song song vào cả `public` và schema riêng.
6. Vì hiện không có dữ liệu, không cần merge bản ghi. Nếu có dữ liệu trước ngày
   cutover, chạy lại duplicate/orphan audit và lập mapping ID/FK trước import.
7. Chỉ archive/drop bảng `public` sau khi tất cả service đã cutover, backup đã
   restore-test và người dùng xác nhận riêng thao tác xóa.

Chưa tạo hoặc apply migration bổ sung trong lần audit này.
