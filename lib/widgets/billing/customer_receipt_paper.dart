import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../models/customer_receipt.dart';
import '../../utils/brand_logo_picture.dart';
import '../../utils/display_formatters.dart';

/// On-screen preview of the K80 slip; it mirrors the layout of [CustomerReceipt.toHtml] so what staff see is what prints.
class CustomerReceiptPaper extends StatelessWidget {
  const CustomerReceiptPaper({required this.receipt, super.key});
  final CustomerReceipt receipt;

  static const _ink = Colors.black;

  @override
  Widget build(BuildContext context) {
    final paymentRows = receipt.payment.entries;
    final qr = receipt.bankQr;
    final store = receipt.store;
    final logo = brandLogoPicture(store.printableLogo);
    final tagline = store.tagline;
    return DefaultTextStyle(
      style: const TextStyle(
        fontFamily: 'BeVietnamPro',
        fontSize: 10,
        height: 1.45,
        color: _ink,
      ),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
        color: Colors.white,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (logo != null)
              Center(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Image.memory(
                    logo,
                    key: const Key('receipt-brand-logo'),
                    width: 76,
                    height: 76,
                    fit: BoxFit.contain,
                    gaplessPlayback: true,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
                ),
              ),
            Text(
              store.heading,
              key: const Key('receipt-heading'),
              textAlign: TextAlign.center,
              style: tagline == null
                  ? const TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 18,
                      letterSpacing: .5,
                      height: 1.25,
                    )
                  : const TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 26,
                      letterSpacing: 2,
                      height: 1.2,
                    ),
            ),
            if (tagline != null)
              Text(
                tagline,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 9, letterSpacing: 1),
              ),
            if (receipt.store.name != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  receipt.store.name!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
                ),
              ),
            if (receipt.store.address != null)
              Text(receipt.store.address!, textAlign: TextAlign.center),
            if (receipt.store.phone != null)
              Text(
                'Hotline: ${receipt.store.phone}',
                textAlign: TextAlign.center,
              ),
            const _DoubleRule(),
            Container(
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
              decoration: BoxDecoration(border: Border.all(width: 1.5)),
              child: Text(
                receipt.title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 11,
                ),
              ),
            ),
            if (receipt.testOutput)
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: Text(
                  'DỮ LIỆU KIỂM THỬ — KHÔNG THU TIỀN THẬT',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            const SizedBox(height: 8),
            for (final row in receipt.metadata.entries)
              _Pair(row.key, row.value, keyBold: true),
            const Divider(height: 22, color: Colors.black54),
            Table(
              columnWidths: const {
                0: FlexColumnWidth(8),
                1: FlexColumnWidth(36),
                2: FlexColumnWidth(8),
                3: FlexColumnWidth(24),
                4: FlexColumnWidth(24),
              },
              defaultVerticalAlignment: TableCellVerticalAlignment.top,
              border: const TableBorder(
                horizontalInside: BorderSide(color: Colors.black38),
                top: BorderSide(),
                bottom: BorderSide(),
              ),
              children: [
                const TableRow(
                  children: [
                    _Cell('STT', center: true, bold: true),
                    _Cell('Tên món', left: true, bold: true),
                    _Cell('SL', center: true, bold: true),
                    _Cell('Đơn giá', bold: true),
                    _Cell('Thành tiền', bold: true),
                  ],
                ),
                for (var i = 0; i < receipt.lines.length; i++)
                  TableRow(
                    children: [
                      _Cell('${i + 1}', center: true),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: 6,
                          horizontal: 2,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              receipt.lines[i].name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (receipt.lines[i].options.isNotEmpty)
                              Text(
                                receipt.lines[i].options,
                                style: const TextStyle(fontSize: 9),
                              ),
                            if (receipt.lines[i].note?.trim().isNotEmpty ==
                                true)
                              Text(
                                'Ghi chú: ${receipt.lines[i].note}',
                                style: const TextStyle(fontSize: 9),
                              ),
                          ],
                        ),
                      ),
                      _Cell('${receipt.lines[i].quantity}', center: true),
                      _Cell(formatVnd(receipt.lines[i].unitPrice)),
                      _Cell(formatVnd(receipt.lines[i].totalPrice)),
                    ],
                  ),
              ],
            ),
            const SizedBox(height: 8),
            for (final row in receipt.totals.entries)
              _Pair(row.key, formatVnd(row.value)),
            Container(
              margin: const EdgeInsets.only(top: 10),
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
              decoration: BoxDecoration(border: Border.all(width: 2)),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Expanded(
                    child: Text(
                      'Tổng thanh toán',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Text(
                        formatVnd(receipt.amounts.total),
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            for (final row in paymentRows) _Pair(row.key, row.value),
            if (receipt.staticQr case final String fixed)
              Container(
                margin: const EdgeInsets.only(top: 14),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  border: Border.all(width: 1.5, color: Colors.black87),
                ),
                child: Column(
                  children: [
                    const Text(
                      'CHUYỂN KHOẢN NHANH',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 11,
                        letterSpacing: .5,
                      ),
                    ),
                    const SizedBox(height: 8),
                    QrImageView(
                      data: fixed,
                      size: 150,
                      backgroundColor: Colors.white,
                      semanticsLabel:
                          'Mã QR chuyển khoản, khách tự nhập số tiền',
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Quét bằng ứng dụng ngân hàng · nhập số tiền `${formatVnd(receipt.amounts.total)}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 9),
                    ),
                    if (receipt.staticQrContent != null)
                      Text(
                        'Nội dung: `${receipt.staticQrContent}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    const Text(
                      'Thu ngân xác nhận sau khi nhận đủ tiền',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 9),
                    ),
                  ],
                ),
              ),
            if (qr != null)
              Container(
                margin: const EdgeInsets.only(top: 14),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  border: Border.all(width: 1.5, color: Colors.black87),
                ),
                child: Column(
                  children: [
                    const Text(
                      'QUÉT MÃ ĐỂ THANH TOÁN',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 11,
                        letterSpacing: .5,
                      ),
                    ),
                    const SizedBox(height: 8),
                    QrImageView(
                      data: qr,
                      size: 164,
                      backgroundColor: Colors.white,
                      semanticsLabel: 'Mã QR thanh toán qua ứng dụng ngân hàng',
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Quét bằng ứng dụng ngân hàng · ${formatVnd(receipt.amounts.total)}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 9),
                    ),
                    if (receipt.qrExpiryNote case final String note)
                      Text(
                        note,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                  ],
                ),
              ),
            const _DoubleRule(),
            const Text(
              'Cảm ơn quý khách!',
              textAlign: TextAlign.center,
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 11),
            ),
            Text(store.farewell, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}

class _DoubleRule extends StatelessWidget {
  const _DoubleRule();
  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.symmetric(vertical: 10),
    child: Column(
      children: [
        Divider(height: 3, thickness: 1, color: Colors.black),
        SizedBox(height: 2),
        Divider(height: 3, thickness: 1, color: Colors.black),
      ],
    ),
  );
}

class _Cell extends StatelessWidget {
  const _Cell(
    this.text, {
    this.left = false,
    this.center = false,
    this.bold = false,
  });
  final String text;
  final bool left, center, bold;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
    child: Text(
      text,
      textAlign: left
          ? TextAlign.left
          : center
          ? TextAlign.center
          : TextAlign.right,
      style: TextStyle(
        fontSize: 9,
        fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
      ),
    ),
  );
}

class _Pair extends StatelessWidget {
  const _Pair(this.name, this.value, {this.keyBold = false});
  final String name, value;
  final bool keyBold;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 4,
          child: Text(
            name,
            style: TextStyle(
              fontWeight: keyBold ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(flex: 6, child: Text(value, textAlign: TextAlign.right)),
      ],
    ),
  );
}
