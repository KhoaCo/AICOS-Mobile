import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../desktop/desktop_reports_controller.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import 'desktop_state_views.dart';

/// The colours of the payment methods on the report: cash dark, QR light, anything else grey.
abstract final class ReportColors {
  static const cash = AppColors.primary;
  static const qr = Color(0xFFD2A46C);
  static const other = AppColors.outline;
}

/// An amount short enough for an axis or the middle of a ring: 900.000 → 900k, 1.250.000 → 1.250k. Amounts that are not whole thousands
/// stay whole.
String compactVnd(int value) {
  if (value < 1000 || value % 1000 != 0) return '$value';
  return '${formatVnd(value ~/ 1000).replaceAll('đ', '')}k';
}

/// The step of a four-interval axis that reaches [peak]: 1, 2, 2.5 or 5 times a power of ten (so 835.000 gets 250.000, not 500.000).
int axisStep(int peak) {
  if (peak <= 0) return 1;
  for (var scale = 1; ; scale *= 10) {
    // Tenths of the step, so that 2.5 stays a whole number; the step is a whole number of đồng from 10 up.
    for (final tenths in const [10, 20, 25, 50]) {
      if (scale < 10 && tenths % 10 != 0) continue;
      final step = tenths * scale ~/ 10;
      if (step * 4 >= peak) return step;
    }
  }
}

/// How much was collected per hour (one day) or per day, each bar split into cash and QR, with the axis on the left.
class RevenueChart extends StatelessWidget {
  const RevenueChart({required this.reports, super.key});
  final DesktopReportsController reports;

  static const _plotHeight = 290.0;

  @override
  Widget build(BuildContext context) {
    final buckets = reports.buckets;
    final single = reports.days == 1;
    final hasOther = (reports.data?.other ?? 0) > 0;
    return DesktopPanel(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 16,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  single
                      ? 'Thu theo khung giờ (Tiền mặt & QR)'
                      : 'Thu theo ngày (Tiền mặt & QR)',
                  key: const Key('report-chart-title'),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const _Dot(ReportColors.cash, 'Tiền mặt'),
                const _Dot(ReportColors.qr, 'QR'),
                if (hasOther) const _Dot(ReportColors.other, 'Khác'),
              ],
            ),
            const SizedBox(height: 14),
            if (buckets.isEmpty)
              const SizedBox(
                height: _plotHeight,
                child: Center(
                  child: Text(
                    'Chưa có khoản thu trong khoảng này.',
                    key: Key('report-empty'),
                    style: TextStyle(color: AppColors.onSurfaceVariant),
                  ),
                ),
              )
            else
              _Plot(buckets: buckets),
            if (reports.partial)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  'Biểu đồ chỉ tính 100 giao dịch gần nhất của khoảng này; các số tổng ở trên là của cả khoảng.',
                  key: Key('report-partial'),
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot(this.color, this.label);
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      const SizedBox(width: 6),
      Text(label, style: const TextStyle(fontSize: 13)),
    ],
  );
}

/// The axis, the grid lines and the stacked bars.
class _Plot extends StatelessWidget {
  const _Plot({required this.buckets});
  final List<ReportBucket> buckets;

  static const _axisWidth = 46.0;
  static const _labelHeight = 20.0;

  /// Room above the top grid line for half of its label.
  static const _topRoom = 8.0;

  @override
  Widget build(BuildContext context) {
    final peak = buckets.fold<int>(0, (m, b) => math.max(m, b.amount));
    final step = axisStep(peak);
    final top = step * 4;
    // Only a few labels fit under a long range.
    final labelEvery = buckets.length <= 14 ? 1 : (buckets.length / 7).ceil();
    return SizedBox(
      height: RevenueChart._plotHeight + _labelHeight + _topRoom,
      child: LayoutBuilder(
        builder: (context, box) {
          final width = box.maxWidth - _axisWidth;
          final slot = width / buckets.length;
          final barWidth = (slot * 0.6).clamp(3.0, 44.0);
          const height = RevenueChart._plotHeight;
          return Stack(
            children: [
              for (var i = 0; i <= 4; i++)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: _labelHeight + height * i / 4 - 8,
                  height: 16,
                  child: Row(
                    children: [
                      SizedBox(
                        width: _axisWidth,
                        child: Text(
                          compactVnd(step * i),
                          key: Key('report-axis-$i'),
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.onSurfaceVariant,
                          ),
                        ),
                      ),
                      const Expanded(
                        child: Divider(
                          height: 1,
                          thickness: 1,
                          color: AppColors.surfaceContainerHigh,
                        ),
                      ),
                    ],
                  ),
                ),
              Positioned(
                left: _axisWidth,
                right: 0,
                top: _topRoom,
                bottom: 0,
                child: Row(
                  children: [
                    for (final (i, b) in buckets.indexed)
                      SizedBox(
                        width: slot,
                        child: Column(
                          children: [
                            Expanded(
                              child: Align(
                                alignment: Alignment.bottomCenter,
                                child: Tooltip(
                                  message:
                                      '${b.label}: ${formatVnd(b.amount)} (${b.count} giao dịch)',
                                  child: _Bar(
                                    bucket: b,
                                    width: barWidth,
                                    height: math.max(
                                      3,
                                      height * b.amount / top,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(
                              height: _labelHeight,
                              width: slot,
                              child: i % labelEvery == 0
                                  ? Center(
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Text(
                                          b.label,
                                          style: const TextStyle(fontSize: 11),
                                        ),
                                      ),
                                    )
                                  : null,
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// One stacked bar: QR on top, anything else under it, cash at the bottom, each as tall as what it collected.
class _Bar extends StatelessWidget {
  const _Bar({required this.bucket, required this.width, required this.height});
  final ReportBucket bucket;
  final double width, height;

  @override
  Widget build(BuildContext context) {
    final parts = [
      (bucket.qr, ReportColors.qr, 'qr'),
      (bucket.other, ReportColors.other, 'other'),
      (bucket.cash, ReportColors.cash, 'cash'),
    ];
    return SizedBox(
      key: Key('report-bar-${bucket.key}'),
      width: width,
      height: height,
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
        child: Column(
          children: [
            for (final (amount, color, name) in parts)
              if (amount > 0)
                Expanded(
                  flex: amount,
                  child: ColoredBox(
                    key: Key('report-bar-$name-${bucket.key}'),
                    color: color,
                    child: const SizedBox.expand(),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

/// The share of each payment method in what was collected, as a ring with the total in the middle and a legend beside it.
class PaymentDonut extends StatelessWidget {
  const PaymentDonut({required this.reports, super.key});
  final DesktopReportsController reports;

  @override
  Widget build(BuildContext context) {
    final d = reports.data!;
    final parts = [
      ('Tiền mặt', d.cash, ReportColors.cash, 'cash'),
      ('QR', d.qr, ReportColors.qr, 'qr'),
      if (d.other > 0) ('Khác', d.other, ReportColors.other, 'other'),
    ];
    return DesktopPanel(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Tỷ trọng thanh toán',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 20,
              runSpacing: 12,
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: 128,
                  height: 128,
                  child: CustomPaint(
                    painter: _RingPainter([
                      for (final p in parts) (p.$2, p.$3),
                    ]),
                    child: Center(
                      child: Text(
                        compactVnd(d.total),
                        key: const Key('report-donut-total'),
                        style: const TextStyle(
                          fontFamily: 'SpaceGrotesk',
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final p in parts)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                color: p.$3,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                '${p.$1}: ${reports.percentOf(p.$2)}% (${formatVnd(p.$2)})',
                                key: Key('report-share-${p.$4}'),
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// A ring cut into arcs in proportion to the amounts; a grey ring when there is nothing.
class _RingPainter extends CustomPainter {
  _RingPainter(this.parts);
  final List<(int, Color)> parts;

  @override
  void paint(Canvas canvas, Size size) {
    const thickness = 22.0;
    final rect = Offset.zero & size;
    final arc = rect.deflate(thickness / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = thickness;
    final total = parts.fold<int>(0, (s, p) => s + p.$1);
    if (total <= 0) {
      canvas.drawArc(
        arc,
        0,
        math.pi * 2,
        false,
        paint..color = AppColors.surfaceContainerHigh,
      );
      return;
    }
    var start = -math.pi / 2;
    for (final (amount, color) in parts) {
      if (amount <= 0) continue;
      final sweep = math.pi * 2 * amount / total;
      canvas.drawArc(arc, start, sweep, false, paint..color = color);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.parts.toString() != parts.toString();
}
