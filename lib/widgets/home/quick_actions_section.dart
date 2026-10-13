import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

class QuickActionsSection extends StatelessWidget {
  const QuickActionsSection({required this.onAction, super.key});

  final ValueChanged<String> onAction;

  @override
  Widget build(BuildContext context) {
    const actions = [
      ('Tạo đơn mới', 'Order tại bàn', Icons.add_circle_outline, true),
      (
        'Sơ đồ bàn',
        'Kiểm tra trạng thái',
        Icons.table_restaurant_outlined,
        false,
      ),
      (
        'Xem món đã xong',
        'Sẵn sàng tại Bar',
        Icons.room_service_outlined,
        false,
      ),
      ('Đổi / Gộp bàn', 'Chuyển bàn, ghép nhóm', Icons.swap_horiz, false),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionTitle(icon: Icons.bolt, title: 'Thao tác một chạm'),
        const SizedBox(height: 9),
        LayoutBuilder(
          builder: (context, constraints) {
            final width = (constraints.maxWidth - 10) / 2;
            return Wrap(
              spacing: 10,
              runSpacing: 10,
              children: actions
                  .map(
                    (action) => SizedBox(
                      width: width,
                      child: _ActionCard(
                        title: action.$1,
                        subtitle: action.$2,
                        icon: action.$3,
                        primary: action.$4,
                        onTap: () => onAction(action.$1),
                      ),
                    ),
                  )
                  .toList(),
            );
          },
        ),
      ],
    );
  }
}

class _ActionCard extends StatelessWidget {
  const _ActionCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.primary,
    required this.onTap,
  });
  final String title;
  final String subtitle;
  final IconData icon;
  final bool primary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final foreground = primary ? Colors.white : AppColors.primary;
    return Material(
      color: primary ? AppColors.primary : Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          constraints: const BoxConstraints(minHeight: 82),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: primary
                ? null
                : Border.all(color: AppColors.primary.withValues(alpha: .1)),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: primary
                      ? Colors.white.withValues(alpha: .18)
                      : AppColors.primary.withValues(alpha: .1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: foreground, size: 22),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      style: TextStyle(
                        color: foreground,
                        fontSize: 13,
                        height: 1.25,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: primary
                            ? Colors.white70
                            : AppColors.onSurfaceVariant,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.icon, required this.title});
  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, color: AppColors.primary, size: 20),
      const SizedBox(width: 6),
      Text(
        title,
        style: const TextStyle(
          color: AppColors.primary,
          fontSize: 17,
          fontWeight: FontWeight.w700,
        ),
      ),
    ],
  );
}
