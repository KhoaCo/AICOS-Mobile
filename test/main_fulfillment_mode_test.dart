import 'package:aicos_mobile/models/main_operations.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> readyOrder() => {
  'id': 'order-1',
  'orderCode': 'BK-1',
  'status': 'Ready',
  'paymentStatus': 'Unpaid',
  'type': 'DineIn',
  'finalAmount': 100000,
  'createdAtUtc': '2026-11-07T08:00:00Z',
  'items': [],
};

void main() {
  test('legacy orders keep the whole-order delivery action', () {
    expect(MainOrder.fromJson(readyOrder()).canDeliver, isTrue);
  });
  test(
    'CupV1 and unknown modes cannot use the whole-order delivery button',
    () {
      for (final mode in ['CupV1', 'future-mode']) {
        final order = MainOrder.fromJson({
          ...readyOrder(),
          'fulfillmentMode': mode,
        });
        expect(order.canDeliver, isFalse);
        expect(order.paymentStatus, 'Unpaid');
        expect(order.amount, 100000);
      }
    },
  );
}
