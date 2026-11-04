import 'package:flutter/material.dart';

import '../../models/table_model.dart';
import '../../theme/app_theme.dart';
import 'compact_table_card.dart';

class TableCard extends StatelessWidget {
  const TableCard({
    required this.table,
    required this.onAction,
    this.operationalStatus,
    this.statusLabel,
    this.actionLabel,
    this.actionEnabled = true,
    this.compact = false,
    super.key,
  });

  final TableModel table;
  final VoidCallback onAction;
  final TableOperationalStatus? operationalStatus;
  final String? statusLabel;
  final String? actionLabel;
  final bool actionEnabled;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final style = _TableCardStyle.forStatus(table.status);
    if (compact) {
      return Semantics(
        label: 'Bàn ${table.code}, ${table.areaName ?? table.area.label}',
        child: CompactTableCard(
          code: table.code,
          status: statusLabel ?? table.status.label,
          details: table.status == TableStatus.occupied
              ? '${table.guestCount > 0 ? '${table.guestCount} khách' : 'Phục vụ'} · ${_durationLabel(table.servingDuration())}'
              : '${table.seatCount} ghế',
          action: actionLabel ?? _actionLabel,
          background: style.background,
          foreground: style.foreground,
          border: style.border,
          onAction: actionEnabled ? onAction : null,
          badge: operationalStatus == null
              ? null
              : _OperationalStatusBadge(status: operationalStatus!),
        ),
      );
    }
    return Material(
      color: style.background,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: actionEnabled && table.status == TableStatus.occupied
            ? onAction
            : null,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: style.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      table.code,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: style.foreground,
                        fontFamily: 'SpaceGrotesk',
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: style.foreground,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      (statusLabel ?? table.status.label).toUpperCase(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 8,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Icon(
                    table.status == TableStatus.occupied
                        ? Icons.group_outlined
                        : Icons.chair_outlined,
                    size: 14,
                    color: style.foreground,
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      table.status == TableStatus.occupied
                          ? table.guestCount > 0
                                ? '${table.guestCount} khách'
                                : 'Đang phục vụ'
                          : '${table.seatCount} ghế',
                      style: TextStyle(color: style.foreground, fontSize: 11),
                    ),
                  ),
                  if (table.status == TableStatus.occupied)
                    Text(
                      _durationLabel(table.servingDuration()),
                      style: TextStyle(
                        color: style.foreground,
                        fontFamily: 'SpaceGrotesk',
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 3),
              Text(
                table.description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.onSurfaceVariant,
                  fontSize: 9,
                  height: 1.25,
                ),
              ),
              if (operationalStatus != null) ...[
                const SizedBox(height: 5),
                _OperationalStatusBadge(status: operationalStatus!),
              ],
              const Spacer(),
              SizedBox(
                width: double.infinity,
                height: 32,
                child: FilledButton.icon(
                  onPressed: actionEnabled ? onAction : null,
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    backgroundColor: table.status == TableStatus.cleaning
                        ? Colors.white
                        : style.foreground,
                    foregroundColor: table.status == TableStatus.cleaning
                        ? AppColors.onSurface
                        : Colors.white,
                    side: table.status == TableStatus.cleaning
                        ? const BorderSide(color: AppColors.outlineVariant)
                        : null,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  icon: Icon(_actionIcon, size: 14),
                  label: Text(
                    actionLabel ?? _actionLabel,
                    maxLines: 1,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String get _actionLabel => switch (table.status) {
    TableStatus.vacant => '+ Tạo đơn',
    TableStatus.occupied => 'Chi tiết',
    TableStatus.cleaning => 'Dọn xong',
  };

  IconData get _actionIcon => switch (table.status) {
    TableStatus.vacant => Icons.add,
    TableStatus.occupied => Icons.receipt_long_outlined,
    TableStatus.cleaning => Icons.check_circle_outline,
  };

  static String _durationLabel(Duration? duration) {
    if (duration == null) return '--';
    if (duration.inHours == 0) return '${duration.inMinutes}m';
    return '${duration.inHours}g${duration.inMinutes.remainder(60)}p';
  }
}

class _OperationalStatusBadge extends StatelessWidget {
  const _OperationalStatusBadge({required this.status});

  final TableOperationalStatus status;

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      TableOperationalStatus.waitingBar => const Color(0xFFB45309),
      TableOperationalStatus.preparing => AppColors.secondary,
      TableOperationalStatus.readyToServe => AppColors.tertiary,
      TableOperationalStatus.paymentPending => const Color(0xFF1D4ED8),
      TableOperationalStatus.paid => const Color(0xFF15803D),
      TableOperationalStatus.changeRequest => const Color(0xFFB91C1C),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .1),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircleAvatar(radius: 3, backgroundColor: color),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              status.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: color,
                fontSize: 8.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TableCardStyle {
  const _TableCardStyle({
    required this.background,
    required this.border,
    required this.foreground,
  });

  final Color background;
  final Color border;
  final Color foreground;

  static _TableCardStyle forStatus(TableStatus status) => switch (status) {
    TableStatus.vacant => const _TableCardStyle(
      background: Color(0xFFE8F5E9),
      border: AppColors.tertiaryFixed,
      foreground: AppColors.tertiary,
    ),
    TableStatus.occupied => const _TableCardStyle(
      background: Color(0xFFFFF3E6),
      border: Color(0xB3FDBD77),
      foreground: AppColors.secondary,
    ),
    TableStatus.cleaning => const _TableCardStyle(
      background: AppColors.surfaceContainerHigh,
      border: AppColors.outlineVariant,
      foreground: AppColors.outline,
    ),
  };
}
