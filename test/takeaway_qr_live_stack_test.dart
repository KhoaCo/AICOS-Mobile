import 'dart:convert';
import 'dart:io';
import 'package:aicos_mobile/repositories/main_identity_repository.dart';
import 'package:aicos_mobile/repositories/main_takeaway_qr_repository.dart';
import 'package:aicos_mobile/screens/takeaway_qr_payment_screen.dart';
import 'package:aicos_mobile/services/main_backend_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/io_client.dart';
import 'package:qr_flutter/qr_flutter.dart';

void main() {
  final env = Platform.environment;
  testWidgets(
    'real takeaway QR UI recovers pending and observes signed callback',
    (tester) async {
      final url = Uri.parse(env['AICOS_BILL_STACK_URL']!);
      expect(url.scheme, 'http');
      expect(url.host, '127.0.0.1');
      expect(url.port, greaterThanOrEqualTo(32768));
      final marker = File(env['AICOS_TAKEAWAY_QR_READY']!);
      expect(
        marker.parent.uri.pathSegments.where((s) => s.isNotEmpty).last,
        startsWith('aicos-bill-e2e-'),
      );
      expect(marker.uri.pathSegments.last, 'takeaway-qr-ready.json');
      final overrides = HttpOverrides.current;
      HttpOverrides.global = null;
      final client = IOClient(HttpClient());
      HttpOverrides.global = overrides;
      final identity = MainIdentityRepository(
        MainBackendClient(baseUrl: url, client: client),
      );
      final repo = MainTakeawayQrRepository(
        identity,
        env['AICOS_TAKEAWAY_ORDER']!,
        env['AICOS_BILL_STACK_BRANCH']!,
      );
      addTearDown(() {
        repo.dispose();
        client.close();
      });
      await tester.runAsync(
        () => identity.login(
          env['AICOS_BILL_STACK_LOGIN']!,
          env['AICOS_BILL_STACK_PASSWORD']!,
          branchId: env['AICOS_BILL_STACK_BRANCH'],
        ),
      );
      await tester.binding.setSurfaceSize(const Size(393, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      Future<void> waitFor(bool Function() done) async {
        for (var i = 0; i < 1200; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 100)),
          );
          await tester.runAsync(
            () => tester.pump(const Duration(milliseconds: 50)),
          );
          if (done()) {
            await tester.runAsync(() => tester.pump());
            return;
          }
        }
        fail('Takeaway QR did not reach verified state');
      }

      await tester.runAsync(
        () => tester.pumpWidget(
          MaterialApp(home: TakeawayQrPaymentScreen(repository: repo)),
        ),
      );
      await waitFor(() => !repo.busy && repo.snapshot != null);
      if (repo.canCreate) {
        await tester.runAsync(() => tester.tap(find.text('Tạo QR thử nghiệm')));
      }
      await waitFor(() => !repo.busy && repo.state == 'Pending');
      expect(find.byType(QrImageView), findsOneWidget);
      final attempt = repo.snapshot!['attempt'] as Map;
      await tester.runAsync(
        () => marker.writeAsString(
          jsonEncode({
            'orderId': repo.orderId,
            'attemptId': attempt['id'],
            'transactionRef': attempt['transactionRef'],
          }),
        ),
      );
      // Close the app view while PENDING; the runner confirms while no screen is listening.
      await tester.pumpWidget(const SizedBox.shrink());
      final confirmed = File(
        '${marker.parent.path}/takeaway-qr-confirmed.json',
      );
      await waitFor(confirmed.existsSync);
      final reopened = MainTakeawayQrRepository(
        identity,
        repo.orderId,
        repo.branchId,
      );
      addTearDown(reopened.dispose);
      await tester.runAsync(
        () => tester.pumpWidget(
          MaterialApp(home: TakeawayQrPaymentScreen(repository: reopened)),
        ),
      );
      await waitFor(() => !reopened.busy && reopened.state == 'Confirmed');
      expect(find.text('Hệ thống đã xác nhận thanh toán'), findsOneWidget);
      expect(find.byType(QrImageView), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    },
    skip: env['AICOS_TAKEAWAY_QR_UI_TEST'] != 'true',
  );
}
