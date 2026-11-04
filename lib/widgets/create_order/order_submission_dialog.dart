import 'package:flutter/material.dart';

import '../../models/order_creation_models.dart';
import '../../theme/app_theme.dart';

enum _SubmissionState { loading, success, failure }

class OrderSubmissionDialog extends StatefulWidget {
  const OrderSubmissionDialog({
    required this.submit,
    required this.onViewDetails,
    required this.onBackToTables,
    required this.onCloseFailure,
    super.key,
  });

  final Future<OrderSubmissionResult> Function() submit;
  final ValueChanged<OrderSubmissionResult> onViewDetails;
  final ValueChanged<OrderSubmissionResult> onBackToTables;
  final VoidCallback onCloseFailure;

  @override
  State<OrderSubmissionDialog> createState() => _OrderSubmissionDialogState();
}

class _OrderSubmissionDialogState extends State<OrderSubmissionDialog> {
  var _state = _SubmissionState.loading;
  OrderSubmissionResult? _result;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _submit());
  }

  Future<void> _submit() async {
    if (!mounted) return;
    setState(() {
      _state = _SubmissionState.loading;
      _error = null;
    });
    try {
      final result = await widget.submit();
      if (!mounted) return;
      setState(() {
        _result = result;
        _state = _SubmissionState.success;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _state = _SubmissionState.failure;
      });
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    child: Dialog(
      insetPadding: const EdgeInsets.all(18),
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 340),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 180),
          child: switch (_state) {
            _SubmissionState.loading => const _LoadingState(),
            _SubmissionState.success => _SuccessState(
              result: _result!,
              onViewDetails: () => widget.onViewDetails(_result!),
              onBackToTables: () => widget.onBackToTables(_result!),
            ),
            _SubmissionState.failure => _FailureState(
              message: _error ?? 'Không thể gửi đơn đến Bar.',
              onRetry: _submit,
              onClose: widget.onCloseFailure,
            ),
          },
        ),
      ),
    ),
  );
}

class _LoadingState extends StatelessWidget {
  const _LoadingState();

  @override
  Widget build(BuildContext context) => const Padding(
    key: ValueKey('submission-loading'),
    padding: EdgeInsets.all(28),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 56,
          height: 56,
          child: CircularProgressIndicator(strokeWidth: 4),
        ),
        SizedBox(height: 18),
        Text(
          'Đang gửi order đến Bar...',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppColors.primary,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
        SizedBox(height: 6),
        Text(
          'Đang đồng bộ dữ liệu vào hệ thống KDS pha chế',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.onSurfaceVariant, fontSize: 10),
        ),
      ],
    ),
  );
}

class _SuccessState extends StatelessWidget {
  const _SuccessState({
    required this.result,
    required this.onViewDetails,
    required this.onBackToTables,
  });
  final OrderSubmissionResult result;
  final VoidCallback onViewDetails;
  final VoidCallback onBackToTables;

  @override
  Widget build(BuildContext context) => Padding(
    key: const ValueKey('submission-success'),
    padding: const EdgeInsets.all(22),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const CircleAvatar(
          radius: 32,
          backgroundColor: AppColors.tertiaryFixed,
          child: Icon(Icons.check_circle, color: AppColors.tertiary, size: 40),
        ),
        const SizedBox(height: 12),
        const Text(
          'Đã tạo đơn thành công!',
          style: TextStyle(
            color: AppColors.primary,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 5),
        if (result.message != null)
          Text(result.message!, textAlign: TextAlign.center)
        else
          Text.rich(
            TextSpan(
              children: [
                const TextSpan(text: 'Đơn hàng '),
                TextSpan(
                  text: result.orderCode,
                  style: const TextStyle(
                    color: AppColors.primary,
                    fontFamily: 'SpaceGrotesk',
                    fontWeight: FontWeight.w700,
                  ),
                ),
                TextSpan(
                  text:
                      ' cho bàn ${result.tableCode} đã được chuyển đến Quầy Bar.',
                ),
              ],
            ),
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.onSurfaceVariant,
              fontSize: 10,
              height: 1.45,
            ),
          ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: AppColors.surfaceContainerLow,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.surfaceContainerHighest),
          ),
          child: Column(
            children: [
              _StatusLine(
                label: result.orderStatus == null
                    ? 'Trạng thái Bar:'
                    : 'Trạng thái đơn:',
                value: result.orderStatus ?? 'Chờ Bar',
                valueColor: AppColors.secondary,
              ),
              const SizedBox(height: 5),
              _StatusLine(
                label: result.paymentStatus == null
                    ? 'Trạng thái bill:'
                    : 'Thanh toán:',
                value: result.paymentStatus ?? 'Chưa phát hành',
                valueColor: AppColors.outline,
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: onViewDetails,
            child: const Text('Xem chi tiết bàn'),
          ),
        ),
        const SizedBox(height: 7),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton(
            onPressed: onBackToTables,
            child: const Text('Quay về Sơ đồ bàn'),
          ),
        ),
      ],
    ),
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
  Widget build(BuildContext context) => Padding(
    key: const ValueKey('submission-failure'),
    padding: const EdgeInsets.all(22),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const CircleAvatar(
          radius: 32,
          backgroundColor: AppColors.errorContainer,
          child: Icon(Icons.error, color: AppColors.error, size: 40),
        ),
        const SizedBox(height: 12),
        const Text(
          'Gửi đơn thất bại',
          style: TextStyle(
            color: AppColors.error,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          '$message\nGiỏ hàng vẫn được lưu giữ an toàn.',
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: AppColors.onSurfaceVariant,
            fontSize: 10,
            height: 1.45,
          ),
        ),
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: onRetry,
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            child: const Text('Thử gửi lại ngay'),
          ),
        ),
        const SizedBox(height: 7),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton(
            onPressed: onClose,
            child: const Text('Đóng & kiểm tra giỏ'),
          ),
        ),
      ],
    ),
  );
}

class _StatusLine extends StatelessWidget {
  const _StatusLine({
    required this.label,
    required this.value,
    required this.valueColor,
  });
  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(
          label,
          style: const TextStyle(
            color: AppColors.onSurfaceVariant,
            fontSize: 9,
          ),
        ),
      ),
      Text(
        value,
        style: TextStyle(
          color: valueColor,
          fontSize: 9,
          fontWeight: FontWeight.w700,
        ),
      ),
    ],
  );
}
