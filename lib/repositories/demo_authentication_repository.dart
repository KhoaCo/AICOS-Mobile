import '../models/authentication_models.dart';
import '../models/demo_credentials.dart';
import '../models/staff_session.dart';
import 'authentication_repository.dart';

class DemoAuthenticationRepository implements AuthenticationRepository {
  const DemoAuthenticationRepository();

  @override
  Future<AuthenticationResult> login({
    required String account,
    required String password,
    String? branchId,
  }) async {
    final demoAccount = DemoCredentials.authenticate(
      account: account,
      password: password,
    );
    if (demoAccount == null) {
      throw const AuthenticationException('Sai tài khoản hoặc mật khẩu.');
    }

    return AuthenticatedStaff(demoAccount.toSession());
  }

  @override
  Future<StaffSession?> restoreSession() async => null;

  @override
  Future<bool> logout() async => true;
}
