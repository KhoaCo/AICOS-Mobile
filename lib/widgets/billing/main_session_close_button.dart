import 'package:flutter/material.dart';

import '../../models/authentication_models.dart';

/// Closing a settled sitting is separate from payment and from cleaning the table.
class MainSessionCloseButton extends StatefulWidget {
  const MainSessionCloseButton({
    required this.due,
    required this.onClose,
    this.blockedReason,
    super.key,
  });

  final int? due;
  final Future<void> Function() onClose;
  final String? blockedReason;

  @override
  State<MainSessionCloseButton> createState() => _MainSessionCloseButtonState();
}

class _MainSessionCloseButtonState extends State<MainSessionCloseButton> {
  bool _busy = false;

  Future<void> _close() async {
    if (_busy) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Kết thúc phiên phục vụ?'),
        content: const Text(
          'Chỉ kết thúc khi không còn tiền chưa thanh toán. '
          'Thao tác này không thu tiền và không xác nhận đã dọn bàn.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Quay lại'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Kết thúc phiên'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted || _busy) return;
    setState(() => _busy = true);
    try {
      await widget.onClose();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Đã kết thúc phiên phục vụ.')),
        );
      }
    } on SessionExpiredException {
      if (mounted) {
        Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is AuthenticationException
                  ? error.message
                  : 'Chưa xác nhận kết thúc phiên. Vui lòng tải lại.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      OutlinedButton.icon(
        onPressed: !_busy && widget.due == 0 && widget.blockedReason == null
            ? _close
            : null,
        icon: const Icon(Icons.stop_circle_outlined),
        label: Text(
          _busy ? 'Đang kiểm tra phiên...' : 'Kết thúc phiên phục vụ',
        ),
      ),
      if (widget.blockedReason != null)
        Text(widget.blockedReason!, style: const TextStyle(fontSize: 11)),
      if (widget.due != 0 && widget.blockedReason == null)
        const Text(
          'Cần thanh toán đủ các lượt gọi món trước khi kết thúc phiên.',
        ),
    ],
  );
}
