import 'package:aicos_mobile/models/demo_table_repository.dart';
import 'package:aicos_mobile/models/table_model.dart';
import 'package:aicos_mobile/repositories/demo_billing_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final tables = DemoTableRepository.instance;
  final billing = DemoBillingRepository.instance;

  tearDown(tables.resetDemoData);

  test('QR remains pending until cashier explicitly confirms payment', () {
    final order = tables.findByCode('S02')!.orders[1];

    expect(
      billing.requestPayment(tableCode: 'S02', order: order),
      BillingActionResult.success,
    );
    expect(
      tables.findByCode('S02')!.orders[1].bill!.paymentStatus,
      PaymentStatus.awaitingConfirmation,
    );
    expect(
      billing.confirmPayment(tableCode: 'S02', order: order),
      BillingActionResult.success,
    );
    expect(
      tables.findByCode('S02')!.orders[1].bill!.paymentStatus,
      PaymentStatus.paid,
    );
    expect(
      billing.confirmPayment(tableCode: 'S02', order: order),
      BillingActionResult.invalidState,
    );
  });

  test('issue print updates bill and paid bill can be closed', () async {
    final order = tables.findByCode('S02')!.orders[1];

    expect(
      await billing.issueAndPrint(tableCode: 'S02', order: order),
      BillingActionResult.success,
    );
    expect(
      tables.findByCode('S02')!.orders[1].bill!.printStatus,
      BillPrintStatus.succeeded,
    );
    expect(
      billing.confirmPayment(tableCode: 'S02', order: order),
      BillingActionResult.success,
    );
    expect(
      billing.closeBill(tableCode: 'S02', order: order),
      BillingActionResult.success,
    );
    expect(
      tables.findByCode('S02')!.orders[1].bill!.paymentStatus,
      PaymentStatus.closed,
    );
  });

  test('session only ends after all orders are paid', () {
    final order = tables.findByCode('S02')!.orders[1];

    expect(billing.endSession('S02'), isFalse);
    expect(
      billing.confirmPayment(tableCode: 'S02', order: order),
      BillingActionResult.success,
    );
    expect(billing.endSession('S02'), isTrue);
    expect(tables.findByCode('S02')!.status, TableStatus.cleaning);
  });
}
