import 'dart:async';
import 'dart:convert';

import 'package:aicos_mobile/models/session_discount.dart';
import 'package:aicos_mobile/repositories/main_operations_repository.dart';
import 'package:aicos_mobile/repositories/main_session_discount_repository.dart';
import 'package:aicos_mobile/screens/main_session_discount_screen.dart';
import 'package:aicos_mobile/services/main_backend_client.dart';
import 'package:aicos_mobile/theme/app_theme.dart';
import 'package:aicos_mobile/widgets/billing/session_discount_form.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'fixtures/main_operations_fixtures.dart' show jsonResponse;
import 'table_transfer_split_test.dart' show identity;

class DiscountApi {
  int readStatus = 200, writeStatus = 200, revision = 0, discount = 0;
  bool lostAck = false, lockOnReadAfterSave = false, reviewRequired = false;
  String? blocked, wrongBranch, key, mode;
  num? value;
  final writes = <http.Request>[];
  Map<String, dynamic> view() => {
    'sessionId': 'session-1',
    'branchId': wrongBranch ?? 'branch-id',
    'tableCode': 'S01',
    'fingerprint': (revision == 0 ? 'a' : 'b') * 64,
    'revision': revision,
    'subtotal': 100000,
    'discount': discount,
    'total': 100000 - discount,
    'canEdit': blocked == null,
    'reviewRequired': reviewRequired,
    'reasonCode': blocked,
    'mode': mode,
    'value': value,
    'operationId': revision == 0 ? null : 'operation-$revision',
  };
  Future<http.Response> handle(http.Request request) async {
    if (request.method == 'GET') {
      if (revision > 0 && lockOnReadAfterSave) blocked = 'discount.locked';
      return jsonResponse(view(), readStatus);
    }
    expect(request.method, 'PUT');
    expect(
      request.url.path,
      '/api/v1/orders/qr/sessions/session-1/manual-discount',
    );
    writes.add(request);
    if (writeStatus != 200) {
      return jsonResponse({'errorCode': 'discount.stale'}, writeStatus);
    }
    final currentKey = request.headers['Idempotency-Key'];
    if (key != currentKey) {
      key = currentKey;
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      mode = body['mode'] as String;
      value = body['value'] as num;
      discount = mode == 'AMOUNT'
          ? value!.toInt()
          : (100000 * value! / 100).floor();
      revision++;
    }
    if (lostAck) {
      lostAck = false;
      throw TimeoutException('Response lost after commit');
    }
    return jsonResponse(view());
  }

  Future<MainSessionDiscountRepository> repository() async =>
      MainSessionDiscountRepository(
        MainOperationsRepository(await identity(handle)),
        'session-1',
        'branch-id',
      );
}

void main() {
  test(
    'zero explicitly removes an existing discount instead of stacking',
    () async {
      final api = DiscountApi();
      final repo = await api.repository();
      await repo.refresh();
      await repo.save('AMOUNT', 10000, 'Khách thân thiết');
      await repo.save('AMOUNT', 0, 'Gỡ giảm giá theo yêu cầu');
      expect(repo.view!.discount, 0);
      expect(repo.view!.total, 100000);
      expect(api.revision, 2);
      expect(api.writes, hasLength(2));
    },
  );

  testWidgets(
    'changed bill displays mandatory review without automatically saving',
    (tester) async {
      final api = DiscountApi()..reviewRequired = true;
      final repo = await api.repository();
      await tester.pumpWidget(
        MaterialApp(home: MainSessionDiscountScreen(repository: repo)),
      );
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Kiểm tra và lưu lại mức giảm trước khi thu tiền'),
        findsOneWidget,
      );
      expect(find.byType(TextFormField), findsNWidgets(2));
      expect(api.writes, isEmpty);
    },
  );
  test(
    'a past commit receipt is followed by a fresh read before more editing',
    () async {
      final api = DiscountApi()..lockOnReadAfterSave = true;
      final repo = await api.repository();
      await repo.refresh();
      final view = await repo.save('AMOUNT', 10000, 'Khách thân thiết');
      expect(view.canEdit, isFalse);
      expect(view.reasonCode, 'discount.locked');
      expect(() => repo.save('AMOUNT', 20000, 'Thử thay đổi'), throwsException);
      expect(api.writes, hasLength(1));
    },
  );
  test('lost ACK retains same key/body; retry cannot stack discount', () async {
    final api = DiscountApi()..lostAck = true;
    final repo = await api.repository();
    await repo.refresh();
    await expectLater(
      repo.save('AMOUNT', 10000, 'Khách thân thiết'),
      throwsA(isA<MainBackendException>()),
    );
    expect(repo.uncertain, isTrue);
    expect(repo.view, isNull);
    await repo.refresh();
    expect(repo.view!.total, 90000);
    expect(repo.uncertain, isTrue);
    await repo.retry();
    expect(repo.uncertain, isFalse);
    expect(api.revision, 1);
    expect(api.writes.map((r) => r.body).toSet(), hasLength(1));
    expect(
      api.writes.map((r) => r.headers['Idempotency-Key']).toSet(),
      hasLength(1),
    );
  });

  test('stale rejection invalidates quote and requires refresh', () async {
    final api = DiscountApi()..writeStatus = 409;
    final repo = await api.repository();
    await repo.refresh();
    await expectLater(
      repo.save('AMOUNT', 10000, 'Khách thân thiết'),
      throwsA(isA<MainBackendException>()),
    );
    expect(repo.uncertain, isFalse);
    expect(repo.view, isNull);
    expect(
      () => repo.save('AMOUNT', 10000, 'Khách thân thiết'),
      throwsException,
    );
    expect(api.writes, hasLength(1));
  });

  test('foreign branch and missing permission cannot mutate', () async {
    final api = DiscountApi()..wrongBranch = 'other';
    final repo = await api.repository();
    await expectLater(repo.refresh(), throwsFormatException);
    expect(repo.view, isNull);
    expect(() => repo.save('AMOUNT', 1000, 'Test reason'), throwsException);
    expect(api.writes, isEmpty);
  });

  test(
    'local validation rejects zero-total, fraction VND and missing reason',
    () async {
      final api = DiscountApi();
      final repo = await api.repository();
      await repo.refresh();
      for (final value in [-1, 1.5, 100000]) {
        expect(
          () => repo.save('AMOUNT', value, 'Test reason'),
          throwsException,
        );
      }
      expect(() => repo.save('PERCENT', 100, 'Test reason'), throwsException);
      expect(() => repo.save('PERCENT', 1.111, 'Test reason'), throwsException);
      expect(() => repo.save('AMOUNT', 1000, ' '), throwsException);
      expect(api.writes, isEmpty);
    },
  );

  for (final width in [360.0, 393.0, 430.0]) {
    testWidgets('discount form saves server-confirmed percentage at $width', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(Size(width, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final api = DiscountApi();
      final repo = await api.repository();
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MainSessionDiscountScreen(repository: repo),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Phần trăm (%)'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, '10,5');
      await tester.enterText(
        find.byType(TextFormField).last,
        'Khách hàng thân thiết',
      );
      await tester.ensureVisible(find.text('Lưu giảm giá'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lưu giảm giá'));
      await tester.pumpAndSettle();
      expect(api.writes, isEmpty);
      await tester.tap(find.text('Xác nhận'));
      await tester.pumpAndSettle();
      expect(api.writes, hasLength(1));
      expect(repo.view!.total, 89500);
      expect(find.text('Tổng thanh toán: 89.500đ'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('remove button needs a reason and confirmation, then removes', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final api = DiscountApi();
    final repo = await api.repository();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MainSessionDiscountScreen(repository: repo),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Gỡ giảm giá'), findsNothing);

    await tester.enterText(find.byType(TextFormField).first, '10000');
    await tester.enterText(find.byType(TextFormField).last, 'Khách thân thiết');
    await tester.ensureVisible(find.text('Lưu giảm giá'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lưu giảm giá'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xác nhận'));
    await tester.pumpAndSettle();
    expect(api.writes, hasLength(1));
    expect(repo.view!.discount, 10000);

    await tester.ensureVisible(find.text('Gỡ giảm giá'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gỡ giảm giá'));
    await tester.pumpAndSettle();
    expect(find.text('Nhập lý do tối thiểu 5 ký tự.'), findsOneWidget);
    expect(find.text('Gỡ giảm giá?'), findsNothing);
    expect(api.writes, hasLength(1));

    await tester.enterText(find.byType(TextFormField).last, 'Khách đổi ý');
    await tester.tap(find.text('Gỡ giảm giá'));
    await tester.pumpAndSettle();
    expect(find.text('Gỡ giảm giá?'), findsOneWidget);
    await tester.tap(find.text('Quay lại'));
    await tester.pumpAndSettle();
    expect(api.writes, hasLength(1));

    await tester.tap(find.text('Gỡ giảm giá'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xác nhận'));
    await tester.pumpAndSettle();
    expect(api.writes, hasLength(2));
    expect(
      (jsonDecode(api.writes.last.body) as Map<String, dynamic>)['value'],
      0,
    );
    expect(repo.view!.discount, 0);
    expect(repo.view!.total, 100000);
    expect(find.text('Gỡ giảm giá'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('quick picks fill amount and reason and save the same command', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final api = DiscountApi();
    final repo = await api.repository();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MainSessionDiscountScreen(repository: repo),
      ),
    );
    await tester.pumpAndSettle();

    String field(int index) => tester
        .widget<TextFormField>(find.byType(TextFormField).at(index))
        .controller!
        .text;

    await tester.ensureVisible(find.text('20.000đ'));
    await tester.tap(find.text('20.000đ'));
    await tester.pumpAndSettle();
    expect(field(0), '20000');
    await tester.ensureVisible(find.text('Khách thân thiết'));
    await tester.tap(find.text('Khách thân thiết'));
    await tester.pumpAndSettle();
    expect(field(1), 'Khách thân thiết');

    await tester.ensureVisible(find.text('Lưu giảm giá'));
    await tester.tap(find.text('Lưu giảm giá'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xác nhận'));
    await tester.pumpAndSettle();
    expect(api.writes, hasLength(1));
    final body = jsonDecode(api.writes.single.body) as Map<String, dynamic>;
    expect(body['mode'], 'AMOUNT');
    expect(body['value'], 20000);
    expect(body['reason'], 'Khách thân thiết');
    expect(repo.view!.discount, 20000);

    await tester.ensureVisible(find.text('Phần trăm (%)'));
    await tester.tap(find.text('Phần trăm (%)'));
    await tester.pumpAndSettle();
    expect(find.text('5.000đ'), findsNothing);
    for (final label in ['5%', '10%', '15%', '20%']) {
      expect(find.text(label), findsOneWidget);
    }
    await tester.tap(find.text('15%'));
    await tester.pumpAndSettle();
    expect(field(0), '15');
    await tester.ensureVisible(find.text('Khác'));
    await tester.tap(find.text('Khác'));
    await tester.pumpAndSettle();
    expect(field(1), isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('amount quick picks hide values not below the subtotal', (
    tester,
  ) async {
    final view = SessionDiscount.fromJson({
      'sessionId': 's',
      'branchId': 'b',
      'tableCode': 'S01',
      'fingerprint': 'a' * 64,
      'revision': 0,
      'subtotal': 30000,
      'discount': 0,
      'total': 30000,
      'canEdit': true,
      'reviewRequired': false,
      'reasonCode': null,
      'mode': null,
      'value': null,
      'operationId': null,
    });
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: SessionDiscountForm(
              view: view,
              onSubmit: (_, _, _) async {},
            ),
          ),
        ),
      ),
    );
    for (final label in ['5.000đ', '10.000đ', '20.000đ']) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.text('50.000đ'), findsNothing);
  });

  testWidgets(
    'disabled backend and promotion guard do not show editable form',
    (tester) async {
      final api = DiscountApi()..readStatus = 503;
      var repo = await api.repository();
      await tester.pumpWidget(
        MaterialApp(home: MainSessionDiscountScreen(repository: repo)),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('chưa bật giảm giá thủ công'), findsOneWidget);
      expect(find.byType(TextFormField), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      api.readStatus = 200;
      api.blocked = 'discount.promotion_exists';
      repo = await api.repository();
      await tester.pumpWidget(
        MaterialApp(home: MainSessionDiscountScreen(repository: repo)),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Chưa hỗ trợ cộng dồn'), findsOneWidget);
      expect(find.byType(TextFormField), findsNothing);
      expect(api.writes, isEmpty);
    },
  );

  testWidgets('lost response offers explicit same-command recovery', (
    tester,
  ) async {
    final api = DiscountApi()..lostAck = true;
    final repo = await api.repository();
    await tester.pumpWidget(
      MaterialApp(home: MainSessionDiscountScreen(repository: repo)),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, '10000');
    await tester.enterText(find.byType(TextFormField).last, 'Khách thân thiết');
    await tester.ensureVisible(find.text('Lưu giảm giá'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lưu giảm giá'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xác nhận'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Chưa rõ kết quả lưu'), findsOneWidget);
    expect(find.byType(TextFormField), findsNothing);
    await tester.ensureVisible(find.text('Xác minh yêu cầu cũ'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xác minh yêu cầu cũ'));
    await tester.pumpAndSettle();
    expect(repo.uncertain, isFalse);
    expect(repo.view!.total, 90000);
    expect(
      api.writes.map((r) => r.headers['Idempotency-Key']).toSet(),
      hasLength(1),
    );
    expect(api.revision, 1);
  });
}
