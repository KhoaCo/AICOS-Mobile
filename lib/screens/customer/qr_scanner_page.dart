import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../repositories/customer/table_qr_content.dart';
import '../../theme/app_theme.dart';

/// Opens the camera and returns the text of the first QR code that is a table QR code of AICOS, or null when the guest backs out
/// or chooses to type the code instead. Anything else the camera sees (a poster, a Wi-Fi code) is ignored with a hint.
Future<String?> openQrScannerPage(BuildContext context) =>
    Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => const QrScannerPage(),
        fullscreenDialog: true,
      ),
    );

class QrScannerPage extends StatefulWidget {
  const QrScannerPage({super.key});

  @override
  State<QrScannerPage> createState() => _QrScannerPageState();
}

class _QrScannerPageState extends State<QrScannerPage> {
  final _controller = MobileScannerController(
    formats: const [BarcodeFormat.qrCode],
    detectionSpeed: DetectionSpeed.noDuplicates,
  );
  var _done = false;
  var _other = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_done) return;
    for (final barcode in capture.barcodes) {
      final raw = barcode.rawValue;
      if (TableQrContent.parse(raw) != null) {
        _done = true;
        Navigator.of(context).pop(raw);
        return;
      }
    }
    if (!_other && capture.barcodes.isNotEmpty) {
      setState(() => _other = true);
    }
  }

  Widget _error(BuildContext context, MobileScannerException error) {
    final denied = error.errorCode == MobileScannerErrorCode.permissionDenied;
    return ColoredBox(
      color: Colors.black,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.no_photography_outlined,
                color: Colors.white70,
                size: 44,
              ),
              const SizedBox(height: 12),
              Text(
                denied
                    ? 'Ứng dụng chưa được cấp quyền dùng camera. Bạn có thể bật quyền camera trong Cài đặt, hoặc nhập mã trên bàn bằng tay.'
                    : 'Không mở được camera trên máy này. Bạn vẫn có thể nhập mã trên bàn bằng tay.',
                key: const ValueKey('scanner-error'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                key: const ValueKey('scanner-type-instead'),
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Nhập mã bằng tay'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    appBar: AppBar(
      backgroundColor: Colors.black,
      foregroundColor: Colors.white,
      title: const Text('Quét mã QR trên bàn'),
      actions: [
        IconButton(
          tooltip: 'Bật/tắt đèn',
          onPressed: () => _controller.toggleTorch(),
          icon: const Icon(Icons.flashlight_on_outlined),
        ),
      ],
    ),
    body: Stack(
      fit: StackFit.expand,
      children: [
        MobileScanner(
          controller: _controller,
          onDetect: _onDetect,
          errorBuilder: _error,
        ),
        IgnorePointer(
          child: Center(
            child: Container(
              width: 240,
              height: 240,
              decoration: BoxDecoration(
                border: Border.all(color: Colors.white, width: 3),
                borderRadius: BorderRadius.circular(18),
              ),
            ),
          ),
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: SafeArea(
            child: Container(
              margin: const EdgeInsets.all(16),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.black54,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                _other
                    ? 'Đây không phải mã QR của bàn AICOS. Hãy quét mã dán trên bàn.'
                    : 'Đưa mã QR trên bàn vào khung để mở phiên gọi món.',
                key: const ValueKey('scanner-hint'),
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: _other ? AppColors.secondaryFixed : Colors.white,
                  fontSize: 13,
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
