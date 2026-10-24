# Audit migration AICOS Backend với `aicos_db`

Ngày kiểm tra: 2026-10-23.

Phạm vi kiểm tra gồm toàn bộ migration trong `AICOS-BE`, file
`D:\ki9\sep490\db\Database.sql` và metadata trực tiếp của PostgreSQL
`aicos_db`. Tất cả truy vấn database trong lần kiểm tra này là read-only.
Không migration nào được tạo, sửa, xóa hoặc apply; không bảng, cột hay dữ liệu
nào bị thay đổi.

## Kết quả tổng quát

| Hạng mục | Kết quả |
| --- | --- |
| Migration trong Backend | 1 |
| Migration đã apply | 0 |
| Migration pending | 1 |
| Bảng lịch sử EF | Không có `__EFMigrationsHistory` trong bất kỳ schema nào |
| Schema nghiệp vụ hiện có | Chỉ có `public` |
| Bảng / cột | 35 / 208 |
| Primary key | 35 |
| Foreign key | 50, đều validated và DEFERRABLE INITIALLY IMMEDIATE |
| Index | 51, không có định nghĩa index trùng nhau |
| Unique nghiệp vụ | 8 unique constraint và 8 unique index |
| Check constraint | 0 |
| Dữ liệu | 35/35 bảng có 0 bản ghi |

Runtime khớp `Database.sql` về danh sách bảng, cột, PK, FK và unique. Không
phát hiện dữ liệu trùng, orphan hoặc quan hệ cần remap. Có 41 foreign key chưa
có index hỗ trợ bắt đầu bằng cột FK; đây là thiếu sót hiệu năng, không phải cấu
trúc trùng lặp.

## Danh sách migration trước khi xóa hoặc chỉnh sửa

| Migration | Trạng thái | Object liên quan | Phân loại | Quyết định hiện tại |
| --- | --- | --- | --- | --- |
| `20261022161359_InitialIdentitySchema` | Pending | `identity.roles`, `identity.tenants`, `identity.users`, `identity.branches`, `identity.tenant_users`, `identity.staff_assignments` cùng 9 index | Trùng chức năng với 6 bảng cùng tên trong `public`, nhưng không tương đương về schema, kiểu thời gian, nullability, default, FK và index | Giữ nguyên, không apply; chỉ xóa để regenerate sau khi chốt mô hình cutover |

Kết luận bắt buộc trước thao tác xóa:

- Migration bị trùng hoàn toàn: không có.
- Thành phần trùng chức năng: sáu bảng Identity nêu trên cùng PK và các unique
  business key chính.
- Migration cần giữ: `20261022161359_InitialIdentitySchema` cần được giữ làm cơ
  sở model/migration của Identity cho đến khi migration thay thế đã được review.
- Migration có thể xóa an toàn ngay vì dư thừa: không có.
- Migration có thể xóa về mặt dependency để regenerate: migration duy nhất nói
  trên, vì đang pending, không có migration sau phụ thuộc và chưa có lịch sử EF.
  Việc này không được thực hiện trước khi có xác nhận và migration thay thế.

## Đối chiếu chi tiết sáu bảng Identity

Các phần tương đương về ý nghĩa:

- Sáu bảng đều đã có bản tương ứng trong `public`.
- Tên và kiểu của các khóa chính đều là `id uuid`.
- Các business unique chính tương ứng: tenant code, role code, user email,
  branch `(tenant_id, code)`, tenant user `(tenant_id, user_id, role_id)` và
  assignment `(branch_id, tenant_user_id)`.

Các khác biệt khiến migration không được coi là bản sao hoàn toàn:

| Hạng mục | PostgreSQL `public` | Migration `identity` |
| --- | --- | --- |
| Fully-qualified table | `public.<table>` | `identity.<table>` mới |
| Audit timestamp | `timestamp without time zone`, phần lớn nullable | `timestamp with time zone`; `created_at` NOT NULL |
| `branches.status` | nullable, mặc định `INACTIVE` | NOT NULL, mặc định `ACTIVE` |
| `users.status` | nullable | NOT NULL |
| `tenant_users.status` | nullable | NOT NULL |
| `staff_assignments.status` | nullable | NOT NULL |
| Foreign-key delete | NO ACTION | CASCADE |
| Foreign-key deferrability | DEFERRABLE INITIALLY IMMEDIATE | Không deferrable |
| Index FK đơn | Không có trên `tenant_users.role_id`, `tenant_users.user_id`, `staff_assignments.tenant_user_id` | Có |
| Email unique | B-tree phân biệt hoa/thường | B-tree phân biệt hoa/thường |

Riêng `tenants.status` đều NOT NULL và mặc định `ACTIVE`. Vì vậy không được áp
dụng nhận định mặc định `INACTIVE` cho tenant; khác biệt `INACTIVE` chỉ nằm ở
`branches.status`.

## Rủi ro nếu apply migration hiện tại

- Tạo thêm sáu bảng cùng chức năng trong schema mới, dẫn tới hai nguồn dữ liệu
  Identity nếu code cũ vẫn dùng `public`.
- CASCADE có thể xóa dây chuyền branch, tenant user và assignment, khác hành vi
  NO ACTION của schema hiện tại.
- Quy tắc trạng thái branch thay đổi từ mặc định `INACTIVE` sang `ACTIVE`.
- Timestamp có semantics khác nhau giữa dữ liệu legacy và service-owned.
- Email vẫn có thể trùng về nghiệp vụ nếu chỉ khác chữ hoa/thường.

## Phương án xử lý an toàn đề xuất

1. Chốt `identity` là schema service-owned đích và `public` là legacy staging;
   không để hai schema cùng nhận write.
2. Trước mọi thay đổi, tạo backup custom-format và schema-only bằng `pg_dump`,
   sau đó kiểm tra khả năng đọc/restore của backup.
3. Sửa model Identity: dùng `DeleteBehavior.NoAction`, thống nhất default branch,
   chuẩn hóa email case-insensitive và chốt quy tắc UTC timestamp.
4. Vì migration đang pending và không có dependency, remove rồi regenerate
   migration này từ model đã sửa; không sửa migration đã apply.
5. Review SQL idempotent để bảo đảm chỉ tạo object trong schema `identity` và
   không drop/alter object hoặc dữ liệu trong `public`.
6. Build/test Backend, kiểm tra lại `dotnet ef migrations list`, rồi chỉ apply
   sau khi có xác nhận cutover riêng.

## Xác minh đã thực hiện

- Truy vấn toàn bộ `information_schema`, `pg_constraint`, `pg_indexes` và exact
  row count của 35 bảng.
- Tìm `__EFMigrationsHistory` trên mọi schema: không có.
- `dotnet ef migrations list`: `20261022161359_InitialIdentitySchema (Pending)`.
- Quét toàn bộ Backend: chỉ IdentityOrganization có migration và DbContext chứa
  entity; các service khác chưa có migration nghiệp vụ.

## Kết quả xử lý sau khi được xác nhận

- Đã tạo backup custom-format và schema-only; custom archive đọc được
  188 TOC entries.
- Migration pending cũ `20261022161359_InitialIdentitySchema` đã được remove.
  Migration này chưa từng apply và không có dependency phía sau.
- Migration thay thế là `20261023032947_InitialIdentitySchema`, vẫn đang pending.
- Migration mới dùng `NO ACTION` cho 6/6 FK, branch mặc định `INACTIVE`,
  email lowercase có check constraint và giữ timestamp UTC của schema service-owned.
- SQL idempotent chỉ tạo object trong schema `identity`: 6 table và 9 index;
  không tham chiếu `public`, không `DROP TABLE`, không `DELETE`.
- Migration đã apply/kiểm tra thành công trên database tạm, sau đó database
  tạm đã được xóa.
- `aicos_db` thật không bị apply: vẫn chỉ có `public`, 35 bảng và không
  có bảng lịch sử EF.

