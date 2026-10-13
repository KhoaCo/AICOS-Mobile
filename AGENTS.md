# AICOS-Mobile Development Guidelines

- Giữ code ngắn gọn, rõ trách nhiệm và dễ đọc.
- Screen chỉ nên quản lý state, điều hướng và phối hợp các thành phần.
- Tách UI dùng lại hoặc UI có trách nhiệm riêng vào `lib/widgets/`.
- Không đặt nhiều widget lớn, không liên quan trực tiếp trong cùng một file.
- Sau mỗi thay đổi, cập nhật `docs/IMPLEMENTATION_LOG.md` với nội dung đã làm,
  file liên quan và kết quả kiểm tra.
- Chạy formatter, `flutter analyze` và các test liên quan trước khi hoàn tất.
- Không tự ý thay đổi cấu hình Gradle, commit hoặc push.
