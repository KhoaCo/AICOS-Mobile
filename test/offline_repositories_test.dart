import 'dart:io';

import 'package:aicos_mobile/models/authentication_models.dart';
import 'package:aicos_mobile/models/demo_credentials.dart';
import 'package:aicos_mobile/services/app_dependencies.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('UI repositories work without any hệ thống connection', () async {
    await HttpOverrides.runZoned(() async {
      final auth = AppDependencies.authentication;
      await expectLater(
        auth.login(account: DemoCredentials.account, password: 'wrong'),
        throwsA(isA<AuthenticationException>()),
      );
      final result = await auth.login(
        account: DemoCredentials.account,
        password: DemoCredentials.password,
      );
      expect(result, isA<AuthenticatedStaff>());
      expect(await auth.restoreSession(), isNull);

      final catalog = await AppDependencies.productCatalog.load();
      expect(catalog.products, isNotEmpty);
      await AppDependencies.tables.refresh();
      expect(AppDependencies.tables.findByCode('S02'), isNotNull);
      await AppDependencies.staffOperations.refresh();
      expect(await auth.logout(), isTrue);
    }, createHttpClient: (_) => throw StateError('Unexpected network request'));
  });
}
