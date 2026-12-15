import 'dart:async';
import 'package:flutter/material.dart';
import '../../models/main_operations.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import 'cashier_dashboard_card.dart';

class CashierShiftCard extends StatefulWidget {
  const CashierShiftCard({
    required this.shift,
    required this.lastClosed,
    required this.onManage,
    this.error,
    super.key,
  });
  final JsonObject? shift, lastClosed;
  final String? error;
  final VoidCallback onManage;
  @override
  State<CashierShiftCard> createState() => _CashierShiftCardState();
}

class _CashierShiftCardState extends State<CashierShiftCard> {
  late final Timer _clock = Timer.periodic(const Duration(seconds: 30), (_) {
    if (mounted) setState(() {});
  });
  @override
  void initState() {
    super.initState();
    _clock;
  }

  @override
  void dispose() {
    _clock.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shift = widget.shift, closed = widget.lastClosed;
    final opened = DateTime.tryParse(shift?['openedAtUtc']?.toString() ?? '');
    final elapsed = opened == null
        ? null
        : DateTime.now().toUtc().difference(opened.toUtc());
    final minutes = elapsed == null ? 0 : elapsed.inMinutes.clamp(0, 1000000);
    return CashierDashboardCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color:
                  (shift == null
                          ? AppColors.secondaryFixed
                          : AppColors.tertiaryFixed)
                      .withValues(alpha: .6),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              children: [
                Icon(
                  shift == null
                      ? Icons.point_of_sale
                      : Icons.radio_button_checked,
                  color: shift == null
                      ? AppColors.secondary
                      : AppColors.tertiary,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        shift == null
                            ? closed == null
                                  ? 'Ca thu ngân'
                                  : 'Ca gần nhất · Đã kết ca'
                            : 'Ca hiện tại · ${shift['code']}',
                        style: const TextStyle(fontSize: 13),
                      ),
                      Text(
                        widget.error != null
                            ? 'Chưa xác minh được ca'
                            : shift != null
                            ? 'Đang mở'
                            : closed != null
                            ? 'Đã kết ca'
                            : 'Chưa mở ca',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: shift == null
                              ? AppColors.primary
                              : AppColors.tertiary,
                        ),
                      ),
                      if (opened != null)
                        Text(
                          'Mở lúc ${cashierTime(opened)} · ${minutes ~/ 60} giờ ${minutes % 60} phút',
                          style: const TextStyle(fontSize: 12),
                        ),
                      if (shift == null && closed != null)
                        Text('Kết lúc ${cashierTime(closed['closedAtUtc'])}'),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (widget.error != null)
            Text(widget.error!, style: const TextStyle(color: AppColors.error))
          else if (shift != null) ...[
            LayoutBuilder(
              builder: (context, constraints) => Wrap(
                spacing: 16,
                runSpacing: 14,
                children: [
                  for (final metric in [
                    CashierMetric(
                      'Két đầu ca',
                      formatVnd(wholeVnd(shift['openingCash'])),
                      icon: Icons.savings_outlined,
                    ),
                    CashierMetric(
                      'Cash trong ca',
                      formatVnd(wholeVnd(shift['cashCollected'])),
                      icon: Icons.payments_outlined,
                    ),
                    CashierMetric(
                      'Bill trong ca',
                      '${shift['paidBills'] ?? 'Chưa xác minh'}',
                      icon: Icons.receipt_long_outlined,
                    ),
                  ])
                    SizedBox(
                      width: (constraints.maxWidth - 16) / 2,
                      child: metric,
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                border: Border.all(color: AppColors.outlineVariant),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Tiền mặt dự kiến trong két'),
                  Text(
                    formatVnd(wholeVnd(shift['expectedCash'])),
                    style: const TextStyle(
                      fontFamily: 'SpaceGrotesk',
                      fontSize: 27,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'QR được báo cáo riêng theo chi nhánh, không cộng vào két.',
              style: TextStyle(fontSize: 11, color: AppColors.onSurfaceVariant),
            ),
          ] else
            const Text(
              'Mở ca để theo dõi tiền mặt và kiểm đếm. Điều kiện thu Cash do hệ thống xác nhận; không tự mở ca khi vào trang.',
            ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: widget.onManage,
                icon: const Icon(Icons.point_of_sale),
                label: Text(
                  shift != null
                      ? 'Xem chi tiết ca'
                      : closed != null
                      ? 'Lịch sử / Mở ca mới'
                      : 'Mở ca thu ngân',
                ),
              ),
              if (shift != null)
                OutlinedButton.icon(
                  onPressed: widget.onManage,
                  icon: const Icon(Icons.flag_outlined),
                  label: const Text('Kết ca / Kiểm đếm'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
