# R5 — Customer (đăng nhập khách hàng, hồ sơ, đơn của tôi, voucher): contract và kế hoạch (28/11/2026)

**Implementation update (2026-11-28):** D1-D6 were approved as recommended and R5 is committed locally in `3ad7c3269bd7681113b0597cdf2b109ff4506263` (not pushed/deployed). The remaining sections retain the original audit/design proposal; current validation is recorded below.

Phạm vi theo kế hoạch đồng bộ (`CLAUDE_GUEST_CUSTOMER_BACKEND_SYNC_PLAN.md`, R5): đăng nhập/làm mới/đăng xuất riêng của Customer, hồ sơ, `/orders/mine`, điểm thưởng và voucher; giữ phiên bàn và giỏ khi đăng nhập; không phát lại cart/order lúc login; lịch sử trước khi đăng nhập không tự gán vào thành viên; cô lập theo user/tenant.

## 1. Contract Backend đã đọc (từ source `c20a77e`, chưa chạy; đường dẫn đầy đủ qua Gateway có tiền tố `/api/v1`)

| Việc | Endpoint | Ghi chú đã xác minh trong code |
| --- | --- | --- |
| Đăng ký | `POST /identity/auth/register` `{fullName,email,password,confirmPassword}` | **Kích hoạt và đăng nhập ngay, không còn mã OTP email** (201 + `AuthResponse`). Tài khoản khách có vai trò `Customer`, **không thuộc tenant nào** |
| Đăng nhập | `POST /identity/auth/login` `{login,password}` | Cùng endpoint với Staff. `login` là email hoặc username. Khóa tạm sau nhiều lần sai (`auth.locked`), chưa xác minh email → 403 `auth.email_not_verified` |
| Chọn thương hiệu | `POST /identity/auth/select-brand` (Bearer) `{refreshToken, tenantCode}` | **Bắt buộc sau login**: cấp access token mang tenant; lần đầu tạo hồ sơ + ví điểm tại thương hiệu đó (BR-47: điểm thuộc từng thương hiệu). Chỉ vai trò Customer |
| Làm mới | `POST /identity/auth/refresh` `{refreshToken}` | Giữ thương hiệu đã chọn; xoay refresh token |
| Đăng xuất | `POST /identity/auth/logout` | `AllowAnonymous`, nhận refresh token |
| Hồ sơ | `GET/PUT /customers/me` | `CustomerResponse`: `fullName, email, phone, birthday (DateOnly), marketingOptIn, pointsBalance, lifetimePoints, tier (enum), createdAtUtc`. PUT: `fullName, phone, birthday, marketingOptIn` |
| Điểm | `GET /customers/me/loyalty` | `pointsBalance, lifetimePoints, tier, nextTierAt, pointsToNextTier, history (phân trang), minPointsToRedeem, redeemValuePerPoint` |
| Voucher của tôi | `GET /customers/me/vouchers` | `MyVoucherResponse`: `code, type, discountType, value, minOrderAmount, expiresAtUtc, status, isExpired, branchId` — **không có tiêu đề/mô tả** |
| Đổi điểm lấy voucher | `POST /customers/me/redemptions` `{points}` | Trừ điểm và tạo voucher trong cùng một lần lưu |
| Đơn của tôi | `GET /orders/mine?limit=` | Vai trò Customer, lọc theo tenant và `CustomerId`; tối đa 50 mặc định |
| Thông báo | `/customers/me/notifications`, `unread-count`, `read-all`, `{id}/read` | Thuộc **R6**, không làm ở R5 |
| Đặt món khi là thành viên | `POST /orders/qr/checkout` | Có Customer token cùng tenant → đơn gắn thành viên và tích điểm (đã có phía Backend) |
| Xóa dữ liệu cá nhân | `POST /identity/auth/me/delete` `{password}` | UC-66, ẩn danh tài khoản, kết thúc mọi phiên |

## 2. Hiện trạng Mobile

- `CustomerRepository` có `login/vouchers/history/suggestedProductIds`, nhưng **bản Main trả "không khả dụng"** (`_unavailable`). `capabilities.login` đang tắt ở chế độ Main nên Hồ sơ chỉ hiện "chưa khả dụng".
- Demo có mô hình `CustomerIdentity(id, displayName, email, phone, tier, points, birthday)`, `CustomerVoucher(title, description, code, expiresAt, birthday)`, `CustomerPastOrder(code, branchName, date, total, summary)`; màn Hồ sơ (`customer_profile_tab.dart`), bộ điều khiển Account/Context đã có.
- `MainBackendClient.request` nhận `accessToken` theo từng lần gọi và đã bỏ qua redirect/không in thân phản hồi lỗi; chưa có refresh tự động khi 401.
- Token phiên bàn (`X-Table-Session`) hiện giữ trong bộ nhớ (Gate D); **chưa có nơi lưu bền** cho refresh token của khách.

## 3. Khoảng trống giữa Backend và giao diện (cần xử lý, không bịa dữ liệu)

| Mục | Vấn đề | Hướng xử lý |
| --- | --- | --- |
| Voucher | BE không có tiêu đề/mô tả; Demo có voucher sinh nhật | Dựng tiêu đề từ `type/discountType/value` ("Giảm 20.000đ", "Đơn từ 100.000đ"); **không** hiển thị voucher sinh nhật (chưa có contract) |
| Lịch sử đơn | `OrderSummary` chưa đọc DTO đầy đủ; Demo cần `branchName` | Đọc DTO `OrderSummary` khi code; tên chi nhánh tra từ danh sách chi nhánh công khai theo `branchId`, thiếu thì ghi "Chưa cập nhật" |
| Gợi ý sản phẩm (AI) | Không có endpoint | Giữ ẩn (không giả) |
| Hạng thành viên | `tier` là enum BE, Demo là chuỗi | Ánh xạ tên hiển thị; giá trị lạ → hiển thị an toàn |
| Phiên bàn và giỏ khi đăng nhập | Phải giữ nguyên, không phát lại | Đăng nhập chỉ đổi danh tính; `X-Table-Session` và giỏ không bị đụng; checkout gửi thêm Bearer khi có |
| Đơn trước khi đăng nhập | Không tự gán vào thành viên | Giữ nguyên; đơn mới sau login mới gắn thành viên |

## 4. Quyết định cần bạn chốt

| # | Quyết định | Khuyến nghị |
| --- | --- | --- |
| D1 | Nơi lưu refresh token | **Chỉ trong bộ nhớ trước** (như token phiên bàn ở Gate D): đóng app là phải đăng nhập lại, đổi lại không thêm thư viện/quyền native. Lưu bền (`flutter_secure_storage`, thêm phụ thuộc + cấu hình Android/iOS) để làm sau khi bạn muốn |
| D2 | Có làm **đăng ký** trong app không | **Chưa**: R5 làm đăng nhập, đăng xuất, hồ sơ, điểm, đơn của tôi, voucher. Đăng ký (Backend đã cho phép tức thì) là bước nhỏ riêng sau |
| D3 | Có làm **đổi điểm lấy voucher** (ghi dữ liệu) không | **Chưa** ở R5: chỉ đọc voucher và điểm. Đổi điểm là thao tác ghi tiền ảo, cần idempotency/xác nhận riêng |
| D4 | Môi trường kiểm chứng | **Stack cô lập**: thêm dịch vụ CustomerEngagement (hiện chưa có trong stack cô lập; `aicos-main-customer` đang dừng 4 ngày) với DB riêng `aicosge_customer`; **không** khởi động dịch vụ khách của `aicos-main` hay ghi dữ liệu thật khi chưa bạn duyệt |
| D5 | Tài khoản kiểm thử | Tạo qua `POST /auth/register` trên stack cô lập (tài khoản thử, mật khẩu sinh ngẫu nhiên, không in ra) — không dùng tài khoản thật của ai |
| D6 | Xóa dữ liệu cá nhân (UC-66) | **Để sau** (nút nguy hiểm, cần màn xác nhận riêng) |

## 5. Các bước đề xuất (sau khi bạn chốt D1–D6)

1. **R5a — Danh tính:** `login` → `select-brand` với `tenantCode` của app → giữ access/refresh trong bộ nhớ; refresh tự động khi 401 (một lần, không lặp); `logout` gọi Backend rồi **xóa mọi dữ liệu cá nhân**; bật `capabilities.login` chỉ khi Backend trả đủ. Lỗi: sai mật khẩu, tài khoản khóa, chưa xác minh email, thương hiệu không hoạt động — thông báo tiếng Việt, không lộ mã nội bộ.
2. **R5b — Hồ sơ và điểm:** `GET/PUT /customers/me`, `/me/loyalty`; hiển thị hạng, điểm, điểm còn thiếu để lên hạng.
3. **R5c — Đơn của tôi:** `/orders/mine` → tab Lịch sử; không trộn với đơn của phiên bàn đang mở; cô lập theo tài khoản (logout là biến mất).
4. **R5d — Voucher (chỉ đọc):** `/me/vouchers`, dựng tiêu đề như mục 3.
5. **Giữ phiên bàn:** kiểm đăng nhập/đăng xuất giữa chừng không làm mất giỏ, không đặt lại đơn, không đổi bàn.
6. **Kiểm chứng:** test hợp đồng bằng `MockClient` (token xoay, 401 → refresh một lần, logout xóa dữ liệu, đổi tài khoản không lẫn dữ liệu), test UI 8 viewport, rồi chạy thật trên stack cô lập có CustomerEngagement (đăng ký tài khoản thử → đăng nhập → hồ sơ → đặt món có Bearer → thấy đơn trong "Đơn của tôi" và điểm tăng), rồi trên điện thoại.

Nhánh code: tạo worktree riêng từ `mobile/guest-r2-r3-20261125` (hoặc từ `main` sau khi Mobile #1 được merge); Claude không commit.

## 6. Không làm ở R5

Thông báo (R6), bản đồ/ưu đãi sinh nhật/AI (R7), đăng ký, đổi điểm lấy voucher, xóa dữ liệu, lưu token bền (nếu bạn chọn D1 như khuyến nghị), mọi thay đổi Backend/migration/triển khai.

## Codex local commit validation (2026-11-28)

- D1-D6 are approved as recommended. R5 source is committed locally as `3ad7c3269bd7681113b0597cdf2b109ff4506263` on the existing Guest branch; no push, main merge or deployment.
- Actual rerun: formatter clean, analyzer 0, test/customer **362 PASS / 0 SKIP / 0 FAIL**. The handoff's 363 is a count error: 311 baseline + 22 account + 29 UI cases = 362. See IMPLEMENTATION_LOG.md for the count audit and untouched WIP.
- No new live-stack/device test, registration, redemption, data deletion, persistent token storage or notification feature was run/added during publication.
