import 'package:flutter/material.dart';

/// Explains missing server contracts without changing local orders or money.
class MainTableActionNotice extends StatelessWidget {
  const MainTableActionNotice({super.key});

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Ghép bàn đang có khách'),
      content: const SingleChildScrollView(
        child: Text(
          'Chuyển bàn hiện chỉ hỗ trợ chuyển nguyên phiên sang bàn trống.\n\n'
          'Ghép hai bàn có khách cần Backend hợp nhất trách nhiệm thanh toán và phục vụ, giữ lịch sử đơn/ly, không tạo hai hóa đơn tính cùng món. API này chưa có.\n\n'
          'Chưa chuyển khách, món hoặc tiền giữa hai bàn.',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Đã hiểu'),
        ),
      ],
    );
  }
}
