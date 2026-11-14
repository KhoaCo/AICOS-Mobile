import 'dart:async';

import 'package:aicos_mobile/models/main_kitchen_stickers.dart';
import 'package:aicos_mobile/repositories/main_identity_repository.dart';
import 'package:aicos_mobile/repositories/main_operations_repository.dart';
import 'package:aicos_mobile/services/main_backend_client.dart';
import 'package:aicos_mobile/widgets/serving/main_kitchen_sticker_preview.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';

import 'fixtures/main_operations_fixtures.dart';
import 'main_identity_repository_test.dart' show authResponse;

Map<String, dynamic> preview() => {
  'ticketId': 'ticket-1',
  'orderCode': 'BK-50',
  'tableNumber': null,
  'orderType': 'Takeaway',
  'totalStickers': 2,
  'printStatus': 'UNKNOWN',
  'canPrint': false,
  'stickers': [
    for (var i = 1; i <= 2; i++)
      {
        'stickerId': 'sticker-$i',
        'orderCode': 'BK-50',
        'productName': 'Bạc xỉu đặc biệt',
        'cupIndex': i,
        'totalCupsInOrder': 2,
        'customizations':
            'Size L · 50% đường · Ít đá · Trân châu, kem sữa · Không cà phê',
      },
  ],
};

void main() {
  test('preview enforces bar role and validates ticket identity', () async {
    var role = 'Cashier';
    var reads = 0;
    final identity = MainIdentityRepository(
      MainBackendClient(
        baseUrl: Uri.parse('https://gateway.example.test'),
        client: MockClient((request) async {
          if (request.url.path.endsWith('/login')) {
            return authResponse(role: role);
          }
          reads++;
          expect(request.method, 'GET');
          return jsonResponse(preview());
        }),
      ),
    );
    final repo = MainOperationsRepository(identity);
    await identity.login('cashier', 'secret');
    await expectLater(repo.stickerPreview('ticket-1'), throwsException);
    expect(reads, 0);
    role = 'Barista';
    await identity.login('barista', 'secret');
    expect((await repo.stickerPreview('ticket-1')).stickers.length, 2);
    await expectLater(
      repo.stickerPreview('other-ticket'),
      throwsFormatException,
    );
    expect(reads, 2);
  });

  test(
    '409 hold is shown without falling back or retrying the request',
    () async {
      var reads = 0;
      final identity = MainIdentityRepository(
        MainBackendClient(
          baseUrl: Uri.parse('https://gateway.example.test'),
          client: MockClient((request) async {
            if (request.url.path.endsWith('/login')) {
              return authResponse(role: 'Barista');
            }
            reads++;
            return jsonResponse({
              'title': 'ticket.recovery_review_required',
            }, 409);
          }),
        ),
      );
      await identity.login('barista', 'secret');
      await expectLater(
        MainOperationsRepository(identity).stickerPreview('ticket-1'),
        throwsException,
      );
      expect(reads, 1);
    },
  );

  test(
    'preview only calls read-only API; old server never falls back to mutating GET',
    () async {
      final paths = <String>[];
      final identity = MainIdentityRepository(
        MainBackendClient(
          baseUrl: Uri.parse('https://gateway.example.test'),
          client: MockClient((request) async {
            if (request.url.path.endsWith('/login')) {
              return authResponse(role: 'Barista');
            }
            paths.add('${request.method} ${request.url.path}');
            return jsonResponse({}, 404);
          }),
        ),
      );
      await identity.login('barista', 'secret');
      await expectLater(
        MainOperationsRepository(identity).stickerPreview('ticket-1'),
        throwsException,
      );
      expect(paths, ['GET /api/v1/kitchen/tickets/ticket-1/sticker-preview']);
    },
  );

  test('malformed cup sequence and duplicate sticker IDs are rejected', () {
    final json = preview();
    (json['stickers'] as List)[1]['stickerId'] = 'sticker-1';
    expect(() => MainKitchenStickers.fromJson(json), throwsFormatException);
    final invalid = preview();
    (invalid['stickers'] as List)[1]['cupIndex'] = 1;
    expect(() => MainKitchenStickers.fromJson(invalid), throwsFormatException);
  });

  for (final width in [360.0, 393.0, 430.0]) {
    testWidgets('sticker preview retry and long options fit $width px', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final pending = Completer<MainKitchenStickers>();
      var attempts = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: MainKitchenStickerPreview(
            load: () {
              attempts++;
              return attempts == 1
                  ? pending.future
                  : Future.value(MainKitchenStickers.fromJson(preview()));
            },
          ),
        ),
      );
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      pending.completeError(Exception('offline'));
      await tester.pumpAndSettle();
      expect(find.text('Thử lại'), findsOneWidget);
      await tester.tap(find.text('Thử lại'));
      await tester.pumpAndSettle();
      expect(attempts, 2);
      expect(find.text('BK-50 · Mang về · BK-50'), findsNWidgets(2));
      expect(find.textContaining('Ly 1/2'), findsNothing);
      expect(find.textContaining('Ly 2/2'), findsNothing);
      expect(find.text('Bạc xỉu đặc biệt'), findsNWidgets(2));
      expect(
        find.textContaining('Chưa xác minh trạng thái in'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  }
}
