import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../models/cashier_dashboard_data.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import 'cashier_dashboard_card.dart';

class CashierPaymentChart extends StatelessWidget {
  const CashierPaymentChart({required this.data, super.key});
  final CashierCollections? data;
  @override
  Widget build(BuildContext context) {
    final value = data;
    return CashierDashboardCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const CashierSectionTitle('Cơ cấu khoản thu chi nhánh'),
          const SizedBox(height: 16),
          if (value == null || value.total == 0)
            const Text('Chưa có khoản thu đã xác nhận trong khoảng ngày này.')
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
                final diameter = math.min(
                  constraints.maxWidth,
                  166.0 * math.max(1.0, scale),
                );
                final legend = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final segment in [
                      (value.cash, 'Tiền mặt', AppColors.primary),
                      (
                        value.qr,
                        'QR (chuyển khoản)',
                        AppColors.secondaryContainer,
                      ),
                      if (value.other > 0)
                        (value.other, 'Phương thức khác', AppColors.outline),
                    ])
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 7),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.circle, size: 12, color: segment.$3),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                '${segment.$2}\n${(segment.$1 / value.total * 100).toStringAsFixed(1)}%',
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                );
                final chart = Semantics(
                  label: 'Tổng khoản thu ${formatVnd(value.total)}',
                  child: SizedBox(
                    width: diameter,
                    height: diameter,
                    child: CustomPaint(
                      painter: _PaymentPainter([
                        value.cash,
                        value.qr,
                        value.other,
                      ], value.total),
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(26),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                formatVnd(value.total),
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontFamily: 'SpaceGrotesk',
                                  fontWeight: FontWeight.w700,
                                  fontSize: 16,
                                ),
                              ),
                              const Text(
                                'Tổng thu',
                                style: TextStyle(fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                );
                return constraints.maxWidth < diameter + 18 + 160 * scale
                    ? Column(
                        children: [chart, const SizedBox(height: 12), legend],
                      )
                    : Row(
                        children: [
                          chart,
                          const SizedBox(width: 18),
                          Expanded(child: legend),
                        ],
                      );
              },
            ),
        ],
      ),
    );
  }
}

class _PaymentPainter extends CustomPainter {
  _PaymentPainter(this.parts, this.total);
  final List<int> parts;
  final int total;
  @override
  void paint(Canvas canvas, Size size) {
    var start = -math.pi / 2;
    final rect = (Offset.zero & size).deflate(14);
    const colors = [
      AppColors.primary,
      AppColors.secondaryContainer,
      AppColors.outline,
    ];
    for (var i = 0; i < parts.length; i++) {
      final sweep = parts[i] / total * math.pi * 2;
      canvas.drawArc(
        rect,
        start,
        sweep,
        false,
        Paint()
          ..color = colors[i]
          ..style = PaintingStyle.stroke
          ..strokeWidth = 24,
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _PaymentPainter old) =>
      old.total != total ||
      List.generate(3, (i) => old.parts[i] != parts[i]).any((x) => x);
}
