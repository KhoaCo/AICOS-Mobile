import 'dart:convert';

import 'main_settlement.dart';
import 'session_close_eligibility.dart';
import 'table_model.dart';

/// Snapshot identity, not a Bill version or permission to collect/close.
String sessionPaymentReviewScope(TableModel table) {
  final rounds = [...table.orders]..sort((a, b) => a.code.compareTo(b.code));
  return jsonEncode([
    table.id,
    table.activeSessionId,
    [
      for (final order in rounds) [order.code, order.amount, order.isCancelled],
    ],
  ]);
}

class SessionPaymentReviewLine {
  const SessionPaymentReviewLine({required this.orderCode, this.settlement});
  final String orderCode;
  final MainSettlement? settlement;
}

class SessionPaymentReview {
  const SessionPaymentReview({
    required this.scope,
    required this.lines,
    this.closeEligibility,
  });
  final String scope;
  final List<SessionPaymentReviewLine> lines;
  final SessionCloseEligibility? closeEligibility;
  bool get incomplete =>
      lines.isEmpty || lines.any((line) => line.settlement == null);
  bool get pending => lines.any(
    (line) =>
        line.settlement?.state == 'Pending' ||
        line.settlement?.hasPendingPayments == true,
  );
  bool get needsReconciliation => lines.any(
    (line) =>
        line.settlement?.state == 'ReconciliationRequired' ||
        line.settlement?.hasUnresolvedRefunds == true,
  );
  bool matches(TableModel table) => scope == sessionPaymentReviewScope(table);
}
