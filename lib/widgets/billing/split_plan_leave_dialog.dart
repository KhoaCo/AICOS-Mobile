import 'package:flutter/material.dart';

class SplitPlanLeaveDialog extends StatelessWidget {
  const SplitPlanLeaveDialog({
    required this.uncertain,
    this.reloading = false,
    super.key,
  });
  final bool uncertain;
  final bool reloading;

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      uncertain
          ? 'Kết quả lưu chưa xác minh'
          : reloading
          ? 'Bỏ thay đổi để tải lại?'
          : 'Bỏ thay đổi chưa lưu?',
    ),
    content: Text(
      uncertain
          ? 'Hệ thống có thể đã lưu phân bổ. Đóng màn hình không hủy yêu cầu; khi mở lại cần tải trạng thái hệ thống trước khi chỉnh tiếp.'
          : reloading
          ? 'Thay bản nháp trên màn hình bằng phân bổ mới từ hệ thống. Thao tác tải lại không đổi Bill, món hoặc thanh toán.'
          : 'Các thay đổi nhóm và số lượng trên màn hình chưa được lưu vào hệ thống. Bill và thanh toán không thay đổi khi bạn thoát.',
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context, false),
        child: const Text('Ở lại'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, true),
        child: Text(
          uncertain
              ? 'Đóng và kiểm tra sau'
              : reloading
              ? 'Bỏ thay đổi và tải lại'
              : 'Bỏ thay đổi và thoát',
        ),
      ),
    ],
  );
}
