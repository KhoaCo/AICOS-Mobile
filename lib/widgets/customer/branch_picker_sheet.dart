import 'dart:convert';

import 'package:flutter/material.dart';

import '../../controllers/customer/customer_context_controller.dart';
import '../../models/customer/customer_models.dart';
import '../../theme/app_theme.dart';
import 'customer_state_views.dart';

/// Brand then branch picker. With several brands it opens on the brands (one under the other, scrolling); a brand opens its branches,
/// and a back arrow returns to the brands. Changing brand or branch is refused while a cart/order/payment exists, and asks for
/// confirmation when it would leave a table that has no activity yet.
Future<void> showBranchPicker(
  BuildContext context,
  CustomerContextController controller,
) => showCustomerSheet<void>(
  context,
  builder: (sheetContext) => _BranchSheet(controller: controller),
);

class _BranchSheet extends StatefulWidget {
  const _BranchSheet({required this.controller});
  final CustomerContextController controller;

  @override
  State<_BranchSheet> createState() => _BranchSheetState();
}

class _BranchSheetState extends State<_BranchSheet> {
  CustomerContextController get controller => widget.controller;
  bool get _hasBrands => controller.multiBrand && controller.brands.length > 1;
  late bool _brandsStep = _hasBrands;

  Future<void> _choose(BuildContext context, CustomerBranch branch) async {
    if (branch.id == controller.branch?.id) {
      Navigator.pop(context);
      return;
    }
    final blocked = controller.branchChangeBlockedReason();
    if (blocked != null) {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          icon: const Icon(Icons.lock_outline, color: AppColors.primary),
          title: const Text('Chưa thể đổi chi nhánh'),
          content: Text(blocked),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Đã hiểu'),
            ),
          ],
        ),
      );
      return;
    }
    if (controller.session != null) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text('Rời bàn ${controller.session!.tableCode}?'),
          content: Text(
            'Đổi sang ${branch.name} sẽ rời bàn hiện tại. Bạn cần quét QR của chi nhánh mới để đặt món.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Giữ nguyên'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Đổi chi nhánh'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
    }
    controller.selectBranch(branch);
    if (context.mounted) Navigator.pop(context);
  }

  /// Same guards as a branch change: refused while a cart/order/payment exists, confirmed when it would leave an idle table.
  Future<void> _chooseBrand(BuildContext context, CustomerBrand brand) async {
    if (brand.code == controller.brand?.code) {
      setState(() => _brandsStep = false);
      return;
    }
    final blocked = controller.brandChangeBlockedReason();
    if (blocked != null) {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          icon: const Icon(Icons.lock_outline, color: AppColors.primary),
          title: const Text('Chưa thể đổi thương hiệu'),
          content: Text(blocked),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Đã hiểu'),
            ),
          ],
        ),
      );
      return;
    }
    if (controller.session != null) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text('Rời bàn ${controller.session!.tableCode}?'),
          content: Text(
            'Đổi sang ${brand.name} sẽ rời bàn hiện tại. Bạn cần quét QR của quán mới để đặt món.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Giữ nguyên'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Đổi thương hiệu'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
    }
    try {
      await controller.selectBrand(brand);
      if (mounted) setState(() => _brandsStep = false);
    } on CustomerApiException catch (e) {
      if (context.mounted) showCustomerMessage(context, e.message);
    }
  }

  Widget _title(String text) => Text(
    text,
    style: const TextStyle(
      color: AppColors.primary,
      fontSize: 18,
      fontWeight: FontWeight.w700,
    ),
  );

  List<Widget> _brands(BuildContext context) => [
    _title('Chọn thương hiệu'),
    const SizedBox(height: 10),
    if (controller.switchingBrand)
      const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Center(child: CircularProgressIndicator()),
      )
    else
      Flexible(
        child: ListView(
          key: const ValueKey('brand-list'),
          shrinkWrap: true,
          children: [
            for (final brand in controller.brands)
              _BrandTile(
                brand: brand,
                selected: brand.code == controller.brand?.code,
                onTap: () => _chooseBrand(context, brand),
              ),
          ],
        ),
      ),
  ];

  List<Widget> _branches(BuildContext context) => [
    Row(
      children: [
        if (_hasBrands)
          IconButton(
            key: const ValueKey('brand-back'),
            tooltip: 'Chọn thương hiệu khác',
            onPressed: () => setState(() => _brandsStep = true),
            icon: const Icon(Icons.arrow_back, color: AppColors.primary),
          ),
        Expanded(
          child: _title(
            controller.brand == null
                ? 'Chọn chi nhánh'
                : 'Chi nhánh của ${controller.brand!.name}',
          ),
        ),
      ],
    ),
    const SizedBox(height: 10),
    Flexible(
      child: controller.branches.isEmpty
          ? CustomerErrorView(
              message: controller.error ?? 'Chưa có chi nhánh nào.',
              onRetry: controller.load,
            )
          : ListView(
              shrinkWrap: true,
              children: [
                for (final branch in controller.branches)
                  _BranchTile(
                    branch: branch,
                    selected: branch.id == controller.branch?.id,
                    onTap: () => _choose(context, branch),
                  ),
              ],
            ),
    ),
  ];

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: _brandsStep && _hasBrands
              ? _brands(context)
              : _branches(context),
        ),
      ),
    ),
  );
}

class _BrandTile extends StatelessWidget {
  const _BrandTile({
    required this.brand,
    required this.selected,
    required this.onTap,
  });
  final CustomerBrand brand;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Card(
    elevation: 0,
    color: selected ? AppColors.primaryFixed : AppColors.surfaceContainerLow,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: BorderSide(
        color: selected ? AppColors.primary : Colors.transparent,
        width: 1.5,
      ),
    ),
    child: ListTile(
      key: ValueKey('brand-${brand.code}'),
      minVerticalPadding: 12,
      onTap: onTap,
      leading: BrandLogo(brand: brand, size: 44),
      title: Text(
        brand.name,
        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
      ),
      subtitle: selected ? const Text('Đang xem') : null,
      trailing: const Icon(Icons.chevron_right, color: AppColors.primary),
    ),
  );
}

/// A brand logo as the web stores it (a data: URL or an http(s) address); the first letter of the name when there is none or it fails.
class BrandLogo extends StatelessWidget {
  const BrandLogo({required this.brand, this.size = 40, super.key});
  final CustomerBrand brand;
  final double size;

  Widget _fallback() => CircleAvatar(
    radius: size / 2,
    backgroundColor: AppColors.primaryContainer,
    child: Text(
      brand.name.isEmpty ? '?' : brand.name.characters.first.toUpperCase(),
      style: TextStyle(
        color: AppColors.onPrimary,
        fontSize: size * 0.42,
        fontWeight: FontWeight.w800,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final url = brand.logoUrl ?? '';
    Widget? image;
    if (url.startsWith('data:image')) {
      final comma = url.indexOf(',');
      if (comma > 0) {
        try {
          image = Image.memory(
            base64Decode(url.substring(comma + 1)),
            width: size,
            height: size,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => _fallback(),
          );
        } on FormatException {
          image = null;
        }
      }
    } else if (url.startsWith('http')) {
      image = Image.network(
        url,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _fallback(),
      );
    }
    if (image == null) return _fallback();
    return ClipRRect(
      borderRadius: BorderRadius.circular(size / 4),
      child: image,
    );
  }
}

class _BranchTile extends StatelessWidget {
  const _BranchTile({
    required this.branch,
    required this.selected,
    required this.onTap,
  });
  final CustomerBranch branch;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    elevation: 0,
    color: selected ? AppColors.primaryFixed : AppColors.surfaceContainerLow,
    child: ListTile(
      key: ValueKey('branch-${branch.id}'),
      minVerticalPadding: 10,
      onTap: onTap,
      leading: Icon(
        selected ? Icons.check_circle : Icons.storefront_outlined,
        color: AppColors.primary,
      ),
      title: Text(
        branch.name,
        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
      ),
      subtitle: Text('${branch.address}\n${branch.hours}'),
      isThreeLine: true,
    ),
  );
}
