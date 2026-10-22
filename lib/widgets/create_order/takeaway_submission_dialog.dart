import 'package:flutter/material.dart';

import '../../models/takeaway_order.dart';
import '../../theme/app_theme.dart';

enum _TakeawaySubmissionState { loading, success, failure }

class TakeawaySubmissionDialog extends StatefulWidget {
  const TakeawaySubmissionDialog({
    required this.submit,
    required this.onCompleted,
    required this.onCloseFailure,
    super.key,
  });

  final Future<TakeawayOrder> Function() submit;
  final ValueChanged<TakeawayOrder> onCompleted;
  final VoidCallback onCloseFailure;

  @override
  State<TakeawaySubmissionDialog> createState() =>
      _TakeawaySubmissionDialogState();
}

class _TakeawaySubmissionDialogState extends State<TakeawaySubmissionDialog> {
  var _state = _TakeawaySubmissionState.loading;
  TakeawayOrder? _order;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _submit());
  }

  Future<void> _submit() async {
    setState(() {
      _state = _TakeawaySubmissionState.loading;
      _error = null;
    });
    try {
      final order = await widget.submit();
      if (!mounted) return;
      setState(() {
        _order = order;
        _state = _TakeawaySubmissionState.success;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _state = _TakeawaySubmissionState.failure;
      });
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    child: AlertDialog(
      content: switch (_state) {
        _TakeawaySubmissionState.loading => const _LoadingState(),
        _TakeawaySubmissionState.success => _SuccessState(
          order: _order!,
          onCompleted: () => widget.onCompleted(_order!),
        ),
        _TakeawaySubmissionState.failure => _FailureState(
          message: _error ?? 'Không thể tạo đơn mang về.',
          onRetry: _submit,
          onClose: widget.onCloseFailure,
        ),
      },
    ),
  );
}

class _LoadingState extends StatelessWidget {
  const _LoadingState();

  @override
  Widget build(BuildContext context) => const Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      CircularProgressIndicator(),
      SizedBox(height: 16),
      Text(
        'Đang gửi đơn mang về đến Bar...',
        textAlign: TextAlign.center,
        style: TextStyle(fontWeight: FontWeight.w700),
      ),
    ],
  );
}

class _SuccessState extends StatelessWidget {
  const _SuccessState({required this.order, required this.onCompleted});

  final TakeawayOrder order;
  final VoidCallback onCompleted;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      const CircleAvatar(
        radius: 30,
        backgroundColor: AppColors.tertiaryFixed,
        child: Icon(Icons.takeout_dining, color: AppColors.tertiary, size: 34),
      ),
      const SizedBox(height: 12),
      const Text(
        'Đã tạo đơn mang về!',
        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 6),
      Text(
        '${order.code} · Mã nhận ${order.pickupCode}',
        style: const TextStyle(
          color: AppColors.primary,
          fontFamily: 'SpaceGrotesk',
          fontWeight: FontWeight.w700,
        ),
      ),
      const SizedBox(height: 4),
      const Text(
        'Trạng thái: Chờ Bar · Khách nhận tại quầy',
        textAlign: TextAlign.center,
        style: TextStyle(color: AppColors.onSurfaceVariant, fontSize: 10),
      ),
      const SizedBox(height: 14),
      SizedBox(
        width: double.infinity,
        child: FilledButton(
          onPressed: onCompleted,
          child: const Text('Về danh sách mang về'),
        ),
      ),
    ],
  );
}

class _FailureState extends StatelessWidget {
  const _FailureState({
    required this.message,
    required this.onRetry,
    required this.onClose,
  });

  final String message;
  final VoidCallback onRetry;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      const Icon(Icons.error_outline, color: AppColors.error, size: 42),
      const SizedBox(height: 10),
      Text(message, textAlign: TextAlign.center),
      const SizedBox(height: 12),
      Row(
        children: [
          Expanded(
            child: OutlinedButton(
              onPressed: onClose,
              child: const Text('Đóng'),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: FilledButton(
              onPressed: onRetry,
              child: const Text('Thử lại'),
            ),
          ),
        ],
      ),
    ],
  );
}
