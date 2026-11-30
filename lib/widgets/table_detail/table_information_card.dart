import 'package:flutter/material.dart';

import '../../models/table_model.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';

class TableInformationCard extends StatelessWidget {
  const TableInformationCard({
    required this.table,
    this.statusLabel,
    this.unassignedLabel = 'Chưa phân công',
    super.key,
  });

  final TableModel table;
  final String? statusLabel;
  final String unassignedLabel;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [BoxShadow(color: Color(0x10000000), blurRadius: 5)],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.primaryFixed,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.chair_outlined,
                  color: AppColors.primary,
                  size: 28,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: 'Bàn ${table.code}',
                            style: const TextStyle(
                              color: AppColors.onSurface,
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      table.areaName ?? table.area.label,
                      style: const TextStyle(
                        color: AppColors.onSurfaceVariant,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: AppColors.secondaryContainer,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const CircleAvatar(
                      radius: 3.5,
                      backgroundColor: AppColors.secondary,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      statusLabel ?? table.status.label,
                      style: const TextStyle(
                        color: AppColors.onSecondaryContainer,
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (table.activeSessionId != null) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: SelectableText(
                'Phiên bàn: ${shortId(table.activeSessionId)}',
                style: const TextStyle(
                  fontFamily: 'SpaceGrotesk',
                  fontSize: 10,
                  color: AppColors.outline,
                ),
              ),
            ),
          ],
          const SizedBox(height: 10),
          const Divider(height: 1, color: AppColors.outlineVariant),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _InfoCell(
                  icon: Icons.schedule,
                  label: 'Bắt đầu',
                  value: table.startedAt == null
                      ? '--'
                      : _timeLabel(table.startedAt!),
                  numeric: true,
                ),
              ),
              Expanded(
                child: _InfoCell(
                  icon: Icons.timer_outlined,
                  label: 'Thời gian',
                  value: _durationLabel(table.servingDuration()),
                  numeric: true,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _InfoCell(
                  icon: Icons.group_outlined,
                  label: 'Số khách',
                  value: table.guestCount > 0
                      ? '${table.guestCount} người'
                      : 'Chưa có dữ liệu',
                ),
              ),
              Expanded(
                child: _InfoCell(
                  icon: Icons.badge_outlined,
                  label: 'Nhân viên',
                  value: table.servedBy ?? unassignedLabel,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static String _timeLabel(DateTime value) {
    return '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';
  }

  static String _durationLabel(Duration? duration) {
    if (duration == null) return '--';
    if (duration.inHours == 0) return '${duration.inMinutes} phút';
    final minutes = duration.inMinutes.remainder(60);
    return '${duration.inHours}g ${minutes.toString().padLeft(2, '0')}p';
  }
}

class _InfoCell extends StatelessWidget {
  const _InfoCell({
    required this.icon,
    required this.label,
    required this.value,
    this.numeric = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool numeric;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 13, color: AppColors.onSurfaceVariant),
              const SizedBox(width: 3),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.onSurfaceVariant,
                    fontSize: 9,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: numeric ? AppColors.secondary : AppColors.onSurface,
              fontFamily: numeric ? 'SpaceGrotesk' : 'BeVietnamPro',
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
