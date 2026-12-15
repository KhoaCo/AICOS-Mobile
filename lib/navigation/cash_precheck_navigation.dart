import 'package:flutter/material.dart';
import '../repositories/main_cash_precheck_repository.dart';
import '../repositories/main_cashier_shift_repository.dart';
import '../repositories/main_operations_repository.dart';
import '../screens/main_cashier_shift_screen.dart';

/// A fresh GET permits opening the form; the payment command still revalidates on the server.
Future<bool> ensureCashPrecheck(
  BuildContext context,
  MainOperationsRepository operations,
  String branchId,
) async {
  final repo = MainCashPrecheckRepository(operations, branchId);
  while (context.mounted) {
    final result = await repo.check();
    if (!context.mounted) return false;
    if (result.allowed) return true;
    final open = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Chưa thể thu tiền mặt'),
        content: Text(
          result.needsOpenShift
              ? 'Bạn cần mở ca thu ngân tại chi nhánh này trước khi nhận tiền mặt.'
              : 'Hệ thống chưa sẵn sàng kiểm tra ca thu ngân. Vui lòng thử lại sau.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Quay lại'),
          ),
          if (result.needsOpenShift)
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Mở ca thu ngân'),
            ),
        ],
      ),
    );
    if (open != true || !context.mounted) return false;
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => MainCashierShiftScreen(
          repository: MainCashierShiftRepository(operations.identity, branchId),
          branchName: 'Ca thu ngân tại chi nhánh hiện tại',
        ),
      ),
    );
    // Returning from the route does not prove a shift opened. Always check again.
  }
  return false;
}
