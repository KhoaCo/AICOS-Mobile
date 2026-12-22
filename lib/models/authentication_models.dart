import 'staff_session.dart';

sealed class AuthenticationResult {
  const AuthenticationResult();
}

final class AuthenticatedStaff extends AuthenticationResult {
  const AuthenticatedStaff(this.session);

  final StaffSession session;
}

final class BranchSelectionRequired extends AuthenticationResult {
  const BranchSelectionRequired(this.branches);

  final List<StaffBranch> branches;
}

class StaffBranch {
  const StaffBranch({required this.id, required this.code, required this.name});

  final String id;
  final String code;
  final String name;
}

class AuthenticationException implements Exception {
  const AuthenticationException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// The account signs in with the right password but the Backend still requires a new one first (every account an admin creates).
/// A sign-in screen answers it with a change-password form instead of an error.
class PasswordChangeRequiredException extends AuthenticationException {
  const PasswordChangeRequiredException(super.message);
}

class SessionExpiredException implements Exception {
  const SessionExpiredException();

  @override
  String toString() => 'Phiên đăng nhập đã hết hạn.';
}
