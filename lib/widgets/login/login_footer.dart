import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

class LoginFooter extends StatelessWidget {
  const LoginFooter({super.key});

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.only(top: 24),
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.terminal, size: 14, color: AppColors.outline),
                SizedBox(width: 6),
                Text(
                  'Phiên bản v2.4.0 (Build 412)',
                  style: TextStyle(
                    color: AppColors.outline,
                    fontFamily: 'SpaceGrotesk',
                    fontSize: 13,
                    height: 16 / 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: 4),
          Text(
            'Hỗ trợ kỹ thuật nội bộ AICOS Tech • Hotline: 1900-8888',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Color(0xCC50453E),
              fontSize: 12,
              height: 16 / 12,
            ),
          ),
        ],
      ),
    );
  }
}
