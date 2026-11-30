import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../models/authentication_models.dart';
import '../../models/customer_receipt.dart';
import '../../services/customer_receipt_printer.dart';
import '../aicos_logo.dart';
import 'customer_receipt_paper.dart';

class CustomerReceiptPreview extends StatefulWidget {
  const CustomerReceiptPreview({
    required this.loadReceipt,
    this.onCreateQr,
    super.key,
  });
  final Future<CustomerReceipt> Function() loadReceipt;

  /// Cashier action that creates the payment QR; the slip is then reloaded so the QR prints on it.
  final Future<void> Function()? onCreateQr;
  @override
  State<CustomerReceiptPreview> createState() => _CustomerReceiptPreviewState();
}

class _CustomerReceiptPreviewState extends State<CustomerReceiptPreview> {
  CustomerReceipt? _receipt;
  String? _error, _message;
  bool _busy = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  Future<void> _load() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
      _message = null;
    });
    try {
      final data = await widget.loadReceipt();
      if (mounted) setState(() => _receipt = data);
    } on SessionExpiredException {
      if (mounted) {
        Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _receipt = null;
          _error = 'Chưa xác minh đủ dữ liệu hóa đơn. Vui lòng thử lại.';
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _createQr() async {
    if (_busy || widget.onCreateQr == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Tạo QR thanh toán?'),
        content: const Text(
          'Hóa đơn sẽ được chốt và QR payOS có hiệu lực khoảng 15 phút. Trong lúc QR còn chờ, quầy chưa thu tiền mặt được; nếu khách trả tiền mặt, bấm "Hủy QR, thu tiền mặt" ở màn Thanh toán QR.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Không tạo'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Tạo QR'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await widget.onCreateQr!();
    } on SessionExpiredException {
      if (mounted) {
        Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
      }
      return;
    } catch (error) {
      if (mounted) {
        setState(
          () => _message = error is AuthenticationException
              ? error.message
              : 'Chưa tạo được QR. Kiểm tra trạng thái hóa đơn rồi thử lại.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    if (mounted) await _load();
  }

  Future<void> _export({required bool print}) async {
    if (_busy) return;
    var revalidated = false;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final fresh = await widget.loadReceipt();
      revalidated = true;
      final logo = await aicosLogoDataUri();
      if (!mounted) return;
      setState(() => _receipt = fresh);
      final html = fresh.toHtml(logoDataUri: logo);
      if (print) {
        await CustomerReceiptPrinter.printHtml(html);
      } else {
        await Clipboard.setData(ClipboardData(text: html));
      }
      if (mounted) {
        setState(
          () => _message = print
              ? 'Đã mở hộp thoại in Android. Chưa xác nhận đã in từ thiết bị.'
              : 'Đã sao chép HTML K80. Chưa gửi máy in.',
        );
      }
    } on SessionExpiredException {
      if (mounted) {
        Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
      }
    } on MissingPluginException {
      if (mounted) {
        setState(
          () => _message =
              'Bản ứng dụng này chưa có adapter in. Cài lại bản mới hoặc sao chép HTML.',
        );
      }
    } on UnsupportedError {
      if (mounted) {
        setState(
          () => _message =
              'Chưa có adapter in trên nền tảng này. Có thể sao chép HTML.',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          if (!revalidated) {
            _receipt = null;
            _error = 'Chưa xác minh lại được hóa đơn. Vui lòng tải lại.';
          } else {
            _message =
                'Chưa in/xuất được hóa đơn. Kiểm tra kết nối, dữ liệu hoặc máy in rồi thử lại.';
          }
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Text(
            _receipt?.paid == true
                ? 'Xem trước hóa đơn K80'
                : 'Xem trước tạm tính',
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        if (_busy) const LinearProgressIndicator(),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                if (_error != null) ...[
                  Text(_error!),
                  TextButton(
                    onPressed: _busy ? null : _load,
                    child: const Text('Thử lại'),
                  ),
                ],
                if (_receipt != null)
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 336),
                      child: CustomerReceiptPaper(receipt: _receipt!),
                    ),
                  ),
                if (_message != null)
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(_message!, textAlign: TextAlign.center),
                  ),
                const Padding(
                  padding: EdgeInsets.only(top: 12),
                  child: Text(
                    'Khổ K80 · Bản in đơn sắc. In/xuất không phát sinh thanh toán.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 11),
                  ),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _busy ? null : () => Navigator.pop(context),
                      child: const Text('Quay lại'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _busy || _receipt == null
                          ? null
                          : () => _export(print: true),
                      icon: const Icon(Icons.print_outlined),
                      label: const Text('In hóa đơn'),
                    ),
                  ),
                ],
              ),
              if (widget.onCreateQr != null &&
                  _receipt != null &&
                  !_receipt!.paid &&
                  _receipt!.bankQr == null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: OutlinedButton.icon(
                    onPressed: _busy ? null : _createQr,
                    icon: const Icon(Icons.qr_code_2),
                    label: const Text('Tạo QR thanh toán để in'),
                  ),
                ),
              TextButton(
                onPressed: _busy || _receipt == null
                    ? null
                    : () => _export(print: false),
                child: const Text('Sao chép bản in HTML'),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
