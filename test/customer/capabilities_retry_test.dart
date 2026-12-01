import 'package:aicos_mobile/controllers/customer/customer_context_controller.dart';
import 'package:aicos_mobile/controllers/customer/customer_hub.dart';
import 'package:aicos_mobile/repositories/customer/main_customer_repository.dart';
import 'package:aicos_mobile/services/main_backend_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'table_ordering_fixtures.dart';

// "Đặt món bằng QR chưa khả dụng" must not stick for the whole session because the very first ask of the server's capabilities failed
// (a phone that has just got its network back). The app asks again, and only a real answer (even "no such endpoint") ends the asking.

class _Flaky {
  _Flaky({this.failFirst = 0});
  int failFirst;
  var asked = 0;
  final backend = FakeTableBackend();
  static const _capabilities = '/api/v1/orders/qr/capabilities';

  late final MainCustomerRepository repo = MainCustomerRepository(
    MainBackendClient(
      baseUrl: Uri.parse('http://gateway.test'),
      client: MockClient((request) async {
        if (request.url.path == _capabilities) {
          asked++;
          if (failFirst > 0) {
            failFirst--;
            throw http.ClientException('offline');
          }
        }
        final copy = http.Request(request.method, request.url)
          ..headers.addAll(request.headers)
          ..body = request.body;
        return http.Response.fromStream(await backend.client.send(copy));
      }),
    ),
    tenantCode: 'aicos-cashier-local',
  );
}

const _quick = [Duration(milliseconds: 20), Duration(milliseconds: 20)];

Future<void> _until(bool Function() done) async {
  for (var i = 0; i < 200 && !done(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

void main() {
  group('the repository', () {
    test('is unknown until the server really answers', () async {
      final flaky = _Flaky(failFirst: 1);
      expect(flaky.repo.capabilitiesKnown, isFalse);
      await flaky.repo.refreshCapabilities();
      expect(
        flaky.repo.capabilitiesKnown,
        isFalse,
        reason: 'a network error is not an answer',
      );
      expect(flaky.repo.capabilities.scan, isFalse);
      await flaky.repo.refreshCapabilities();
      expect(flaky.repo.capabilitiesKnown, isTrue);
      expect(flaky.repo.capabilities.scan, isTrue);
    });

    test('"no such endpoint" is an answer: browse only, and known', () async {
      final flaky = _Flaky();
      flaky.backend.capabilities = null;
      await flaky.repo.refreshCapabilities();
      expect(flaky.repo.capabilitiesKnown, isTrue);
      expect(flaky.repo.capabilities.scan, isFalse);
    });
  });

  group('the context asks again by itself', () {
    test('a failed first ask is retried until the server answers', () async {
      final flaky = _Flaky(failFirst: 2);
      final ctx = CustomerContextController(
        flaky.repo,
        capabilitiesRetryDelays: _quick,
      );
      addTearDown(ctx.dispose);
      var learned = 0;
      var notified = 0;
      ctx.onCapabilitiesLearned = () => learned++;
      ctx.addListener(() => notified++);
      await ctx.load();
      final afterLoad = notified;
      expect(flaky.repo.capabilitiesKnown, isFalse);
      await _until(() => flaky.repo.capabilitiesKnown);
      expect(
        flaky.repo.capabilities.scan,
        isTrue,
        reason: 'ordering switched on without a restart',
      );
      expect(flaky.asked, 3);
      expect(learned, 1);
      expect(
        notified,
        greaterThan(afterLoad),
        reason: 'the screen is told so it can show the scan card',
      );
    });

    test('a first answer needs no retry', () async {
      final flaky = _Flaky();
      final ctx = CustomerContextController(
        flaky.repo,
        capabilitiesRetryDelays: _quick,
      );
      addTearDown(ctx.dispose);
      await ctx.load();
      await Future<void>.delayed(const Duration(milliseconds: 120));
      expect(flaky.asked, 1);
    });

    test(
      'the tries run out, and coming back to the foreground asks once more',
      () async {
        final flaky = _Flaky(failFirst: 99);
        final ctx = CustomerContextController(
          flaky.repo,
          capabilitiesRetryDelays: _quick,
        );
        addTearDown(ctx.dispose);
        await ctx.load();
        await Future<void>.delayed(const Duration(milliseconds: 250));
        expect(
          flaky.asked,
          3,
          reason: 'the first ask plus one per delay, then it stops',
        );
        expect(flaky.repo.capabilitiesKnown, isFalse);
        flaky.failFirst = 0;
        await ctx.recheckCapabilities();
        expect(flaky.repo.capabilitiesKnown, isTrue);
        expect(flaky.asked, 4);
      },
    );

    test('a disposed controller does not keep asking', () async {
      final flaky = _Flaky(failFirst: 99);
      final ctx = CustomerContextController(
        flaky.repo,
        capabilitiesRetryDelays: const [Duration(milliseconds: 50)],
      );
      await ctx.load();
      ctx.dispose();
      await Future<void>.delayed(const Duration(milliseconds: 150));
      expect(flaky.asked, 1);
    });
  });

  test('the hub asks again when the app returns to the foreground', () async {
    final flaky = _Flaky(failFirst: 1);
    final hub = CustomerHub(repository: flaky.repo, newKey: () => 'k-1');
    addTearDown(hub.dispose);
    await hub.start();
    expect(flaky.repo.capabilitiesKnown, isFalse);
    await hub.onResumed();
    await _until(() => flaky.repo.capabilitiesKnown);
    expect(flaky.repo.capabilities.scan, isTrue);
  });
}
