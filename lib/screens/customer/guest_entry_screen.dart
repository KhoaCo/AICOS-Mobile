import 'package:flutter/material.dart';

import '../../controllers/customer_session_controller.dart';
import '../../models/customer_models.dart';
import '../../navigation/app_router.dart';
import '../../repositories/customer_repository.dart';
import '../../theme/app_theme.dart';
import '../../widgets/aicos_logo.dart';
import '../../widgets/customer/customer_common.dart';
import '../../widgets/customer/table_scan_sheet.dart';
import 'customer_menu_screen.dart';

/// Guest home (no account): scan the table QR to order and pay at the table, or look at a shop's menu. Takeaway needs an account.
class GuestEntryScreen extends StatelessWidget {
  const GuestEntryScreen({required this.session, super.key});

  final CustomerSessionController session;

  Future<void> _scan(BuildContext context) async {
    final code = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) =>
          TableScanSheet(demoTables: session.repository.demoTableCodes),
    );
    if (code == null || !context.mounted) return;
    try {
      final table = await session.scanTable(code);
      if (!context.mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => CustomerMenuScreen(
            session: session,
            mode: CustomerMenuMode.table,
            branch: table.branch,
          ),
        ),
      );
    } on CustomerException catch (e) {
      if (context.mounted) showCustomerMessage(context, e.message, error: true);
    }
  }

  Future<void> _browse(BuildContext context) async {
    final repo = session.repository;
    final brands = await repo.brands();
    if (!context.mounted || brands.isEmpty) return;
    final branches = await repo.branches(brands.first.code);
    if (!context.mounted) return;
    final branch = await showModalBottomSheet<CustomerBranch>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          Text(
            'Xem thực đơn ${brands.first.name}',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          for (final b in branches)
            ListTile(
              contentPadding: EdgeInsets.zero,
              enabled: b.isOpen,
              leading: const Icon(Icons.storefront_outlined),
              title: Text(b.isOpen ? b.name : '${b.name} (tạm đóng)'),
              subtitle: Text(b.address),
              onTap: () => Navigator.pop(sheet, b),
            ),
        ],
      ),
    );
    if (branch == null || !context.mounted) return;
    final next = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => CustomerMenuScreen(
          session: session,
          mode: CustomerMenuMode.browse,
          branch: branch,
        ),
      ),
    );
    if (next == 'scan' && context.mounted) await _scan(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          children: [
            const Center(child: AicosLogo(width: 110)),
            const SizedBox(height: 12),
            const Text(
              'Chào bạn!',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Gọi món ngay tại bàn, không cần tài khoản.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.onSurfaceVariant),
            ),
            const SizedBox(height: 24),
            _EntryCard(
              key: const Key('guest-scan'),
              icon: Icons.qr_code_scanner,
              title: 'Quét QR tại bàn',
              text:
                  'Mỗi bàn có một mã QR. Quét để xem thực đơn của quán, gọi món và thanh toán ngay trên điện thoại.',
              primary: true,
              onTap: () => _scan(context),
            ),
            const SizedBox(height: 12),
            _EntryCard(
              key: const Key('guest-browse'),
              icon: Icons.menu_book_outlined,
              title: 'Xem thực đơn',
              text: 'Xem món và giá trước khi tới quán.',
              onTap: () => _browse(context),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.secondaryFixed,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Muốn đặt mang đi?',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                      color: AppColors.onSecondaryContainer,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Đăng ký tài khoản để đặt trước, hẹn giờ lấy, tích điểm và dùng voucher.',
                    style: TextStyle(
                      color: AppColors.onSecondaryContainer,
                      fontSize: 13,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 10),
                  FilledButton(
                    key: const Key('guest-register'),
                    onPressed: () => Navigator.pushNamed(
                      context,
                      AppRoutes.customerRegister,
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.secondary,
                    ),
                    child: const Text('Đăng ký tài khoản'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.popUntil(
                      context,
                      (r) => r.settings.name == AppRoutes.login || r.isFirst,
                    ),
                    child: const Text(
                      'Đã có tài khoản? Đăng nhập',
                      style: TextStyle(color: AppColors.onSecondaryContainer),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EntryCard extends StatelessWidget {
  const _EntryCard({
    required this.icon,
    required this.title,
    required this.text,
    required this.onTap,
    this.primary = false,
    super.key,
  });

  final IconData icon;
  final String title;
  final String text;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final fg = primary ? Colors.white : AppColors.onSurface;
    return Material(
      color: primary
          ? AppColors.primaryContainer
          : AppColors.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: primary
                ? null
                : Border.all(color: AppColors.surfaceContainerHighest),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                size: 36,
                color: primary
                    ? AppColors.secondaryContainer
                    : AppColors.primaryContainer,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: fg,
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      text,
                      style: TextStyle(
                        color: primary
                            ? Colors.white70
                            : AppColors.onSurfaceVariant,
                        fontSize: 13,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: fg),
            ],
          ),
        ),
      ),
    );
  }
}
