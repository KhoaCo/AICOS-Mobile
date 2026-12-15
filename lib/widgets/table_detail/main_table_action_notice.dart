import 'package:flutter/material.dart';

/// Explains that Backend has not enabled seating links, without changing local orders or money.
class MainTableActionNotice extends StatelessWidget {
  const MainTableActionNotice({super.key});

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Ghép bàn chưa được bật'),
      content: const SingleChildScrollView(
        child: Text(
          'Hệ thống chưa bật liên kết chỗ ngồi. Khi bật, hai bàn có khách sẽ được đánh dấu ngồi cùng nhau nhưng vẫn có hóa đơn riêng.\n\n'
          'Gộp hai bàn thành một hóa đơn chưa có: cần hệ thống hợp nhất trách nhiệm thanh toán và phục vụ, giữ lịch sử đơn/ly, không tạo hai hóa đơn tính cùng món.\n\n'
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
