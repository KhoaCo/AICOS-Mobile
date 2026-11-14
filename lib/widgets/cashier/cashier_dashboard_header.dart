import 'package:flutter/material.dart';
import '../../models/main_identity.dart';
import '../../theme/app_theme.dart';

class CashierDashboardHeader extends StatelessWidget {
  const CashierDashboardHeader({
    required this.user,
    required this.branch,
    required this.onNotifications,
    required this.onProfile,
    super.key,
  });
  final MainIdentity user;
  final String branch;
  final VoidCallback onNotifications, onProfile;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      Container(
        padding: const EdgeInsets.fromLTRB(20, 22, 14, 28),
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [AppColors.primaryContainer, AppColors.primary],
          ),
          borderRadius: BorderRadius.vertical(bottom: Radius.circular(32)),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.local_cafe_outlined,
              color: AppColors.onPrimary,
              size: 38,
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'AICOS',
                    style: TextStyle(
                      color: AppColors.onPrimary,
                      fontSize: 25,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    'Smart Coffee Chain',
                    style: TextStyle(color: AppColors.onPrimary, fontSize: 12),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: onNotifications,
              tooltip: 'Thông báo',
              icon: const Icon(
                Icons.notifications_outlined,
                color: AppColors.onPrimary,
              ),
            ),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 4),
        child: Row(
          children: [
            IconButton(
              onPressed: onProfile,
              tooltip: 'Cá nhân',
              icon: CircleAvatar(
                radius: 26,
                backgroundColor: AppColors.primaryFixed,
                child: Text(
                  user.fullName.trim().isEmpty
                      ? '?'
                      : user.fullName.trim().characters.first.toUpperCase(),
                  style: const TextStyle(
                    color: AppColors.primary,
                    fontSize: 22,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Chào bạn, Thu ngân',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                  Text(
                    user.fullName,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    user.email,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(
                        Icons.location_on_outlined,
                        size: 16,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          'Chi nhánh: $branch',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ],
  );
}
