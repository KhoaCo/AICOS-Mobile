import 'package:flutter/material.dart';

import '../../models/staff_session.dart';
import '../../theme/app_theme.dart';

class ProfileShiftCard extends StatelessWidget {
  const ProfileShiftCard({
    required this.branchName,
    required this.shift,
    required this.now,
    super.key,
  });

  final String branchName;
  final StaffShift shift;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _SectionTitle(icon: Icons.store_outlined, title: 'CA LÀM VIỆC'),
          const SizedBox(height: 12),
          _InfoRow(label: 'Chi nhánh', value: branchName),
          const SizedBox(height: 9),
          _InfoRow(label: 'Ca hiện tại', value: shift.name),
          const SizedBox(height: 9),
          _InfoRow(
            label: 'Thời gian',
            value: '${_time(shift.startedAt)} – ${_time(shift.endsAt)}',
          ),
          const SizedBox(height: 13),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              minHeight: 7,
              value: shift.progressAt(now),
              backgroundColor: AppColors.surfaceContainerHigh,
              color: AppColors.secondary,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Đã làm ${_duration(shift.workedAt(now))}',
                  style: const TextStyle(
                    color: AppColors.onSurfaceVariant,
                    fontFamily: 'SpaceGrotesk',
                    fontSize: 10,
                  ),
                ),
              ),
              Text(
                'Còn ${_duration(shift.remainingAt(now))}',
                style: const TextStyle(
                  color: AppColors.secondary,
                  fontFamily: 'SpaceGrotesk',
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _time(DateTime value) =>
      '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';

  String _duration(Duration value) {
    final hours = value.inHours;
    final minutes = value.inMinutes.remainder(60);
    return '${hours}g ${minutes.toString().padLeft(2, '0')}p';
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.icon, required this.title});

  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, color: AppColors.primary, size: 18),
      const SizedBox(width: 7),
      Text(
        title,
        style: const TextStyle(
          color: AppColors.primary,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    ],
  );
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SizedBox(
        width: 82,
        child: Text(
          label,
          style: const TextStyle(color: AppColors.outline, fontSize: 11),
        ),
      ),
      Expanded(
        child: Text(
          value,
          textAlign: TextAlign.right,
          style: const TextStyle(
            color: AppColors.onSurface,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    ],
  );
}
