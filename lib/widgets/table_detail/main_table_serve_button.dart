import 'package:flutter/material.dart';

import '../../models/authentication_models.dart';

class MainTableServeButton extends StatefulWidget {
  const MainTableServeButton({
    required this.orderCode,
    required this.onConfirm,
    super.key,
  });
  final String orderCode;
  final Future<void> Function() onConfirm;
  @override
  State<MainTableServeButton> createState() => _MainTableServeButtonState();
}

class _MainTableServeButtonState extends State<MainTableServeButton> {
  bool _busy = false;
  Future<void> _serve() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Xác nhận đã phục vụ?'),
          content: Text(
            'Xác nhận đã giao đủ món của ${widget.orderCode} cho khách?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Quay lại'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Đã phục vụ'),
            ),
          ],
        ),
      );
      if (confirm != true || !mounted) return;
      await widget.onConfirm();
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Đã xác nhận phục vụ.')));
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
                  : 'Chưa xác nhận được kết quả. Tải lại trước khi thử tiếp.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    onPressed: _busy ? null : _serve,
    icon: const Icon(Icons.room_service_outlined, size: 18),
    label: Text(_busy ? 'Đang xác nhận…' : 'Xác nhận đã phục vụ'),
  );
}
