# payOS thật — runbook kích hoạt theo gate — 24/11/2026

**Trạng thái hiện tại: mọi gate đều CHƯA chạy.** Không bước nào dưới đây được thực hiện nếu bạn chưa duyệt đúng gate đó bằng lời. Duyệt gate A **không** bao gồm B, C, D. Trước mỗi gate tôi sẽ nhắc lại blocker, lệnh và thứ sẽ thay đổi, rồi chờ bạn xác nhận.

Điều kiện chung: không in/ghi khóa ở chat, log, Git, tài liệu; chỉ in "có/không có", độ dài, 4 ký tự cuối khi API trả sẵn. Không `git commit/push`. Mọi thay đổi container dùng `recreate-container.mjs` (giữ nguyên cấu hình, đổi đúng ảnh/biến liệt kê, có container dự phòng). Chi nhánh pilot duy nhất: **Nguyễn Huệ (Q.1) `4b0d7554-ce15-411c-b7bf-86a7540f7448`**, tenant `a9bb6a51-d073-4a4b-8c7d-b0f9dd731ef0`.

Tiền đề (không phải gate): Codex commit nhánh Backend `be/payos-bank-qr-20261124` và Mobile; build ảnh từ commit đó.

---

## Gate A — nhập khóa và cấu hình kênh (tất cả vẫn TẮT)

**Blocker:** B1 (khóa + số tài khoản nhận), B2 (token PlatformAdmin + script nạp khóa).
**Thay đổi:** tạo file DPAPI trên máy bạn; tạo dòng provider PayOS (tắt) và merchant setting chi nhánh Nguyễn Huệ (tắt). **Không** bật `StaffPaymentsEnabled`, không gọi payOS, không tunnel.

A1 — **bạn** chạy trong console PowerShell riêng (nhập ẩn; 4 ô: ClientId, ApiKey, ChecksumKey, số tài khoản nhận chỉ gồm chữ số):

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\ASUS\AppData\Local\Temp\aicos-payos-bankqr-20261124\scripts\Save-PayOsLocalCredentials.ps1"
```

Kiểm tra tồn tại (không in giá trị):

```powershell
$f = Join-Path $env:LOCALAPPDATA 'AICOS\payos-staff\credentials.dpapi.json'; (Test-Path $f); (Get-Content $f -Raw | ConvertFrom-Json).PSObject.Properties.Name
```

Kỳ vọng: `True` và `Format, ClientId, ApiKey, ChecksumKey, ReceivingAccountNumber`.

A2 — nạp khóa vào provider bằng script đã viết sẵn `scriptsSet-PayOsProviderFromDpapi.ps1` (nằm trong worktree sạch Backend, **chưa chạy với dữ liệu thật**, đã thử với Gateway giả và khóa giả). Script chỉ nói chuyện với Gateway loopback `127.0.0.1:8081`, đọc khóa từ file DPAPI vào bộ nhớ, không ghi/in khóa, không gọi payOS, không bật gì. Bạn chạy trong console riêng vì cần gõ ẩn mật khẩu **SuperAdmin** (đang có 1 tài khoản, tôi không biết mật khẩu) và **BrandAdmin** (mặc định `admin@aicos-cashier-local.test`, tenant `aicos-cashier-local`):

```powershell
$gateA = 'C:UsersASUSAppDataLocalTempaicos-payos-bankqr-20261124scriptsSet-PayOsProviderFromDpapi.ps1'
powershell -NoProfile -ExecutionPolicy Bypass -File $gateA
```

(không tham số: chỉ in kế hoạch). Rồi kiểm tra chỉ đọc (đăng nhập + GET, **không tạo gì**):

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File $gateA -Check -SuperAdminLogin <đăng nhập SuperAdmin>
```

Chỉ sau khi bạn nói rõ "duyệt Gate A", chạy bản ghi:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File $gateA -Apply -SuperAdminLogin <đăng nhập SuperAdmin>
```

`-Apply` lặp lại mọi điều kiện của `-Check` rồi mới ghi: `POST /api/v1/payments/providers` (`code=PayOS`, enum `Sandbox`, không `callbackUrl`; provider tạo ở trạng thái **tắt**) và `PUT /api/v1/payments/merchant-settings` chỉ cho Nguyễn Huệ `isEnabled=false`; đọc lại chỉ in có/không; đăng xuất cả hai tài khoản. Dừng, **không ghi đè**, nếu đã có provider/merchant setting PayOS, BrandAdmin sai tenant, hoặc chi nhánh không Active.

A3 — kiểm tra chỉ đọc: `GET /providers` (HasApiKey/HasSecretKey = true, IsEnabled=false); `GET /merchant-settings` chỉ có 1 dòng PayOS (đúng chi nhánh, tắt), **không có dòng toàn thương hiệu (branchId null)**; Takeaway `available=false`. Đối chiếu đếm dòng 10 DB không đổi trừ `payment_providers` (+1) và `merchant_settings` (+1).

**Dừng/rollback:** xóa file DPAPI (`Remove-Item` file đó, sau khi bạn đồng ý); `PATCH /providers/{id}/status {isEnabled:false}`; xóa merchant setting bằng `DELETE /merchant-settings/{id}`.

---

## Gate B — mở HTTPS và đăng ký webhook

**Blocker:** B5. **Thay đổi:** 1 container Nginx (`aicos-payos-webhook-test`, `127.0.0.1:18081`, chỉ đọc, non-root, nối mạng `aicos-main_default`) + 1 tiến trình `cloudflared` ẩn; **ba route** từ Internet vào: `POST /api/v1/payments/payos/webhook`, `GET /api/v1/payments/payos/return` (ép read-only), `GET /payos/result` (HTML tĩnh). Mọi route khác 404/405. Không đổi Payments, không bật payOS, chưa có tiền.

B1 — **đã làm (25/11):** bản sửa guard nằm ở worktree sạch (`scripts\Start-PayOsLocalTunnel.ps1`): thay id/ảnh Payments cứng bằng kiểm container đang chạy thuộc dự án `aicos-main`, `MigrateOnStartup=false`, chưa bật `StaffPaymentsEnabled`. Người dùng đã chọn **Quick Tunnel** (không có domain). `-Check` chạy thật PASS.

B2 — preflight chỉ đọc:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\ASUS\AppData\Local\Temp\aicos-payos-bankqr-20261124\scripts\Start-PayOsLocalTunnel.ps1" -Check
```

B3 — mở ingress (chỉ sau khi bạn nói rõ "duyệt mở HTTPS"; Cloudflare Quick Tunnel không cần tài khoản, URL ngẫu nhiên `*.trycloudflare.com`, đổi mỗi lần):

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\ASUS\AppData\Local\Temp\aicos-payos-bankqr-20261124\scripts\Start-PayOsLocalTunnel.ps1" -Run
```

Script tự kiểm allowlist cục bộ và công khai, kiểm các container hiện có không đổi, ghi `%LOCALAPPDATA%\AICOS\payos-staff\tunnel-session.json` (PID, URL). Nếu lỗi, tự gỡ đúng tài nguyên vừa tạo.

B4 — đăng ký webhook với payOS: URL = `<PublicBaseUrl>/api/v1/payments/payos/webhook`. Hai cách (bạn chọn): (a) bạn tự dán URL trong trang quản trị kênh payOS; (b) tôi gọi API xác nhận webhook của payOS bằng khóa trong DPAPI (gọi ra ngoài bằng khóa thật ⇒ cần duyệt riêng). Việc payOS gửi gói thử tới URL và cách Payments trả lời gói thử: **NOT RUN, phải xác minh tại bước này** theo tài liệu payOS lúc đó.

**Dừng/thu hồi ingress (chính xác, không đụng container khác):**

```powershell
$s = Get-Content "$env:LOCALAPPDATA\AICOS\payos-staff\tunnel-session.json" -Raw | ConvertFrom-Json
Stop-Process -Id $s.ProcessId -Force
docker rm -f $s.ProxyContainerId
Remove-Item "$env:LOCALAPPDATA\AICOS\payos-staff\tunnel-session.json"
```

Quick Tunnel mất URL khi tắt tiến trình/máy ⇒ mọi lần mở lại phải làm lại B4 và C2 (URL trong `ReturnUrl`, `ResultPageUrl`, `CallbackUrl` phải **cùng host**, `PayOsStaffPolicy` kiểm tra).

---

## Gate C — cập nhật Payments và bật pilot một chi nhánh

**Blocker:** B3, B4, và Gate A + B đã xong. **Thay đổi:** cột mới trong `aicos_payment`; thay container `aicos-main-payment` (ảnh mới + biến `Payments__PayOs__*`); bật provider + merchant setting Nguyễn Huệ; cuối cùng mới bật cờ.

C0 — build ảnh từ worktree sạch (sau commit):

```powershell
Set-Location C:\Users\ASUS\AppData\Local\Temp\aicos-payos-bankqr-20261124
docker build --progress=plain -f docker/Dockerfile.dotnet --build-arg PROJECT=src/Services/Payments/AICOS.Payments.Api --build-arg ASSEMBLY=AICOS.Payments.Api -t aicos-main/payment:bankqr-20261124 .
```

C1 — backup + verify + expand (chỉ sau khi bạn duyệt riêng bước đổi DB):

```powershell
$ts = Get-Date -Format yyyyMMddTHHmmss; $dir = "$env:LOCALAPPDATA\AICOS\backups\payment-bankqr-$ts"; New-Item -ItemType Directory $dir | Out-Null
docker exec aicos-main-postgres pg_dump -U aicos_admin -d aicos_payment -Fc -f /tmp/aicos_payment-bankqr.dump
docker exec aicos-main-postgres pg_restore --list /tmp/aicos_payment-bankqr.dump | Select-String session_bill_attempts
docker cp aicos-main-postgres:/tmp/aicos_payment-bankqr.dump "$dir\aicos_payment.dump"
docker exec aicos-main-postgres rm /tmp/aicos_payment-bankqr.dump
Get-FileHash "$dir\aicos_payment.dump" -Algorithm SHA256
Get-Content -Raw "D:\ki9\sep490\Sep490\AICOS-Mobile\docs\REAL_PAYOS_SCHEMA_EXPAND.sql" | docker exec -i aicos-main-postgres psql -U aicos_admin -d aicos_payment -v ON_ERROR_STOP=1
```

Sau đó chạy truy vấn Verify trong `REAL_PAYOS_SCHEMA_PROPOSAL.md` (chỉ đọc) và so fingerprint 10 DB. Restore drill: khôi phục dump vào container Postgres tạm cô lập (không đụng server vận hành) trước khi coi backup là hợp lệ.

C2 — thay container Payments, **cờ vẫn TẮT**, file thay đổi (secret chỉ qua biến môi trường tiến trình):

```json
{
  "Payments__PayOs__ReturnUrl":              { "from": null, "to": "<Base>/api/v1/payments/payos/return" },
  "Payments__PayOs__ResultPageUrl":          { "from": null, "to": "<Base>/payos/result" },
  "Payments__PayOs__MerchantTenantId":       { "from": null, "to": "a9bb6a51-d073-4a4b-8c7d-b0f9dd731ef0" },
  "Payments__PayOs__ReceivingAccountNumber": { "from": null, "to": "@env:AICOS_PAYOS_RECEIVER" }
}
```

```powershell
$env:AICOS_NEW_IMAGE = 'aicos-main/payment:bankqr-20261124'; $env:AICOS_PAYOS_RECEIVER = <đọc từ DPAPI trong bộ nhớ>
node <scratchpad>\recreate-container.mjs aicos-main-payment bankqr <changes.json>
```

Smoke: `/health/live`, `/health/ready`, `GET /api/v1/payments/payos/return` read-only 302, `GET /bills` không token = 401, 10 DB không đổi. (Script `recreate-container.mjs` hiện nằm ở thư mục scratchpad của phiên này; tôi chép vào `AICOS-Mobile\scripts` nếu bạn muốn dùng lâu dài.)

C3 — cập nhật provider `callbackUrl = <Base>/api/v1/payments/payos/webhook` (`PUT /providers/{id}`), `PATCH /providers/{id}/status {isEnabled:true}`, `PUT /merchant-settings {branchId:Nguyễn Huệ, providerCode:"PayOS", isEnabled:true}`; rồi recreate lần hai với `Payments__PayOs__StaffPaymentsEnabled = true` (from `null` → `true`).

C4 — kiểm tra phạm vi (chỉ đọc, tài khoản cashier từng chi nhánh): Takeaway `available=true` **chỉ** ở Nguyễn Huệ, `false` ở Hồ Con Rùa và Phan Xích Long và ở tenant khác; Bill `qrAvailable` tương tự. Cài lại Mobile lên điện thoại `506e58f8`:

```powershell
Set-Location D:\ki9\sep490\Sep490\AICOS-Mobile; powershell -NoProfile -ExecutionPolicy Bypass -File scripts\run-local.ps1 -DeviceId 506e58f8
```

**Dừng/rollback gate C (theo thứ tự, mỗi bước độc lập):** (1) recreate đặt `StaffPaymentsEnabled` về `false` (attempt đang chờ vẫn nhận webhook); (2) `PATCH /providers/{id}/status {isEnabled:false}`; (3) khôi phục container cũ: `docker rename` container dự phòng `aicos-main-payment-before-bankqr-<id>` lại tên cũ sau khi dừng container mới; (4) giữ cột `bank_qr_payload` (vô hại); khôi phục DB từ dump **chỉ** khi bạn yêu cầu.

---

## Gate D — chuyển tiền thật (pilot)

**Blocker:** B6 và Gate A–C đã xong. **Cần bạn duyệt từng đơn**: loại (Takeaway/Bill), số tiền cụ thể, người chuyển và tài khoản gửi.
**Đề xuất:** 1 đơn Takeaway ≤ 10.000 đ, sau đó 1 Bill tại bàn ≤ 10.000 đ; người chuyển là bạn, bằng app ngân hàng của bạn. payOS **không có API hoàn tiền** ⇒ tiền thử đã nhận phải chuyển trả bằng tay (AICOS có luồng `AwaitingTransfer` để ghi nhận).

Trình tự mỗi đơn: (1) tạo đơn thử, tạo QR payOS trên điện thoại; (2) xác nhận màn hình hiện QR ngân hàng (không phải QR checkout; không có dòng "Chưa có QR ngân hàng") và nội dung/số tiền trong app ngân hàng sau khi quét đúng tài khoản nhận; (3) bạn xác nhận chuyển; (4) kiểm tra **Backend** xác nhận: webhook đã nhận (journal), `Payment`/`BillAttempt` PAID đúng một lần, outbox → Ordering/Kitchen, một bản ghi collection QR, không dính ngăn kéo Cash, Reporting thấy giao dịch; (5) quét lại QR cũ/đọc lại màn hình: không còn QR sau PAID.

Tiêu chí dừng ngay (không thử lần hai khi chưa xem lại): app ngân hàng không quét được QR; số tiền/tài khoản/nội dung trong app khác màn hình; webhook không đến sau 2 phút (thử truy vấn payOS thủ công qua nút "Đối soát với payOS" một lần); trạng thái đổi sai; xuất hiện attempt thứ hai. Kết quả ghi vào `REAL_PAYOS_PILOT_RESULT.md` **chỉ sau khi chạy thật**; sau pilot: tắt cờ, tắt provider, gỡ tunnel theo các lệnh dừng ở trên.

Phạm vi không thuộc pilot: đơn S01 Cash cũ, tự hoàn tiền, nhiều chi nhánh/tenant, vận hành không giám sát (Quick Tunnel không đủ cho production).
