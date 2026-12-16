import 'package:flutter/material.dart';

import '../../desktop/desktop_cashier_controller.dart';
import '../../desktop/receipts/desktop_receipt_printer.dart';
import 'settings_card.dart';

/// The Cashier's card in Cài đặt: the receipt printer, whether money can be taken, and the requests waiting to be verified.
class CashierDevicesCard extends StatelessWidget {
  const CashierDevicesCard({required this.controller, super.key});
  final DesktopCashierController controller;

  @override
  Widget build(BuildContext context) {
    final printer = controller.receiptPrinter;
    final hasPrinter = printer is! UnavailableReceiptPrinter;
    final pending = controller.recoverable.length;
    return SettingsCard(
      title: 'Máy in và thu tiền',
      icon: Icons.print_outlined,
      children: [
        SettingsRow(
          'Máy in K80',
          hasPrinter ? printer.name : 'Chưa có máy in',
          valueKey: const Key('settings-printer'),
        ),
        SettingsNote(
          hasPrinter
              ? 'Gửi lệnh in chỉ chứng minh đã chuyển cho máy in, không chứng minh giấy đã ra: hãy nhìn máy in.'
              : 'Bản này chưa nối máy in: "In bill" chỉ mở bản xem trước, không có gì được gửi đi in.',
          valueKey: const Key('settings-printer-note'),
        ),
        const SizedBox(height: 6),
        SettingsRow(
          'Thu tiền',
          controller.payments.enabled ? 'Bật' : 'Tắt (chỉ xem)',
          valueKey: const Key('settings-payments'),
        ),
        if (!controller.payments.enabled)
          const SettingsNote(
            'Thu tiền và mở/đóng ca bị khóa trong bản này.',
            valueKey: Key('settings-payments-note'),
          ),
        SettingsRow(
          'Chờ xác minh',
          pending == 0 ? 'Không có' : '$pending yêu cầu',
          valueKey: const Key('settings-pending'),
        ),
        if (pending > 0)
          const SettingsNote(
            'Xử lý ở thanh cảnh báo phía trên: kiểm tra hệ thống rồi gửi lại hoặc bỏ.',
          ),
      ],
    );
  }
}
