import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

class HomeHeader extends StatelessWidget {
  const HomeHeader({
    required this.onNotifications,
    required this.onProfile,
    required this.roleLabel,
    this.branchLabel = 'AICOS Coffee · Chi nhánh Q.1',
    this.notificationCount = 3,
    this.showDemoShift = true,
    this.staffName,
    super.key,
  });

  final VoidCallback onNotifications;
  final VoidCallback onProfile;
  final String roleLabel;
  final String branchLabel;
  final int notificationCount;
  final bool showDemoShift;
  final String? staffName;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(
          bottom: BorderSide(color: AppColors.surfaceContainerHigh),
        ),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.local_cafe,
                    color: Colors.white,
                    size: 21,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'AICOS Staff · $roleLabel',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: AppColors.primary,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (staffName?.trim().isNotEmpty == true)
                        Tooltip(
                          message: staffName!,
                          child: Text(
                            'Xin chào, $staffName',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.primary,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      Text(
                        branchLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: AppColors.onSurfaceVariant,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                Stack(
                  children: [
                    IconButton(
                      tooltip: 'Thông báo',
                      onPressed: onNotifications,
                      icon: const Icon(Icons.notifications_outlined),
                    ),
                    if (notificationCount > 0)
                      Positioned(
                        right: 7,
                        top: 5,
                        child: CircleAvatar(
                          radius: 8,
                          backgroundColor: AppColors.error,
                          child: Text(
                            '$notificationCount',
                            style: TextStyle(color: Colors.white, fontSize: 9),
                          ),
                        ),
                      ),
                  ],
                ),
                IconButton(
                  tooltip: 'Cá nhân',
                  onPressed: onProfile,
                  icon: const CircleAvatar(
                    radius: 17,
                    backgroundColor: AppColors.primaryFixed,
                    child: Icon(
                      Icons.person,
                      color: AppColors.primary,
                      size: 21,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (showDemoShift)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              color: AppColors.primary.withValues(alpha: .05),
              child: const Row(
                children: [
                  CircleAvatar(radius: 4, backgroundColor: AppColors.tertiary),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: 'Ca Chiều: ',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                          TextSpan(text: '14:00 – 22:00'),
                        ],
                      ),
                      style: TextStyle(color: AppColors.primary, fontSize: 12),
                    ),
                  ),
                  _ShiftTime(),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _ShiftTime extends StatelessWidget {
  const _ShiftTime();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.primary.withValues(alpha: .15)),
      ),
      child: const Row(
        children: [
          Icon(Icons.schedule, size: 14, color: AppColors.secondary),
          SizedBox(width: 5),
          Text(
            '5h 20m còn lại',
            style: TextStyle(
              color: AppColors.secondary,
              fontFamily: 'SpaceGrotesk',
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
