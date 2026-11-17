import 'package:aicos_mobile/repositories/customer_receipt_repository.dart';
import 'package:aicos_mobile/services/customer_receipt_printer.dart';
import 'package:aicos_mobile/widgets/billing/session_paid_invoice_preview.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'fixtures/main_operations_fixtures.dart' show jsonResponse;
import 'session_bill_backend_integration_test.dart'
    show SessionBillApi, backendBill;

class ReceiptApi extends SessionBillApi {
  bool wrongBranch = false;
  final reads = <String>[];
  @override
  Future<http.Response> handle(http.Request request) async {
    if (request.method == 'GET') reads.add(request.url.path);
    if (request.url.path == '/api/v1/identity/branches/branch-id') {
      return jsonResponse({
        'id': wrongBranch ? 'foreign' : 'branch-id',
        'name': 'Chi nhánh test',
        'address': 'Địa chỉ từ Backend',
        'phone': '0900000000',
      });
    }
    return super.handle(request);
  }
}

void main() {
  testWidgets(
    'invoice print/reprint uses GET snapshots and branch API without financial writes',
    (tester) async {
      final api = ReceiptApi()
        ..current = backendBill(status: 'PAID', paymentStatus: 'SUCCEEDED');
      final repo = await api.billRepository();
      addTearDown(repo.dispose);
      await repo.refresh();
      var prints = 0;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        CustomerReceiptPrinter.channel,
        (call) async {
          prints++;
          return 'dialog_opened';
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          CustomerReceiptPrinter.channel,
          null,
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SessionPaidInvoicePreview(
              bill: repo.bill!,
              reloadBill: repo.invoice,
              loadStore: () =>
                  loadReceiptStore(repo.operations.identity, repo.branchId),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Chi nhánh test'), findsOneWidget);
      expect(find.text('Địa chỉ từ Backend'), findsOneWidget);
      for (var i = 0; i < 2; i++) {
        await tester.tap(find.text('In hóa đơn'));
        await tester.pumpAndSettle();
      }
      expect(prints, 2);
      expect(api.commands, isEmpty);
      expect(api.current['status'], 'PAID');
      expect(api.reads.where((path) => path.endsWith('/invoice')).length, 3);
      expect(api.reads.any((path) => path.contains('/receipt')), isFalse);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
  test(
    'wrong branch metadata is rejected, never printed under another store',
    () async {
      final api = ReceiptApi()..wrongBranch = true;
      final repo = await api.billRepository();
      addTearDown(repo.dispose);
      await expectLater(
        loadReceiptStore(repo.operations.identity, repo.branchId),
        throwsFormatException,
      );
      expect(api.commands, isEmpty);
    },
  );
}
