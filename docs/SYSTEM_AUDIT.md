# Audit hệ thống AICOS Staff Mobile

Ngày audit: 2026-10-22.

## Phạm vi đã kiểm tra

- Flutter repository: `AICOS-Mobile`.
- Backend repository riêng: `AICOS-BE`.
- Schema tham chiếu: `D:\ki9\sep490\db\Database.sql`.
- Tài liệu hiện có trong hai repository.

Không có file Backend hoặc Database nào được chỉnh sửa trong lần audit này.

## Kết luận

| Thành phần | Hiện trạng xác minh | Mức độ |
| --- | --- | --- |
| Mobile UI | Có Login, Home, Bàn, Chi tiết bàn, Tạo đơn, Mang về, Theo dõi/phục vụ món, Bill/Payment, Thông báo và Cá nhân | Mock Only |
| Mobile data | `ChangeNotifier` và repository demo dùng chung trong process | Mock Only |
| Mobile API layer | Chưa có HTTP client, secure token storage, API data source hoặc SignalR client | Not Implemented |
| Backend | API Gateway, 10 service .NET, 1 AI service, JWT infrastructure, PostgreSQL/Redis và health check | Partially Implemented |
| Backend nghiệp vụ | Identity login/JWT theo branch đã có code, test và migration source; service khác còn skeleton | Partially Implemented |
| Database | Có 35 bảng runtime trong `public`; chưa ánh xạ sang đầy đủ migration/service-owned schema | Requires Clarification |

## Kiến trúc Mobile hiện tại

- Flutter/Dart 3.11, Material 3; Be Vietnam Pro và Space Grotesk.
- Router tập trung và auth guard theo mock session cho năm tab chính;
  `MaterialPageRoute` cho flow chi tiết.
- State dùng `StatefulWidget`, `ChangeNotifier`, callback; không có package state-management ngoài SDK.
- Repository theo domain và `DemoStaffOperationsRepository` làm facade đọc cho Dashboard/Sơ đồ bàn/Đơn hàng.
- Chưa có API client, DTO mapping, cache bền hoặc phục hồi token Backend.

Kiến trúc này phù hợp demo UI. Khi Backend sẵn sàng, cần giữ interface/use case và thay data source demo bằng API data source, không gọi API trực tiếp trong widget.

## Kiến trúc Backend thực tế

Backend là microservices monorepo:

- YARP API Gateway route `/api/v1/{service}`.
- 10 ASP.NET Core Minimal API service và 1 FastAPI AI service.
- Mỗi .NET service có `AicosDbContext` và PostgreSQL schema riêng.
- REST cho giao tiếp đồng bộ; Redis Pub/Sub cho integration event.
- JWT được kiểm tra ở Gateway; từng service quyết định authorization.
- Identity đã có entity và Login API; migration chưa apply. Các service nghiệp
  vụ còn lại chưa có entity, migration hoặc Staff endpoint.

Redis Pub/Sub là at-most-once, nên chưa thể coi payment/order event là giao nhận bảo đảm. Outbox, idempotent consumer và broker bền vững chưa được triển khai.

## Service boundary liên quan Mobile

| Nghiệp vụ | Service sở hữu mục tiêu | Hiện trạng |
| --- | --- | --- |
| Đăng nhập, quyền, chi nhánh | Identity & Organization | Login API đã code/test; DB chưa migrate |
| Menu, variant, option, availability | Menu & Catalog | Skeleton |
| Bàn, khu vực, phiên bàn | Table & Reservation | Skeleton |
| Order và order item | Ordering | Skeleton |
| Hàng đợi Bar, pha chế/phục vụ | Kitchen Operations | Skeleton |
| Bill, payment, refund | Payments | Skeleton |
| Thông báo vận hành | Chưa có boundary được xác nhận | Requires Clarification |

Flutter chỉ phối hợp UI và gửi command/query. Backend phải quyết định giá, quyền, state transition, idempotency, concurrency và transaction cuối cùng.

## Workflow mục tiêu

```text
Login -> Table session -> Order -> Preparation -> Serving
      -> Bill/Print -> Payment -> Close session -> Cleaning
```

Flow đã có UI/mock ở nhiều mức nhưng chưa có bước nào được xác nhận Backend Connected.

## Rủi ro và điểm chưa khớp

1. `Database.sql` là schema logic dùng chung, còn Backend áp dụng service-owned schema; chưa có mapping/migration giữa hai mô hình.
2. Status trong SQL là `varchar`, chưa có check constraint hoặc enum contract thống nhất.
3. SQL chưa có version/concurrency token và idempotency record cho order/payment.
4. Chưa có bảng serving task/assignee để giải quyết hai nhân viên nhận cùng món.
5. `orders` chưa có `created_by`; audit người tạo chưa đủ.
6. Mobile chưa có token storage, refresh token, 401 recovery hoặc branch guard.
7. Mock in-memory mất trạng thái khi đóng app và không đồng bộ nhiều thiết bị.
8. Không tích hợp API cho đến khi endpoint/DTO thật xuất hiện trong Backend.

## Ưu tiên tiếp theo

1. Backend hoàn thiện Identity login/refresh/me và quyền theo branch.
2. Backend hoàn thiện Table/Menu read APIs để Mobile tích hợp read-only trước.
3. Backend hoàn thiện tạo order với idempotency và optimistic concurrency.
4. Mobile thêm API client, environment config và secure token storage sau khi contract thật ổn định.
5. Sau REST, thêm realtime/polling cho Kitchen, Table, Payment và Notification.

Chi tiết tại [BACKEND_API_GAP.md](BACKEND_API_GAP.md) và [DATABASE_ANALYSIS.md](DATABASE_ANALYSIS.md).
