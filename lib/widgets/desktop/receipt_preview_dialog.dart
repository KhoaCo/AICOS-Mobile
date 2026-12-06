import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../../desktop/receipts/desktop_receipt_printer.dart';
import '../../desktop/receipts/receipt_files.dart';
import '../../desktop/receipts/receipt_pdf.dart';
import '../../models/authentication_models.dart';
import '../../models/customer_receipt.dart';
import '../../theme/app_theme.dart';
import '../aicos_logo.dart';
import '../billing/customer_receipt_paper.dart';
import 'desktop_state_views.dart';

/// Opens the K80 preview of a bill (an estimate, or the paid invoice). The receipt is loaded from the Backend when the dialog opens and
/// again when the cashier copies, prints or saves it as a PDF, so what leaves the screen is what the Backend says now. Previewing, copying,
/// printing and saving never change a Bill, a payment or a print status.
Future<void> showReceiptPreview(
  BuildContext context, {
  required Future<CustomerReceipt> Function() load,
  required DesktopReceiptPrinter printer,
  required ReceiptFileSaver files,
}) => showDialog<void>(
  context: context,
  builder: (_) => _ReceiptDialog(load: load, printer: printer, files: files),
);

class _ReceiptDialog extends StatefulWidget {
  const _ReceiptDialog({
    required this.load,
    required this.printer,
    required this.files,
  });
  final Future<CustomerReceipt> Function() load;
  final DesktopReceiptPrinter printer;
  final ReceiptFileSaver files;

  @override
  State<_ReceiptDialog> createState() => _ReceiptDialogState();
}

class _ReceiptDialogState extends State<_ReceiptDialog> {
  CustomerReceipt? _receipt;
  final _paper = GlobalKey();
  String? _error, _message;
  bool _busy = true;

  @override
  void initState() {
    super.initState();
    _read();
  }

  Future<CustomerReceipt?> _fetch() async {
    try {
      return (await widget.load()).asBill();
    } on SessionExpiredException {
      if (mounted) Navigator.pop(context);
      rethrow;
    } catch (e) {
      if (mounted) {
        setState(() {
          _receipt = null;
          _error = e is AuthenticationException
              ? e.message
              : 'Chưa xác minh đủ dữ liệu hóa đơn. Thử lại.';
        });
      }
      return null;
    }
  }

  Future<void> _read() async {
    setState(() {
      _busy = true;
      _error = null;
      _message = null;
    });
    try {
      final r = await _fetch();
      if (mounted && r != null) setState(() => _receipt = r);
    } on SessionExpiredException {
      return;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Reads the receipt again, then hands it (and its HTML) to [action]; what [action] returns is shown under the receipt.
  Future<void> _export(
    Future<String> Function(CustomerReceipt receipt, String html) action,
  ) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final fresh = await _fetch();
      if (fresh == null) return;
      final logo = await aicosLogoDataUri();
      if (!mounted) return;
      setState(() => _receipt = fresh);
      final message = await action(fresh, fresh.toHtml(logoDataUri: logo));
      if (mounted) setState(() => _message = message);
    } on SessionExpiredException {
      return;
    } catch (_) {
      if (mounted) {
        setState(() => _message = 'Chưa thực hiện được. Thử lại.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Saves the receipt as the picture of the preview in a PDF (80 mm wide) and says where it went.
  Future<String> _pdf(CustomerReceipt receipt, String _) async {
    try {
      // The preview shows the fresh receipt once the next frame is painted.
      await WidgetsBinding.instance.endOfFrame;
      final boundary =
          _paper.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) throw StateError('The preview is not on screen.');
      final image = await boundary.toImage(pixelRatio: 3);
      final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      if (data == null) throw StateError('The preview could not be drawn.');
      final bytes = receiptPdf(
        rgb: rgbaOnWhite(data.buffer.asUint8List()),
        width: image.width,
        height: image.height,
      );
      final t = receipt.printedAt;
      String two(int n) => n.toString().padLeft(2, '0');
      final name =
          '${receipt.paid ? 'hoa-don' : 'tam-tinh'}_${t.year}${two(t.month)}${two(t.day)}-${two(t.hour)}${two(t.minute)}${two(t.second)}';
      return 'Đã lưu PDF: ${await widget.files.savePdf(name, bytes)}';
    } on SessionExpiredException {
      rethrow;
    } catch (_) {
      return 'Chưa lưu được PDF. Kiểm tra thư mục Tài liệu rồi thử lại.';
    }
  }

  Future<String> _copy(CustomerReceipt receipt, String html) async {
    await Clipboard.setData(ClipboardData(text: html));
    return 'Đã sao chép HTML K80. Chưa gửi máy in.';
  }

  /// "In": to the receipt printer when this build has one; otherwise the receipt comes out as a PDF file, so pressing it always gives
  /// the cashier something to open or print from.
  Future<String> _print(CustomerReceipt receipt, String html) async {
    final outcome = await widget.printer.printHtml(html);
    return switch (outcome) {
      PrintOutcome.unavailable => _pdf(receipt, html),
      PrintOutcome.handedOff =>
        'Đã chuyển cho ${widget.printer.name}. Chưa xác nhận giấy đã in: kiểm tra tại máy in.',
    };
  }

  @override
  Widget build(BuildContext context) => Dialog(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 420, maxHeight: 720),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
            child: Text(
              'Xem trước bill',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
          ),
          if (_busy) const LinearProgressIndicator(),
          Flexible(
            child: Scrollbar(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    if (_error != null) ...[
                      DesktopBanner(
                        key: const Key('receipt-error'),
                        message: _error!,
                        isError: true,
                      ),
                      TextButton(
                        onPressed: _busy ? null : _read,
                        child: const Text('Thử lại'),
                      ),
                    ],
                    if (_receipt != null)
                      Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 336),
                          child: RepaintBoundary(
                            key: _paper,
                            child: CustomerReceiptPaper(receipt: _receipt!),
                          ),
                        ),
                      ),
                    if (_message != null)
                      Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text(
                          _message!,
                          key: const Key('receipt-message'),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Text(
                        'Khổ K80 · bản in đơn sắc. Xem, sao chép hoặc in không phát sinh thanh toán và không đổi trạng thái bill.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 11,
                          color: AppColors.outline,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
            child: Wrap(
              spacing: 8,
              runSpacing: 6,
              alignment: WrapAlignment.end,
              children: [
                TextButton(
                  key: const Key('receipt-close'),
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Đóng'),
                ),
                OutlinedButton(
                  key: const Key('receipt-copy'),
                  onPressed: _busy || _receipt == null
                      ? null
                      : () => _export(_copy),
                  child: const Text('Sao chép HTML'),
                ),
                OutlinedButton(
                  key: const Key('receipt-pdf'),
                  onPressed: _busy || _receipt == null
                      ? null
                      : () => _export(_pdf),
                  child: const Text('Lưu PDF'),
                ),
                FilledButton.icon(
                  key: const Key('receipt-print'),
                  onPressed: _busy || _receipt == null
                      ? null
                      : () => _export(_print),
                  icon: const Icon(Icons.print_outlined),
                  label: const Text('In'),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
