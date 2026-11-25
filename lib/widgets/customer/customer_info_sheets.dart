import 'package:flutter/material.dart';

import '../../models/customer/customer_models.dart';
import '../../theme/app_theme.dart';
import 'customer_state_views.dart';

/// Shown whenever the Backend has no value; contact details are never invented.
const notUpdated = 'Chưa cập nhật';

/// Information-only sheets. They show real fixture data and never pretend a message was sent to anyone.
Future<void> showBranchInfoSheet(
  BuildContext context,
  CustomerBranch branch,
  TableSession? session,
) => showCustomerSheet<void>(
  context,
  builder: (_) => _InfoBody(
    title: branch.name,
    icon: Icons.storefront_outlined,
    lines: [
      ('Địa chỉ', branch.address ?? notUpdated),
      ('Giờ mở cửa', branch.hours ?? notUpdated),
      ('Điện thoại', branch.phone ?? notUpdated),
      if (session != null)
        (
          'Bàn của bạn',
          'Bàn ${session.tableCode} · ${session.floorLabel} · ${session.zoneLabel}',
        ),
    ],
  ),
);

Future<void> showSupportSheet(
  BuildContext context,
  CustomerBranch? branch,
) => showCustomerSheet<void>(
  context,
  builder: (_) => _InfoBody(
    title: 'Hỗ trợ khách hàng',
    icon: Icons.support_agent,
    note:
        'Đây là trang thông tin. Ứng dụng không gửi tin nhắn hay gọi điện thay bạn. '
        'Nếu cần gấp, hãy gọi hotline hoặc vẫy nhân viên tại quán.',
    lines: [
      ('Hotline chi nhánh', branch?.phone ?? notUpdated),
      if (branch != null) ('Chi nhánh đang chọn', branch.name),
      if (branch != null) ('Giờ mở cửa', branch.hours ?? notUpdated),
      ('Tại bàn', 'Vẫy nhân viên hoặc đến quầy thu ngân.'),
    ],
  ),
);

class _InfoBody extends StatelessWidget {
  const _InfoBody({
    required this.title,
    required this.icon,
    required this.lines,
    this.note,
  });
  final String title;
  final IconData icon;
  final List<(String, String)> lines;
  final String? note;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: AppColors.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: AppColors.primary,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          if (note != null) ...[
            const SizedBox(height: 8),
            Text(
              note!,
              style: const TextStyle(
                color: AppColors.onSurfaceVariant,
                fontSize: 13,
                height: 1.4,
              ),
            ),
          ],
          const SizedBox(height: 12),
          for (final line in lines)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    line.$1,
                    style: const TextStyle(
                      color: AppColors.outline,
                      fontSize: 12,
                    ),
                  ),
                  Text(
                    line.$2,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Đóng'),
            ),
          ),
        ],
      ),
    ),
  );
}
