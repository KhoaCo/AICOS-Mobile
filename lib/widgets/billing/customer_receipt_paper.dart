import 'package:flutter/material.dart';
import '../../models/customer_receipt.dart';
import '../../utils/display_formatters.dart';
import '../aicos_logo.dart';

class CustomerReceiptPaper extends StatelessWidget {
  const CustomerReceiptPaper({required this.receipt, super.key});
  final CustomerReceipt receipt;
  @override
  Widget build(BuildContext context) => DefaultTextStyle(
    style: const TextStyle(
      fontFamily: 'BeVietnamPro',
      fontSize: 10,
      height: 1.4,
      color: Colors.black,
    ),
    child: Container(
      padding: const EdgeInsets.all(12),
      color: Colors.white,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Center(child: AicosLogo(width: 134, monochrome: true)),
          const Text('Smart Coffee Chain', textAlign: TextAlign.center),
          if (receipt.store.name != null)
            Text(
              receipt.store.name!,
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          if (receipt.store.address != null)
            Text(receipt.store.address!, textAlign: TextAlign.center),
          if (receipt.store.phone != null)
            Text(
              'Hotline: ${receipt.store.phone}',
              textAlign: TextAlign.center,
            ),
          const Divider(height: 24, color: Colors.black54),
          Text(
            receipt.title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
          ),
          if (receipt.testOutput)
            const Text(
              'DỮ LIỆU KIỂM THỬ — KHÔNG THU TIỀN THẬT',
              textAlign: TextAlign.center,
            ),
          const SizedBox(height: 12),
          for (final row in receipt.metadata.entries) _Pair(row.key, row.value),
          const Divider(height: 24, color: Colors.black54),
          Table(
            columnWidths: const {
              0: FlexColumnWidth(7),
              1: FlexColumnWidth(35),
              2: FlexColumnWidth(8),
              3: FlexColumnWidth(25),
              4: FlexColumnWidth(25),
            },
            defaultVerticalAlignment: TableCellVerticalAlignment.top,
            children: [
              const TableRow(
                children: [
                  _Cell('STT', bold: true),
                  _Cell('Tên món', left: true, bold: true),
                  _Cell('SL', bold: true),
                  _Cell('Đơn giá', bold: true),
                  _Cell('Thành tiền', bold: true),
                ],
              ),
              for (var i = 0; i < receipt.lines.length; i++)
                TableRow(
                  children: [
                    _Cell('${i + 1}'),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 8,
                        horizontal: 2,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            receipt.lines[i].name,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          if (receipt.lines[i].options.isNotEmpty)
                            Text(
                              receipt.lines[i].options,
                              style: const TextStyle(fontSize: 9),
                            ),
                          if (receipt.lines[i].note?.trim().isNotEmpty == true)
                            Text(
                              'Ghi chú: ${receipt.lines[i].note}',
                              style: const TextStyle(fontSize: 9),
                            ),
                        ],
                      ),
                    ),
                    _Cell('${receipt.lines[i].quantity}'),
                    _Cell(formatVnd(receipt.lines[i].unitPrice)),
                    _Cell(formatVnd(receipt.lines[i].totalPrice)),
                  ],
                ),
            ],
          ),
          const Divider(height: 24, color: Colors.black54),
          for (final row in receipt.totals.entries)
            _Pair(row.key, formatVnd(row.value)),
          _Pair(
            'Tổng thanh toán',
            formatVnd(receipt.amounts.total),
            bold: true,
          ),
          if (receipt.payment.isNotEmpty) ...[
            const Divider(height: 24, color: Colors.black54),
            for (final row in receipt.payment.entries)
              _Pair(row.key, row.value),
          ],
          const Divider(height: 24, color: Colors.black54),
          const Text(
            'Cảm ơn quý khách!',
            textAlign: TextAlign.center,
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const Text(
            'Hẹn gặp lại tại AICOS Coffee.',
            textAlign: TextAlign.center,
          ),
        ],
      ),
    ),
  );
}

class _Cell extends StatelessWidget {
  const _Cell(this.text, {this.left = false, this.bold = false});
  final String text;
  final bool left, bold;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
    child: Text(
      text,
      textAlign: left ? TextAlign.left : TextAlign.right,
      style: TextStyle(
        fontSize: 9,
        fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
      ),
    ),
  );
}

class _Pair extends StatelessWidget {
  const _Pair(this.name, this.value, {this.bold = false});
  final String name, value;
  final bool bold;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 4,
          child: Text(
            name,
            style: TextStyle(
              fontSize: bold ? 13 : 10,
              fontWeight: bold ? FontWeight.w800 : FontWeight.w400,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          flex: 6,
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: bold ? 14 : 10,
              fontWeight: bold ? FontWeight.w800 : FontWeight.w400,
            ),
          ),
        ),
      ],
    ),
  );
}
