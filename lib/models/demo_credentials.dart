import 'staff_session.dart';

class DemoAccount {
  const DemoAccount({
    required this.account,
    required this.password,
    required this.name,
    required this.role,
  });

  final String account;
  final String password;
  final String name;
  final StaffRole role;

  StaffSession toSession({
    String branchName = 'AICOS Coffee · Nguyễn Huệ (Q.1)',
  }) => StaffSession(
    staffCode: account,
    staffName: name,
    role: role,
    branchName: branchName,
    shift: StaffShift.current(),
  );
}

abstract final class DemoCredentials {
  static const account = 'NV1024';
  static const password = '123456';

  static const accounts = [
    DemoAccount(
      account: account,
      password: password,
      name: 'Thùy Linh',
      role: StaffRole.cashier,
    ),
    DemoAccount(
      account: 'NV2048',
      password: password,
      name: 'Minh Anh',
      role: StaffRole.waiter,
    ),
  ];

  static DemoAccount? authenticate({
    required String account,
    required String password,
  }) {
    final normalized = account.trim().toUpperCase();
    for (final demoAccount in accounts) {
      if (demoAccount.account == normalized &&
          demoAccount.password == password) {
        return demoAccount;
      }
    }
    return null;
  }

  static bool isValid({required String account, required String password}) =>
      authenticate(account: account, password: password) != null;
}
