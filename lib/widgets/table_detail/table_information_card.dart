import 'package:flutter/material.dart';

import '../../models/table_model.dart';
import '../../theme/app_theme.dart';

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
        color: AppColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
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
                  color: AppColors.primaryContainer,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  table.code,
                  style: const TextStyle(
                    color: Colors.white,
                    fontFamily: 'SpaceGrotesk',
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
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
                          TextSpan(
                            text: ' · ${table.areaName ?? table.area.label}',
                            style: const TextStyle(
                              color: AppColors.onSurfaceVariant,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Khu vực ${(table.areaName ?? table.area.label).toLowerCase()}',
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
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainer,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _InfoCell(
                    icon: Icons.group_outlined,
                    label: 'Khách',
                    value: table.guestCount > 0
                        ? '${table.guestCount} người'
                        : 'Chưa có dữ liệu',
                  ),
                ),
                Expanded(
                  child: _InfoCell(
                    icon: Icons.schedule,
                    label: 'Thời gian',
                    value: _durationLabel(table.servingDuration()),
                    subtitle: table.startedAt == null
                        ? null
                        : 'Bắt đầu ${_timeLabel(table.startedAt!)}',
                    numeric: true,
                  ),
                ),
                Expanded(
                  child: _InfoCell(
                    icon: Icons.badge_outlined,
                    label: 'Phục vụ',
                    value: table.servedBy ?? unassignedLabel,
                  ),
                ),
              ],
            ),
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
    this.subtitle,
    this.numeric = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final String? subtitle;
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
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: numeric ? AppColors.secondary : AppColors.onSurface,
              fontFamily: numeric ? 'SpaceGrotesk' : 'BeVietnamPro',
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (subtitle case final text?)
            Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: AppColors.outline, fontSize: 8),
            ),
        ],
      ),
    );
  }
}
