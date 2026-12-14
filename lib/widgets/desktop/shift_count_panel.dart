import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../desktop/desktop_cashier_controller.dart';
import '../../models/main_operations.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import 'desktop_state_views.dart';
import 'money_dialogs.dart' show maxCashVnd;

/// The right side of "Ca hiện tại": who opened the shift and when, then the cash count: the cashier types what is really in the drawer,
/// sees the difference from what the Backend expects, and closes the shift. The close goes through the same journaled command as before
/// (`closeShift`), after one more question that shows the counted amount and the difference. [countFocus] lets the "Kiểm đếm & Kết ca"
/// button of the page jump to the field.
class ShiftCountPanel extends StatefulWidget {
  const ShiftCountPanel({
    required this.controller,
    required this.shift,
    required this.countFocus,
    super.key,
  });
  final DesktopCashierController controller;
  final JsonObject shift;
  final FocusNode countFocus;

  @override
  State<ShiftCountPanel> createState() => _ShiftCountPanelState();
}

class _ShiftCountPanelState extends State<ShiftCountPanel> {
  final _cash = TextEditingController();
  final _note = TextEditingController();

  @override
  void dispose() {
    _cash.dispose();
    _note.dispose();
    super.dispose();
  }

  int? get _counted => _cash.text.isEmpty ? null : int.tryParse(_cash.text);
  int get _expected {
    final value = widget.shift['expectedCash'];
    return value is num ? value.toInt() : 0;
  }

  bool get _valid => _counted != null && _counted! <= maxCashVnd;

  Future<void> _close() async {
    final counted = _counted;
    if (counted == null || !_valid) return;
    final difference = counted - _expected;
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Kết ca ${widget.shift['code'] ?? ''}?'),
        content: Text(
          'Tiền kiểm đếm ${formatVnd(counted)}, dự kiến ${formatVnd(_expected)}'
          '${difference == 0 ? ': khớp.' : ', chênh lệch ${difference > 0 ? '+' : '-'}${formatVnd(difference.abs())}.'}'
          ' hệ thống ghi nhận số kiểm đếm này.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Quay lại'),
          ),
          FilledButton(
            key: const Key('count-confirm-yes'),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Kết ca'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await widget.controller.payments.closeShift(
      widget.shift,
      counted,
      _note.text,
    );
  }

  @override
  Widget build(BuildContext context) {
    final shift = widget.shift;
    final payments = widget.controller.payments;
    final opened = DateTime.tryParse('${shift['openedAtUtc']}')?.toLocal();
    final counted = _counted;
    final difference = counted == null ? null : counted - _expected;
    final reconcile = shift['needsReconciliation'] == true;
    final canClose = shift['canClose'] == true && !reconcile;
    Widget info(String label, String value, {Key? key}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 92,
            child: Text(
              label,
              style: const TextStyle(color: AppColors.onSurfaceVariant),
            ),
          ),
          Expanded(
            child: SelectableText(
              value,
              key: key,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Thông tin ca đang mở',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
            ),
            const DesktopChip(
              'Đang mở',
              key: Key('count-state'),
              color: AppColors.tertiaryFixed,
              onColor: AppColors.tertiary,
            ),
          ],
        ),
        const SizedBox(height: 8),
        info('Mã ca:', '${shift['code'] ?? ''}', key: const Key('count-code')),
        info(
          'Thu ngân:',
          '${shift['cashierName'] ?? 'Chưa xác minh tên'}',
          key: const Key('count-cashier'),
        ),
        info(
          'Giờ mở ca:',
          opened == null ? 'chưa rõ' : mainTime(opened),
          key: const Key('count-opened'),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.primaryFixed.withValues(alpha: .55),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Kiểm đếm két tiền mặt',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              TextField(
                key: const Key('count-cash'),
                controller: _cash,
                focusNode: widget.countFocus,
                enabled: payments.enabled,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  labelText: 'Tiền mặt thực tế (VND)',
                  isDense: true,
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  const Expanded(child: Text('Dự kiến trong két:')),
                  Text(
                    formatVnd(_expected),
                    key: const Key('count-expected'),
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  const Expanded(child: Text('Chênh lệch:')),
                  Text(
                    difference == null
                        ? '—'
                        : difference == 0
                        ? '0đ'
                        : '${difference > 0 ? '+' : '-'}${formatVnd(difference.abs())}',
                    key: const Key('count-difference'),
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: difference == null
                          ? AppColors.onSurfaceVariant
                          : difference == 0
                          ? AppColors.tertiary
                          : AppColors.error,
                    ),
                  ),
                ],
              ),
              if (counted != null && counted > maxCashVnd)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    'Tối đa ${formatVnd(maxCashVnd)}.',
                    key: const Key('count-too-big'),
                    style: const TextStyle(color: AppColors.error),
                  ),
                ),
              const SizedBox(height: 10),
              TextField(
                key: const Key('count-note'),
                controller: _note,
                enabled: payments.enabled,
                maxLength: 200,
                decoration: const InputDecoration(
                  labelText: 'Ghi chú (không bắt buộc)',
                  isDense: true,
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'QR được báo cáo riêng, không cộng két',
          key: Key('count-qr-note'),
          style: TextStyle(fontSize: 12, color: AppColors.outline),
        ),
        if (reconcile)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text(
              'Ca có khoản thanh toán cần đối soát nên chưa kết ca được.',
              key: Key('shifts-reconcile'),
              style: TextStyle(color: AppColors.error),
            ),
          ),
        const SizedBox(height: 10),
        if (!payments.enabled)
          const Text(
            'Mở, kết ca và đếm tiền chưa được bật trên Windows cho bản này; dùng app điện thoại.',
            key: Key('shift-disabled'),
            style: TextStyle(fontSize: 12, color: AppColors.outline),
          )
        else ...[
          if (payments.shiftProblem != null)
            DesktopBanner(
              message: payments.shiftProblem!,
              isError: true,
              onClose: payments.dismissShift,
            ),
          if (payments.shiftNotice != null)
            DesktopBanner(
              message: payments.shiftNotice!,
              onClose: payments.dismissShift,
            ),
          if (payments.shiftUncertain)
            FilledButton(
              key: const Key('shift-retry'),
              onPressed: payments.shiftBusy ? null : payments.retryShift,
              child: const Text('Gửi lại đúng yêu cầu ca cũ'),
            )
          else
            FilledButton(
              key: const Key('count-confirm'),
              onPressed: canClose && _valid && !payments.shiftBusy
                  ? _close
                  : null,
              child: const Text('Xác nhận kết ca'),
            ),
        ],
      ],
    );
  }
}
