import 'dart:async';

import 'package:aicos_mobile/models/session_bill_view.dart';
import 'package:aicos_mobile/models/table_model.dart';
import 'package:aicos_mobile/services/session_estimate_document.dart';
import 'package:aicos_mobile/widgets/billing/session_estimate_export.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'session_bill_detail_screen_test.dart' show billTable;

void main() {
  SessionEstimateDocument buildDocument() {
    final table = billTable();
    return SessionEstimateDocument(
      table: table,
      lines: sessionBillLines(table),
      amounts: const SessionBillAmounts(
        total: 235000,
        paid: 30000,
        due: 205000,
      ),
      preparedAt: DateTime(2026, 11, 13, 10),
      branchName: '<script>alert("x")</script>',
      staffName: 'An & Bình',
    );
  }

  test(
    'portable estimate retains rows, quantities and source prices without debt',
    () {
      final html = buildDocument().html;
      expect(html, contains('<th>SL</th>'));
      expect(html, contains('90.000đ'));
      expect(html, contains('235.000đ'));
      expect(html, contains('Đường 50%'));
      expect(html, contains('Đường 70%'));
      expect(html, contains('Không ống hút'));
      expect(html, contains('Chưa có dữ liệu')); // Never invent tax/discount.
      expect(html, contains('>HÓA ĐƠN<'));
      expect(html, isNot(contains('CHƯA THANH TOÁN')));
      expect(html, isNot(contains('Còn phải thu')));
      expect(html, isNot(contains('205.000')));
      expect(html, isNot(contains('30.000')));
      expect(html, isNot(contains('ĐÃ THANH TOÁN')));
    },
  );

  test('estimate shows the Backend manual discount and the net total', () {
    final table = billTable();
    final html = SessionEstimateDocument(
      table: table,
      lines: sessionBillLines(table),
      amounts: const SessionBillAmounts(
        subtotal: 235000,
        discount: 10000,
        total: 225000,
      ),
      preparedAt: DateTime(2026, 11, 24, 10),
    ).html;
    expect(html, contains('Giảm giá'));
    expect(html, contains('10.000đ'));
    expect(html, contains('235.000đ')); // subtotal
    expect(html, contains('225.000đ')); // net total after discount
    expect(html, isNot(contains('Còn phải thu')));
  });

  test(
    'receipt escapes injected text and has no scripts or network assets',
    () {
      final html = buildDocument().html;
      expect(html, contains('&lt;script&gt;'));
      expect(html, contains('An &amp; Bình'));
      expect(html, isNot(contains('<script>')));
      expect(html, isNot(contains('http://')));
      expect(html, isNot(contains('https://')));
      expect(html, isNot(contains('window.print')));
    },
  );

  test('missing total or invalid quantities cannot produce a receipt', () {
    final table = billTable();
    expect(
      () => SessionEstimateDocument(
        table: table,
        lines: sessionBillLines(table),
        amounts: const SessionBillAmounts(),
        preparedAt: DateTime(2026),
      ),
      throwsFormatException,
    );
    expect(
      () => SessionEstimateDocument(
        table: table,
        lines: [
          (
            order: table.orders.first,
            item: const OrderItem(
              name: 'Sai',
              quantity: 0,
              unitPrice: 10,
              options: '',
              status: OrderItemStatus.waiting,
            ),
          ),
        ],
        amounts: const SessionBillAmounts(total: 10),
        preparedAt: DateTime(2026),
      ),
      throwsFormatException,
    );
  });

  testWidgets('export is single-flight and never claims printer success', (
    tester,
  ) async {
    var copies = 0;
    String? copied;
    final pendingCopy = Completer<void>();
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copies++;
          copied = (call.arguments as Map)['text'] as String;
          await pendingCopy.future;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SessionEstimateExport(buildDocument: buildDocument),
        ),
      ),
    );
    await tester.tap(find.text('Sao chép bản in HTML'));
    await tester.tap(find.byType(OutlinedButton));
    pendingCopy.complete();
    await tester.pumpAndSettle();
    expect(copies, 1);
    expect(copied, contains('>HÓA ĐƠN<'));
    expect(find.textContaining('Chưa gửi máy in'), findsOneWidget);
  });
}
