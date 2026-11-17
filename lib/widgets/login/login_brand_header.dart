import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../aicos_logo.dart';

class LoginBrandHeader extends StatelessWidget {
  const LoginBrandHeader({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        children: [
          const AicosLogo(width: 130),
          const SizedBox(height: 12),
          const _BrandTitle(),
          const SizedBox(height: 4),
          const Text(
            'Hệ thống vận hành chuỗi cà phê thông minh',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.onSurfaceVariant,
              fontSize: 14,
              height: 20 / 14,
            ),
          ),
        ],
      ),
    );
  }
}

class _BrandTitle extends StatelessWidget {
  const _BrandTitle();

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'AICOS STAFF',
            style: TextStyle(
              color: AppColors.primary,
              fontSize: 28,
              height: 36 / 28,
              fontWeight: FontWeight.w700,
              letterSpacing: -.7,
            ),
          ),
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: AppColors.secondaryContainer.withValues(alpha: .4),
              borderRadius: BorderRadius.circular(999),
            ),
            child: const Text(
              'POS',
              style: TextStyle(
                color: AppColors.onSecondaryContainer,
                fontSize: 11,
                height: 14 / 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
