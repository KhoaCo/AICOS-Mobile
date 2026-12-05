import 'package:flutter/material.dart';

import '../../desktop/desktop_cashier_controller.dart';
import 'session_discount_dialog.dart';

/// Opens the discount of a table's session, then reads the bill again so the totals show what the Backend now says.
Future<void> openSessionDiscount(
  BuildContext context,
  DesktopCashierController controller, {
  required String sessionId,
  required String tableCode,
}) async {
  await showSessionDiscountDialog(
    context,
    repository: controller.operations.sessionDiscount(
      sessionId,
      controller.branchId,
    ),
    tableCode: tableCode,
  );
  await controller.reloadBill();
}
