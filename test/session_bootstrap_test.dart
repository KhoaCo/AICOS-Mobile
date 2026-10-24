import 'package:aicos_mobile/main.dart';
import 'package:aicos_mobile/models/authentication_models.dart';
import 'package:aicos_mobile/models/staff_session.dart';
import 'package:aicos_mobile/repositories/authentication_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('API startup safely transitions from bootstrap to login', (
    tester,
  ) async {
    await tester.pumpWidget(
      const AicosApp(
        apiMode: true,
        authentication: _SignedOutAuthenticationRepository(),
      ),
    );

    expect(find.text('Đang khôi phục phiên đăng nhập...'), findsOneWidget);

    await tester.pumpAndSettle();

    expect(find.text('Đăng nhập ca làm việc'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

class _SignedOutAuthenticationRepository implements AuthenticationRepository {
  const _SignedOutAuthenticationRepository();

  @override
  Future<AuthenticationResult> login({
    required String account,
    required String password,
    String? branchId,
  }) => throw UnimplementedError();

  @override
  Future<bool> logout() async => true;

  @override
  Future<StaffSession?> restoreSession() async => null;
}
