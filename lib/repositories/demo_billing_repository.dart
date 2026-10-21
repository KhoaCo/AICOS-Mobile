import '../models/demo_table_repository.dart';
import '../models/table_model.dart';

enum BillingActionResult { success, invalidState, duplicate }

class DemoBillingRepository {
  DemoBillingRepository._();

  static final instance = DemoBillingRepository._();

  final _tables = DemoTableRepository.instance;
  final Set<String> _processing = {};

  Future<BillingActionResult> issueAndPrint({
    required String tableCode,
    required TableOrderRound order,
  }) async {
    if (!_processing.add(order.code)) return BillingActionResult.duplicate;
    try {
      final currentOrder = _currentOrder(tableCode, order.code);
      if (currentOrder == null) return BillingActionResult.invalidState;
      final bill =
          currentOrder.bill ??
          TableBill(
            code: '#BL-${currentOrder.code.replaceAll(RegExp(r'\D'), '')}',
            amount: currentOrder.amount,
            printStatus: BillPrintStatus.notIssued,
            paymentStatus: PaymentStatus.unpaid,
          );
      if (bill.paymentStatus == PaymentStatus.closed) {
        return BillingActionResult.invalidState;
      }
      _tables.updateOrderBill(
        tableCode: tableCode,
        orderCode: order.code,
        bill: bill.copyWith(printStatus: BillPrintStatus.printing),
      );
      await Future<void>.delayed(const Duration(milliseconds: 350));
      return _tables.updateOrderBill(
            tableCode: tableCode,
            orderCode: order.code,
            bill: bill.copyWith(printStatus: BillPrintStatus.succeeded),
          )
          ? BillingActionResult.success
          : BillingActionResult.invalidState;
    } finally {
      _processing.remove(order.code);
    }
  }

  BillingActionResult requestPayment({
    required String tableCode,
    required TableOrderRound order,
  }) => _setPaymentStatus(
    tableCode: tableCode,
    order: order,
    next: PaymentStatus.awaitingConfirmation,
    allowed: const {PaymentStatus.unpaid},
  );

  BillingActionResult confirmPayment({
    required String tableCode,
    required TableOrderRound order,
  }) => _setPaymentStatus(
    tableCode: tableCode,
    order: order,
    next: PaymentStatus.paid,
    allowed: const {PaymentStatus.unpaid, PaymentStatus.awaitingConfirmation},
  );

  BillingActionResult closeBill({
    required String tableCode,
    required TableOrderRound order,
  }) => _setPaymentStatus(
    tableCode: tableCode,
    order: order,
    next: PaymentStatus.closed,
    allowed: const {PaymentStatus.paid},
  );

  bool endSession(String tableCode) => _tables.endGuestSession(tableCode);

  BillingActionResult _setPaymentStatus({
    required String tableCode,
    required TableOrderRound order,
    required PaymentStatus next,
    required Set<PaymentStatus> allowed,
  }) {
    final bill = _currentOrder(tableCode, order.code)?.bill;
    if (bill == null || !allowed.contains(bill.paymentStatus)) {
      return BillingActionResult.invalidState;
    }
    return _tables.updateOrderBill(
          tableCode: tableCode,
          orderCode: order.code,
          bill: bill.copyWith(paymentStatus: next),
        )
        ? BillingActionResult.success
        : BillingActionResult.invalidState;
  }

  TableOrderRound? _currentOrder(String tableCode, String orderCode) {
    final table = _tables.findByCode(tableCode);
    if (table == null) return null;
    for (final order in table.orders) {
      if (order.code == orderCode) return order;
    }
    return null;
  }
}
