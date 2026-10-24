import '../models/authentication_models.dart';
import '../models/staff_session.dart';

abstract interface class AuthenticationRepository {
  Future<AuthenticationResult> login({
    required String account,
    required String password,
    String? branchId,
  });

  Future<StaffSession?> restoreSession();

  Future<bool> logout();
}
