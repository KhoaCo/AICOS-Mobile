import 'package:aicos_mobile/desktop/desktop_takeaway_controller.dart'
    show emailFromNote, phoneFromNote, takeawayNote;
import 'package:aicos_mobile/models/main_customer_lookup.dart'
    show normalizePhone;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'cashier_api_fake.dart';
import 'desktop_takeaway_test.dart'
    show addProduct, openTakeaway, selectOrder, sendOrder, startTakeawayOrder;

Map<String, dynamic> _member({
  String phone = '0901234567',
  String name = 'Trần Minh',
  String tier = 'Gold',
  int points = 320,
  String userId = 'user-minh',
}) => {
  'id': 'cust-$userId',
  'userId': userId,
  'fullName': name,
  'email': '$userId@example.com',
  'phone': phone,
  'tier': tier,
  'pointsBalance': points,
  'lifetimePoints': points,
};

Future<void> _type(WidgetTester tester, String key, String text) async {
  await tester.enterText(find.byKey(Key(key)), text);
  await tester.pump();
  // The lookup waits a moment after the last key.
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, String key) async {
  final finder = find.byKey(Key(key));
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

bool _sendEnabled(WidgetTester tester) =>
    tester
        .widget<FilledButton>(find.byKey(const Key('order-send')))
        .onPressed !=
    null;

void main() {
  group('phone numbers', () {
    test('are compared by their digits, whatever way they are written', () {
      expect(normalizePhone('0901 234 567'), '0901234567');
      expect(normalizePhone('+84 901.234.567'), '0901234567');
      expect(normalizePhone('84901234567'), '0901234567');
      expect(normalizePhone('0901-234-567'), '0901234567');
      expect(normalizePhone(''), '');
    });

    test('are written into the note of the order and read back from it', () {
      expect(
        takeawayNote(counter: false, name: 'Lan', phone: '0901234567'),
        'Tên nhận hàng: Lan\nSĐT: 0901234567',
      );
      expect(
        takeawayNote(counter: true, name: '', phone: '0901234567'),
        'Đơn tại quầy\nSĐT: 0901234567',
      );
      expect(takeawayNote(counter: false, name: '', phone: ''), isNull);
      expect(
        takeawayNote(counter: true, name: 'Lan'),
        'Đơn tại quầy\nTên nhận hàng: Lan',
      );
      expect(
        phoneFromNote('Tên nhận hàng: Lan\nSĐT: 0901234567'),
        '0901234567',
      );
      expect(phoneFromNote('Tên nhận hàng: Lan'), isNull);
      expect(
        takeawayNote(counter: false, name: 'Lan', email: 'lan@gmail.com'),
        'Tên nhận hàng: Lan\nEmail: lan@gmail.com',
      );
      expect(
        emailFromNote('Tên nhận hàng: Lan\nEmail: lan@gmail.com'),
        'lan@gmail.com',
      );
      expect(emailFromNote('SĐT: 0901234567'), isNull);
      expect(phoneFromNote(null), isNull);
    });
  });

  group('the phone of a takeaway or counter customer', () {
    testWidgets('a number that belongs to a member shows "khách quen" and links '
        'the order to the account', (tester) async {
      final api = CashierApi()..members.add(_member());
      await pumpCashier(tester, api: api);
      await startTakeawayOrder(tester);
      await addProduct(tester, 'prod-1');
      expect(find.byKey(const Key('takeaway-phone')), findsOneWidget);

      await _type(tester, 'takeaway-phone', '+84 901 234 567');
      // The Backend is asked for the last nine digits, which match either way of writing the number.
      expect(api.customerQueries.single['search'], '901234567');
      // A card: the name, "Khách quen" and "Đã có tài khoản", then the tier and the points.
      expect(find.byKey(const Key('customer-lookup-member')), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const Key('customer-name'))).data,
        'Trần Minh',
      );
      expect(find.text('Khách quen'), findsOneWidget);
      expect(find.text('Đã có tài khoản'), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const Key('customer-tier-points'))).data,
        'Hạng Vàng • 320 điểm',
      );
      // The name was empty, so the member's name is filled in.
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('takeaway-name')))
            .controller!
            .text,
        'Trần Minh',
      );

      await sendOrder(tester);
      final body = api.orderPosts.single.body;
      expect(body['customerId'], 'user-minh');
      expect(body['note'], 'Tên nhận hàng: Trần Minh\nSĐT: 0901234567');
      // The next customer starts clean.
      expect(find.byKey(const Key('customer-lookup-member')), findsNothing);
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('takeaway-phone')))
            .controller!
            .text,
        isEmpty,
      );
    });

    testWidgets('a name the cashier already typed is kept', (tester) async {
      final api = CashierApi()..members.add(_member());
      await pumpCashier(tester, api: api);
      await startTakeawayOrder(tester);
      await addProduct(tester, 'prod-1');
      await tester.enterText(
        find.byKey(const Key('takeaway-name')),
        'Anh Minh',
      );
      await tester.pump();
      await _type(tester, 'takeaway-phone', '0901234567');
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('takeaway-name')))
            .controller!
            .text,
        'Anh Minh',
      );
    });

    testWidgets('a number nobody has is "khách lạ": no account is linked, the '
        'number is still written into the order', (tester) async {
      final api = CashierApi()..members.add(_member());
      await pumpCashier(tester, api: api);
      await startTakeawayOrder(tester);
      await addProduct(tester, 'prod-1');
      await _type(tester, 'takeaway-phone', '0912 345 678');
      expect(find.byKey(const Key('customer-lookup-stranger')), findsOneWidget);
      expect(find.text('Khách lạ'), findsOneWidget);
      expect(find.text('Chưa có tài khoản'), findsOneWidget);

      await sendOrder(tester);
      final body = api.orderPosts.single.body;
      expect(body.containsKey('customerId'), isFalse);
      expect(body['note'], 'SĐT: 0912345678');
    });

    testWidgets('a number two accounts share links nobody', (tester) async {
      final api = CashierApi()
        ..members.addAll([
          _member(),
          _member(userId: 'user-other', name: 'Người khác'),
        ]);
      await pumpCashier(tester, api: api);
      await startTakeawayOrder(tester);
      await addProduct(tester, 'prod-1');
      await _type(tester, 'takeaway-phone', '0901234567');
      expect(find.byKey(const Key('customer-lookup-shared')), findsOneWidget);
      await sendOrder(tester);
      expect(api.orderPosts.single.body.containsKey('customerId'), isFalse);
    });

    testWidgets('a number only another way of writing matches is found', (
      tester,
    ) async {
      final api = CashierApi()..members.add(_member(phone: '+84901234567'));
      await pumpCashier(tester, api: api);
      await startTakeawayOrder(tester);
      await addProduct(tester, 'prod-1');
      await _type(tester, 'takeaway-phone', '0901234567');
      expect(find.byKey(const Key('customer-lookup-member')), findsOneWidget);
    });

    testWidgets('a part of a number is not looked up and cannot be sent', (
      tester,
    ) async {
      final api = CashierApi()..members.add(_member());
      await pumpCashier(tester, api: api);
      await startTakeawayOrder(tester);
      await addProduct(tester, 'prod-1');
      await _type(tester, 'takeaway-phone', '09012');
      expect(api.customerQueries, isEmpty);
      expect(find.text('Số điện thoại cần đủ 10 số.'), findsOneWidget);
      expect(_sendEnabled(tester), isFalse);
      // Clearing the phone is allowed: it is optional.
      await _type(tester, 'takeaway-phone', '');
      expect(_sendEnabled(tester), isTrue);
    });

    testWidgets(
      'letters without an "@" are neither a phone nor an email and cannot be sent',
      (tester) async {
        final api = CashierApi();
        await pumpCashier(tester, api: api);
        await startTakeawayOrder(tester);
        await addProduct(tester, 'prod-1');
        await _type(tester, 'takeaway-phone', '09ab01');
        expect(api.customerQueries, isEmpty);
        expect(
          find.text('Nhập số điện thoại, hoặc email có dấu @.'),
          findsOneWidget,
        );
        expect(_sendEnabled(tester), isFalse);
      },
    );

    testWidgets(
      'a Gmail that belongs to a member links the order to the account for its points and is written into the note',
      (tester) async {
        final api = CashierApi()..members.add(_member());
        await pumpCashier(tester, api: api);
        await startTakeawayOrder(tester);
        await addProduct(tester, 'prod-1');
        expect(
          find.text('Thông tin khách hàng (SĐT hoặc Gmail để tích điểm)'),
          findsOneWidget,
        );

        await _type(tester, 'takeaway-phone', ' User-Minh@Example.com ');
        expect(api.customerQueries.single['search'], 'user-minh@example.com');
        expect(find.byKey(const Key('customer-lookup-member')), findsOneWidget);
        expect(
          tester.widget<Text>(find.byKey(const Key('customer-name'))).data,
          'Trần Minh',
        );

        await sendOrder(tester);
        final body = api.orderPosts.single.body;
        expect(body['customerId'], 'user-minh');
        expect(
          body['note'],
          'Tên nhận hàng: Trần Minh\nEmail: user-minh@example.com',
        );
      },
    );

    testWidgets(
      'an email nobody has is "khách lạ", and one that is only part of a member\'s email links nobody',
      (tester) async {
        final api = CashierApi()..members.add(_member());
        await pumpCashier(tester, api: api);
        await startTakeawayOrder(tester);
        await addProduct(tester, 'prod-1');
        await _type(tester, 'takeaway-phone', 'minh@example.com');
        // The Backend search matches "user-minh@example.com" too; only the whole address counts.
        expect(
          find.byKey(const Key('customer-lookup-stranger')),
          findsOneWidget,
        );
        await sendOrder(tester);
        expect(api.orderPosts.single.body['customerId'], isNull);
      },
    );

    testWidgets(
      'an email that is not whole is not looked up and cannot be sent',
      (tester) async {
        final api = CashierApi()..members.add(_member());
        await pumpCashier(tester, api: api);
        await startTakeawayOrder(tester);
        await addProduct(tester, 'prod-1');
        await _type(tester, 'takeaway-phone', 'minh@gmail');
        expect(api.customerQueries, isEmpty);
        expect(
          find.text('Email chưa đúng (ví dụ: ten@gmail.com).'),
          findsOneWidget,
        );
        expect(_sendEnabled(tester), isFalse);
      },
    );

    testWidgets('when the Backend cannot be asked the order can still be sent '
        'with the number, and the lookup can be tried again', (tester) async {
      final api = CashierApi()
        ..members.add(_member())
        ..customerLookupFails = true;
      await pumpCashier(tester, api: api);
      await startTakeawayOrder(tester);
      await addProduct(tester, 'prod-1');
      await _type(tester, 'takeaway-phone', '0901234567');
      expect(find.byKey(const Key('customer-lookup-failed')), findsOneWidget);
      expect(_sendEnabled(tester), isTrue);

      api.customerLookupFails = false;
      await _tap(tester, 'customer-lookup-retry');
      expect(find.byKey(const Key('customer-lookup-member')), findsOneWidget);
      expect(find.byKey(const Key('customer-lookup-failed')), findsNothing);
    });

    testWidgets('a counter order carries the phone too', (tester) async {
      final api = CashierApi();
      await pumpCashier(tester, api: api);
      await openTakeaway(tester);
      await tester.tap(find.byKey(const Key('takeaway-new-counter')));
      await settle(tester);
      await tester.pumpAndSettle();
      await addProduct(tester, 'prod-1');
      await _type(tester, 'takeaway-phone', '0901234567');
      await sendOrder(tester);
      expect(
        api.orderPosts.single.body['note'],
        'Đơn tại quầy\nSĐT: 0901234567',
      );
    });
  });

  group('the voucher of a takeaway or counter order', () {
    testWidgets('a code the Backend accepts shows what it takes off and is '
        'sent with the order', (tester) async {
      final api = CashierApi()..voucherCodes['GIAM10K'] = 10000;
      await pumpCashier(tester, api: api);
      await startTakeawayOrder(tester);
      await addProduct(tester, 'prod-1');
      expect(find.byKey(const Key('voucher-code')), findsOneWidget);

      await tester.enterText(find.byKey(const Key('voucher-code')), 'GIAM10K');
      await tester.pump();
      await _tap(tester, 'voucher-apply');
      final check = api.voucherChecks.single;
      expect(check['code'], 'GIAM10K');
      expect(check['orderAmount'], 45000);
      expect(check['branchId'], 'branch-id');
      expect(check.containsKey('customerId'), isFalse);
      final result = tester.widget<Text>(
        find.byKey(const Key('voucher-result')),
      );
      expect(result.data, 'GIAM10K • Giảm 10.000đ');
      // The footer works the discount out: what the customer pays is under it.
      expect(find.text('Giảm giá (GIAM10K)'), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const Key('order-discount'))).data,
        '-10.000đ',
      );
      expect(find.text('Tổng thanh toán'), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const Key('order-total'))).data,
        '35.000đ',
      );

      await sendOrder(tester);
      expect(api.orderPosts.single.body['promotionCode'], 'GIAM10K');
      // The next order starts without a code.
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('voucher-code')))
            .controller!
            .text,
        isEmpty,
      );
    });

    testWidgets('the member the phone belongs to is named when the code is '
        'checked', (tester) async {
      final api = CashierApi()
        ..members.add(_member())
        ..voucherCodes['GIAM10K'] = 10000;
      await pumpCashier(tester, api: api);
      await startTakeawayOrder(tester);
      await addProduct(tester, 'prod-1');
      await _type(tester, 'takeaway-phone', '0901234567');
      await tester.enterText(find.byKey(const Key('voucher-code')), 'GIAM10K');
      await tester.pump();
      await _tap(tester, 'voucher-apply');
      expect(api.voucherChecks.single['customerId'], 'user-minh');
    });

    testWidgets('a code the Backend refuses says so and is not sent', (
      tester,
    ) async {
      final api = CashierApi();
      await pumpCashier(tester, api: api);
      await startTakeawayOrder(tester);
      await addProduct(tester, 'prod-1');
      await tester.enterText(find.byKey(const Key('voucher-code')), 'SAIMA');
      await tester.pump();
      await _tap(tester, 'voucher-apply');
      expect(
        find.text('Không có mã này hoặc mã không dùng được ở chi nhánh này.'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('voucher-result')), findsNothing);
      expect(_sendEnabled(tester), isFalse);
    });

    testWidgets('a code that was typed but not checked holds the order back', (
      tester,
    ) async {
      final api = CashierApi()..voucherCodes['GIAM10K'] = 10000;
      await pumpCashier(tester, api: api);
      await startTakeawayOrder(tester);
      await addProduct(tester, 'prod-1');
      expect(_sendEnabled(tester), isTrue);
      await tester.enterText(find.byKey(const Key('voucher-code')), 'GIAM10K');
      await tester.pump();
      expect(find.byKey(const Key('voucher-pending')), findsOneWidget);
      expect(_sendEnabled(tester), isFalse);
      // Emptying the box lets the order go without a voucher.
      await tester.enterText(find.byKey(const Key('voucher-code')), '');
      await tester.pump();
      expect(_sendEnabled(tester), isTrue);
    });

    testWidgets('the code is checked again when the cart changes, so the '
        'discount shown stays the one the order gets', (tester) async {
      final api = CashierApi()..voucherCodes['GIAM10K'] = 10000;
      await pumpCashier(tester, api: api);
      await startTakeawayOrder(tester);
      await addProduct(tester, 'prod-1');
      await tester.enterText(find.byKey(const Key('voucher-code')), 'GIAM10K');
      await tester.pump();
      await _tap(tester, 'voucher-apply');
      expect(api.voucherChecks, hasLength(1));

      await addProduct(tester, 'prod-2');
      await tester.pumpAndSettle();
      expect(api.voucherChecks, hasLength(2));
      expect(api.voucherChecks.last['orderAmount'], 94000);
      expect(
        tester.widget<Text>(find.byKey(const Key('order-total'))).data,
        '84.000đ',
      );
    });

    testWidgets('the cross on the phone empties it and forgets the customer', (
      tester,
    ) async {
      final api = CashierApi()..members.add(_member());
      await pumpCashier(tester, api: api);
      await startTakeawayOrder(tester);
      await addProduct(tester, 'prod-1');
      expect(find.byKey(const Key('takeaway-phone-clear')), findsNothing);
      await _type(tester, 'takeaway-phone', '0901234567');
      expect(find.byKey(const Key('customer-lookup-member')), findsOneWidget);
      await _tap(tester, 'takeaway-phone-clear');
      expect(find.byKey(const Key('customer-lookup-member')), findsNothing);
      expect(find.byKey(const Key('takeaway-phone-clear')), findsNothing);
      await sendOrder(tester);
      expect(api.orderPosts.single.body.containsKey('customerId'), isFalse);
    });

    testWidgets('"Bỏ mã" drops an accepted code', (tester) async {
      final api = CashierApi()..voucherCodes['GIAM10K'] = 10000;
      await pumpCashier(tester, api: api);
      await startTakeawayOrder(tester);
      await addProduct(tester, 'prod-1');
      await tester.enterText(find.byKey(const Key('voucher-code')), 'GIAM10K');
      await tester.pump();
      await _tap(tester, 'voucher-apply');
      await _tap(tester, 'voucher-clear');
      expect(find.byKey(const Key('voucher-result')), findsNothing);
      await sendOrder(tester);
      expect(api.orderPosts.single.body.containsKey('promotionCode'), isFalse);
    });

    testWidgets('a code cannot be checked against an empty cart', (
      tester,
    ) async {
      final api = CashierApi()..voucherCodes['GIAM10K'] = 10000;
      await pumpCashier(tester, api: api);
      await startTakeawayOrder(tester);
      await tester.enterText(find.byKey(const Key('voucher-code')), 'GIAM10K');
      await tester.pump();
      await _tap(tester, 'voucher-apply');
      expect(api.voucherChecks, isEmpty);
      expect(find.text('Thêm món vào giỏ trước khi áp mã.'), findsOneWidget);
    });
  });

  group('who the customer of an order is, in its detail', () {
    Future<void> open(WidgetTester tester, CashierApi api) async {
      await pumpCashier(tester, api: api);
      await openTakeaway(tester);
      await selectOrder(tester, 'TA-001');
    }

    testWidgets('an order linked to an account says "Khách quen"', (
      tester,
    ) async {
      await open(
        tester,
        CashierApi()..addTakeaway(phone: '0901234567', customerId: 'user-minh'),
      );
      expect(find.byKey(const Key('takeaway-customer-member')), findsOneWidget);
      expect(find.byKey(const Key('takeaway-customer-stranger')), findsNothing);
      expect(find.text('SĐT 0901234567'), findsOneWidget);
    });

    testWidgets('an order with a phone and no account says "Khách lạ"', (
      tester,
    ) async {
      await open(tester, CashierApi()..addTakeaway(phone: '0912345678'));
      expect(find.byKey(const Key('takeaway-customer-member')), findsNothing);
      expect(
        find.byKey(const Key('takeaway-customer-stranger')),
        findsOneWidget,
      );
      expect(find.text('SĐT 0912345678'), findsOneWidget);
    });

    testWidgets(
      'an order with neither says nothing about who the customer is',
      (tester) async {
        await open(tester, CashierApi()..addTakeaway());
        expect(find.byKey(const Key('takeaway-customer-member')), findsNothing);
        expect(
          find.byKey(const Key('takeaway-customer-stranger')),
          findsNothing,
        );
        expect(find.byKey(const Key('takeaway-customer-phone')), findsNothing);
      },
    );
  });
}
