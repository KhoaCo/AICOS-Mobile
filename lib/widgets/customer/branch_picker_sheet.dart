import 'package:flutter/material.dart';

import '../../controllers/customer/customer_context_controller.dart';
import '../../models/customer/customer_models.dart';
import '../../theme/app_theme.dart';
import 'customer_state_views.dart';

/// Branch picker. Changing branch is refused while a cart/order/payment exists, and asks for confirmation when it
/// would leave a table that has no activity yet.
Future<void> showBranchPicker(
  BuildContext context,
  CustomerContextController controller,
) => showCustomerSheet<void>(
  context,
  builder: (sheetContext) => _BranchSheet(controller: controller),
);

class _BranchSheet extends StatelessWidget {
  const _BranchSheet({required this.controller});
  final CustomerContextController controller;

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

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Chọn chi nhánh',
              style: TextStyle(
                color: AppColors.primary,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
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
          ],
        ),
      ),
    ),
  );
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
