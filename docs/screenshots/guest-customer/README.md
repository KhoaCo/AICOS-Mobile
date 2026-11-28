# Ảnh Guest/Customer (Demo)

**Nguồn:** `flutter test test/customer/customer_screenshots_test.dart` với `AICOS_SCREENSHOT_DIR` đặt thành thư mục này. Ảnh do cây widget thật của app render bằng font BeVietnamPro/Material Icons thật (pixelRatio 2), **không phải ảnh chụp thiết bị hay trình duyệt**. Emoji món không hiện (môi trường test thiếu font emoji); bóng đổ Material hiển thị thành viền đen trong render test.

Không có dữ liệu thật; toàn bộ là fixture Demo (`AICOS_MAIN_API=false`). Viewport: 320×568, 390×844 (điện thoại), 800×1280, 1280×800 (tablet), text scale 1.0.

| Thư mục | Task | Nội dung |
| --- | --- | --- |
| G1 | G1 | Đăng nhập có nút "Tiếp tục với tư cách khách" |
| G2 | G2 | Home khách (UI theo thiết kế), Menu dạng dòng |
| G3 | G3 | Quét QR (mã mẫu, lỗi hết hạn), Menu + thanh giỏ, pane giỏ tablet |
| G4 | G4 | Bản đồ (tầng 1/2, zoom, thiếu vị trí bàn) |
| G5 | G5 | Trang chi tiết món, giỏ, Đặt món thành công, Đơn hàng (đang xử lý, đã thanh toán tại quầy), bảng Demo |
| G6 | G6 | Thông báo |
| G7 | G7 | Hồ sơ khách/Customer, sheet đăng nhập, ưu đãi, Home Customer (tablet) |

## Trình duyệt thật (Chrome)

Thư mục `browser/`: ảnh chụp bằng Chrome headless từ bản `flutter build web --dart-define=AICOS_MAIN_API=false` (route `/#/guest`), cửa sổ 800×1280 và 1280×800 (Chrome headless không cho cửa sổ nhỏ hơn ~500 px nên không dùng cho ảnh điện thoại; các ảnh 390/320 bị cắt đã loại bỏ).

Ngoài ra đã **thao tác tay trong trình duyệt tích hợp** (viewport 390×844 và cửa sổ 800×600, ảnh chỉ để xem, không lưu): Home → Menu → chọn Size M → "Thêm vào giỏ" khi chưa quét → hộp thoại "Quét QR" → chọn mã mẫu T05 → quay lại đúng món (Size M, 41.000đ) → thêm vào giỏ (pane giỏ bên phải, badge Menu) → xác nhận đặt → tab Đơn hàng (DH-0001, Bill 41.000đ) → yêu cầu thanh toán Tiền mặt → "Đang chờ thu ngân", "Gọi thêm món" bị khóa kèm lý do. Kết quả PASS bằng mắt, không có lỗi hiển thị. Emoji món hiển thị bình thường trong trình duyệt.

## Điện thoại thật (OPPO CPH2333, 1080×2412, Android 13)

Thư mục `device/`: **ảnh chụp bằng `adb exec-out screencap` từ app Demo chạy trên điện thoại thật** (UI mới theo bản thiết kế): 01 Trang chủ, 02 Menu dạng dòng, 03 Trang chi tiết món, 04 Giỏ hàng (ghi chú đơn, "Đặt món"), 05 "Đặt món thành công!", 06 Đơn hàng (Đang xử lý/Lịch sử, Tạm tính, nhắc báo nhân viên), 07 Chi tiết đơn, 08/09 Bản đồ quán (tầng 2, tầng 1). Ảnh 08/09 chụp trước khi đưa nút zoom về cột dọc bên phải (ảnh render G4 là bản mới nhất). Luồng đã chạy tay bằng adb: Đăng nhập → khách → Quét QR → T05/T14 → Menu → chi tiết món → giỏ → Đặt món → Thành công → Theo dõi đơn hàng → chi tiết đơn.

Máy hiện đang cài **bản Demo**; muốn quay lại bản dùng API thật hãy chạy `scriptsun-local.ps1 -DeviceId 506e58f8`.

Thư mục `r1-real/`: **ảnh chụp bằng `adb exec-out screencap` từ app R1 (Main mode) trên điện thoại thật, kết nối Gateway thật** `127.0.0.1:8081` (dữ liệu dev của Backend, chỉ đọc): 00 màn đăng nhập, 01 Trang chủ (chi nhánh thật), 02 Menu (món/danh mục thật), 03 sheet món (tùy chọn thật), 04 hộp "Chưa khả dụng" khi thêm giỏ. Đây **không** phải E2E đặt món.
