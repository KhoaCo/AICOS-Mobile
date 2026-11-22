import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';

class CashierDashboardCard extends StatelessWidget {
  const CashierDashboardCard({required this.child, this.color, super.key});
  final Widget child;
  final Color? color;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: color ?? AppColors.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(24),
      border: Border.all(
        color: AppColors.outlineVariant.withValues(alpha: .24),
      ),
      boxShadow: [
        BoxShadow(
          color: AppColors.primary.withValues(alpha: .05),
          blurRadius: 18,
          offset: const Offset(0, 5),
        ),
      ],
    ),
    child: child,
  );
}

class CashierSectionTitle extends StatelessWidget {
  const CashierSectionTitle(this.title, {this.action, super.key});
  final String title;
  final Widget? action;
  @override
  Widget build(BuildContext context) => OverflowBar(
    alignment: MainAxisAlignment.spaceBetween,
    overflowAlignment: OverflowBarAlignment.end,
    overflowSpacing: 6,
    children: [
      Text(
        title,
        style: Theme.of(
          context,
        ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
      ),
      ?action,
    ],
  );
}

class CashierMetric extends StatelessWidget {
  const CashierMetric(this.label, this.value, {this.icon, super.key});
  final String label, value;
  final IconData? icon;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (icon != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Icon(icon, color: AppColors.secondary),
        ),
      Text(
        label,
        style: const TextStyle(color: AppColors.onSurfaceVariant, fontSize: 12),
      ),
      const SizedBox(height: 5),
      Text(
        value,
        style: const TextStyle(
          fontFamily: 'SpaceGrotesk',
          fontWeight: FontWeight.w700,
          fontSize: 20,
        ),
      ),
    ],
  );
}

String cashierTime(Object? value) {
  final time = value is DateTime
      ? value
      : DateTime.tryParse(value?.toString() ?? '');
  if (time == null) return 'Chưa xác minh';
  final local = time.toUtc().add(const Duration(hours: 7));
  return '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
}
