import 'package:flutter/material.dart';

import '../../models/main_operations.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import 'desktop_state_views.dart';

/// One order the session already has: what is in it and where it is in the Bar (a line with a step each, joined by a bar that is
/// filled up to the step reached, and the time of each step the Backend gives). Read only; an order is cancelled or handed over from
/// the table detail.
class SentOrderCard extends StatelessWidget {
  const SentOrderCard({required this.order, super.key});
  final MainOrder order;

  @override
  Widget build(BuildContext context) {
    final current = order;
    return Container(
      key: const Key('sent-orders'),
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Đơn ${current.code}',
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          for (final item in current.items)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${item['quantity'] ?? '?'} × ${item['productName'] ?? 'Món'}',
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
                  if (item['totalPrice'] is num)
                    Text(
                      formatVnd((item['totalPrice'] as num).toInt()),
                      style: const TextStyle(fontSize: 13),
                    ),
                ],
              ),
            ),
          const SizedBox(height: 10),
          if (current.isVoid)
            Align(
              alignment: Alignment.centerLeft,
              child: DesktopChip(
                current.statusLabel,
                color: AppColors.errorContainer,
                onColor: AppColors.onErrorContainer,
              ),
            )
          else
            OrderProgressSteps(order: current),
        ],
      ),
    );
  }
}

/// Where an order is in the Bar: the state chip and four steps (sent, brewing, ready, served) joined by a bar that is filled up to the
/// step reached, with the time of each step the Backend gives. Shared by the table's sent orders and the takeaway/counter order detail.
class OrderProgressSteps extends StatelessWidget {
  const OrderProgressSteps({required this.order, super.key});
  final MainOrder order;

  static const _labels = [
    'Đã gửi Barista',
    'Đang pha chế',
    'Đã hoàn tất',
    'Đã phục vụ',
  ];

  /// How far the order has got: sent to the Bar (0), brewing (1), ready (2), served (3).
  int get reached => order.deliveredAt != null || order.status == 'Completed'
      ? 3
      : order.status == 'Ready'
      ? 2
      : order.status == 'Preparing'
      ? 1
      : 0;

  /// The time of a step; the Backend has none for brewing.
  DateTime? _timeOf(int step) => switch (step) {
    0 => order.createdAt,
    2 => order.readyAt,
    3 => order.deliveredAt,
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    final reached = this.reached;
    return Column(
      key: const Key('sent-order-steps'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Text(
              'Trạng thái đơn:',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            DesktopChip(
              _labels[reached],
              color: AppColors.secondaryContainer,
              onColor: AppColors.onSecondaryContainer,
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < _labels.length; i++)
              Expanded(
                child: _Step(
                  index: i,
                  label: _labels[i],
                  reached: reached,
                  last: _labels.length - 1,
                  time: _timeOf(i),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// One step of the order's progress: the bar to the previous and to the next step around its icon, the name and the time.
class _Step extends StatelessWidget {
  const _Step({
    required this.index,
    required this.label,
    required this.reached,
    required this.last,
    required this.time,
  });
  final int index, reached, last;
  final String label;
  final DateTime? time;

  @override
  Widget build(BuildContext context) {
    final done = index <= reached;
    final isCurrent = index == reached;
    final color = done
        ? (isCurrent ? AppColors.secondary : AppColors.tertiary)
        : AppColors.outline;
    Widget bar(String side, bool visible, bool filled) => Expanded(
      child: Container(
        key: Key('step-$index-$side'),
        height: 3,
        color: !visible
            ? Colors.transparent
            : filled
            ? AppColors.tertiary
            : AppColors.outlineVariant,
      ),
    );
    return Column(
      key: Key('step-$index'),
      children: [
        Row(
          children: [
            bar('before', index > 0, index <= reached),
            Icon(
              done ? Icons.check_circle : Icons.radio_button_unchecked,
              size: 22,
              color: color,
            ),
            bar('after', index < last, index < reached),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 11,
            fontWeight: isCurrent ? FontWeight.w800 : FontWeight.w500,
          ),
        ),
        if (done && time != null)
          Text(
            hourMinute(time!),
            key: Key('step-time-$index'),
            style: const TextStyle(
              fontSize: 11,
              color: AppColors.onSurfaceVariant,
            ),
          ),
      ],
    );
  }
}
