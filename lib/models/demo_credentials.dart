abstract final class DemoCredentials {
  static const account = 'NV1024';
  static const password = '123456';

  static bool isValid({required String account, required String password}) {
    return account.trim().toUpperCase() == DemoCredentials.account &&
        password == DemoCredentials.password;
  }
}
