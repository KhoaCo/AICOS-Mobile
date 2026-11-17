import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../services/session_estimate_document.dart';
import '../aicos_logo.dart';

/// Export only. A clipboard acknowledgement is never treated as a print result.
class SessionEstimateExport extends StatefulWidget {
  const SessionEstimateExport({required this.buildDocument, super.key});
  final SessionEstimateDocument Function() buildDocument;

  @override
  State<SessionEstimateExport> createState() => _SessionEstimateExportState();
}

class _SessionEstimateExportState extends State<SessionEstimateExport> {
  bool _busy = false;
  String? _message;

  Future<void> _copy() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final document = widget.buildDocument();
      final logo = await aicosLogoDataUri();
      await Clipboard.setData(
        ClipboardData(text: document.receipt.toHtml(logoDataUri: logo)),
      );
      if (mounted) {
        setState(
          () => _message =
              'Đã sao chép bản in HTML. Chưa gửi máy in và chưa ghi nhận in thành công.',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() => _message = 'Chưa xuất được bản in. Vui lòng thử lại.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      OutlinedButton.icon(
        onPressed: _busy ? null : _copy,
        icon: const Icon(Icons.copy_outlined, size: 18),
        label: Text(_busy ? 'Đang xuất…' : 'Sao chép bản in HTML'),
      ),
      if (_message != null)
        Text(
          _message!,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 11),
        ),
    ],
  );
}
