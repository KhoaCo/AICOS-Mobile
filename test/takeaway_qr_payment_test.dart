import 'dart:convert';
import 'package:aicos_mobile/repositories/main_takeaway_qr_repository.dart';
import 'package:aicos_mobile/screens/takeaway_qr_payment_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'fixtures/main_operations_fixtures.dart' show jsonResponse;
import 'main_identity_repository_test.dart' show repository, authResponse;

class QrApi {
  String state = 'None';
  bool offline = false, loseResponse = false, tamper = false;
  final writes = <http.Request>[];
  Map<String, dynamic> snapshot() => {
    'version': 1,
    'orderId': 'order-id',
    'branchId': tamper ? 'wrong' : 'branch-id',
    'amount': 50000,
    'providerCode': 'Mock',
    'providerIsTest': true,
    'available': true,
    'canCreate': state == 'None',
    'state': state,
    'attempt': state == 'None'
        ? null
        : {
            'id': 'attempt-id',
            'orderId': 'order-id',
            'branchId': 'branch-id',
            'amount': 50000,
            'transactionRef': 'REF-TEST',
            'method': 'Mock',
            'status': state == 'Confirmed'
                ? 'Succeeded'
                : state == 'Failed'
                ? 'Failed'
                : 'Pending',
            'paidAtUtc': state == 'Confirmed' ? '2026-11-17T10:00:00Z' : null,
            'requiresReconciliation': state != 'Confirmed',
          },
    'qrPayload': state == 'Pending'
        ? 'aicos-mock://payment/REF-TEST?amount=50000'
        : null,
  };
  Future<http.Response> handle(http.Request request) async {
    if (request.url.path.endsWith('/login')) {
      return authResponse(role: 'Cashier');
    }
    if (offline) throw http.ClientException('offline');
    if (request.method == 'POST') {
      writes.add(request);
      state = 'Pending';
      if (loseResponse) {
        throw http.ClientException('lost response after commit');
      }
    }
    return jsonResponse(snapshot());
  }

  Future<MainTakeawayQrRepository> repo() async {
    final identity = repository(MockClient(handle));
    await identity.login('cashier', 'test-password');
    return MainTakeawayQrRepository(identity, 'order-id', 'branch-id');
  }
}

void main() {
  test(
    'lost response recovers original attempt; cold start never posts again',
    () async {
      final api = QrApi()..loseResponse = true;
      final repo = await api.repo();
      addTearDown(repo.dispose);
      final states = <String>[];
      repo.addListener(() => states.add(repo.state));
      await repo.refresh();
      expect(repo.canCreate, isTrue);
      await repo.create();
      expect(states, contains('Creating'));
      expect(repo.state, 'Unknown');
      expect(api.writes, hasLength(1));
      expect(jsonDecode(api.writes.single.body)['amount'], 50000);
      expect(api.writes.single.headers['Idempotency-Key'], isNotEmpty);
      await repo.refresh();
      expect(repo.state, 'Pending');
      expect(repo.canCreate, isFalse);
      final reopened = await api.repo();
      addTearDown(reopened.dispose);
      await reopened.create();
      expect(reopened.state, 'Pending');
      expect(api.writes, hasLength(1));
      api.state = 'Confirmed';
      await reopened.refresh();
      expect(reopened.state, 'Confirmed');
      expect(api.writes, hasLength(1));
    },
  );
  test(
    'FAILED, offline and cross-branch snapshots never permit a new charge',
    () async {
      final api = QrApi()..state = 'Failed';
      final repo = await api.repo();
      addTearDown(repo.dispose);
      await repo.create();
      expect(repo.state, 'Failed');
      expect(repo.canCreate, isFalse);
      api.offline = true;
      await repo.create();
      expect(repo.state, 'Unknown');
      expect(repo.payload, isNull);
      expect(api.writes, isEmpty);
      api.offline = false;
      api.tamper = true;
      await repo.refresh();
      expect(repo.state, 'Unknown');
      expect(repo.canCreate, isFalse);
    },
  );
  for (final width in [360.0, 393.0, 430.0]) {
    testWidgets('Mock QR fits $width and refresh uses GET only', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 850);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final api = QrApi()..state = 'Pending';
      final repo = await api.repo();
      addTearDown(repo.dispose);
      await tester.pumpWidget(
        MaterialApp(home: TakeawayQrPaymentScreen(repository: repo)),
      );
      await tester.pumpAndSettle();
      expect(find.byType(QrImageView), findsOneWidget);
      expect(find.textContaining('KHÔNG CHUYỂN TIỀN THẬT'), findsOneWidget);
      api.state = 'Confirmed';
      await tester.tap(find.text('Kiểm tra lại trạng thái'));
      await tester.pumpAndSettle();
      expect(find.byType(QrImageView), findsNothing);
      expect(find.text('Hệ thống đã xác nhận thanh toán'), findsOneWidget);
      expect(api.writes, isEmpty);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}
