import 'package:flutter/material.dart';

import '../../models/main_operations.dart';
import '../../models/session_backend_bill.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';

/// The lines of the bill grouped by the order they were sent in: a heading (order code, its state as the Backend reports it, the time it
/// was created) and the lines under it (icon, name, options, note, quantity "x2", price). The bill carries no pictures, so each line has an
/// icon. When the order itself has not been read yet, only its code is shown: no state is guessed.
class OrderGroupCard extends StatelessWidget {
  const OrderGroupCard({
    required this.code,
    required this.lines,
    this.order,
    super.key,
  });
  final String code;
  final List<SessionBillReceiptLine> lines;

  /// The order, when it has been read (its state and time come from it).
  final MainOrder? order;

  /// Groups bill lines by order code, keeping the order in which the orders first appear.
  static Map<String, List<SessionBillReceiptLine>> group(
    List<SessionBillReceiptLine> lines,
  ) {
    final groups = <String, List<SessionBillReceiptLine>>{};
    for (final line in lines) {
      groups.putIfAbsent(line.orderCode, () => []).add(line);
    }
    return groups;
  }

  (Color, Color) _colors(String status) => switch (status) {
    'Preparing' => (const Color(0xFFE9E3FA), const Color(0xFF4B3A93)),
    'Ready' || 'Completed' => (AppColors.tertiaryFixed, AppColors.tertiary),
    'Cancelled' ||
    'NoShow' ||
    'Unfulfillable' => (AppColors.errorContainer, AppColors.onErrorContainer),
    _ => (AppColors.secondaryFixed, AppColors.onSecondaryContainer),
  };

  IconData _icon(String status) => switch (status) {
    'Preparing' => Icons.local_cafe_outlined,
    'Ready' || 'Completed' => Icons.check_circle_outline,
    'Cancelled' || 'NoShow' || 'Unfulfillable' => Icons.cancel_outlined,
    _ => Icons.task_alt_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final o = order;
    final (background, foreground) = _colors(o?.status ?? '');
    return Container(
      key: Key('order-group-$code'),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Icon(
                Icons.assignment_outlined,
                size: 18,
                color: AppColors.primary,
              ),
              Text(
                'Đơn $code',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                ),
              ),
              if (o != null) ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: background,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(_icon(o.status), size: 13, color: foreground),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          o.statusLabel,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: foreground,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  hourMinute(o.createdAt),
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
          for (final line in lines) _Line(line: line),
        ],
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.line});
  final SessionBillReceiptLine line;

  @override
  Widget build(BuildContext context) => Padding(
    key: Key('bill-line-${line.orderCode}-${line.name}'),
    padding: const EdgeInsets.only(top: 10),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: AppColors.primaryFixed,
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Icon(
            Icons.local_cafe_outlined,
            color: AppColors.primary,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                line.name,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              if (line.options.isNotEmpty)
                Text(
                  line.options,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
              if (line.note != null && line.note!.isNotEmpty)
                Text(
                  'Ghi chú: ${line.note}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Text(
          'x${line.quantity}',
          key: Key('bill-line-qty-${line.orderCode}-${line.name}'),
          style: const TextStyle(color: AppColors.onSurfaceVariant),
        ),
        const SizedBox(width: 12),
        Text(
          formatVnd(line.total),
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ],
    ),
  );
}
