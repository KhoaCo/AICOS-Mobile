import 'package:flutter/foundation.dart';

import '../models/customer_models.dart';
import '../repositories/customer_repository.dart';

/// Who is using the customer side: a guest (no account) or a member, the brand they picked and the table they scanned.
class CustomerSessionController extends ChangeNotifier {
  CustomerSessionController(this.repository);

  final CustomerRepository repository;

  CustomerAccount? _account;
  CustomerBrand? _brand;
  TableSession? _table;
  bool _guest = false;

  CustomerAccount? get account => _account;
  CustomerBrand? get brand => _brand;
  TableSession? get table => _table;

  /// Signed in as a member.
  bool get isMember => _account != null;

  /// Entered without an account (dine-in by table QR only, or browsing the menu).
  bool get isGuest => _guest && _account == null;
  bool get active => isMember || isGuest;

  Future<void> signIn(String login, String password) async {
    final account = await repository.signIn(login, password);
    _account = account;
    _guest = false;
    notifyListeners();
  }

  Future<void> register({
    required String fullName,
    required String email,
    required String password,
  }) async {
    _account = await repository.register(
      fullName: fullName,
      email: email,
      password: password,
    );
    _guest = false;
    notifyListeners();
  }

  void enterAsGuest() {
    _account = null;
    _guest = true;
    notifyListeners();
  }

  Future<void> chooseBrand(CustomerBrand brand) async {
    await repository.selectBrand(brand);
    _brand = brand;
    notifyListeners();
  }

  /// Scanning a table of another brand switches to that brand, as on the web.
  Future<TableSession> scanTable(String qrToken) async {
    final table = await repository.scanTable(qrToken);
    _table = table;
    notifyListeners();
    return table;
  }

  void leaveTable() {
    _table = null;
    notifyListeners();
  }

  /// "Đổi quán": back to the brand list, staying signed in.
  void signOutOfBrand() {
    _brand = null;
    _table = null;
    notifyListeners();
  }

  void updateAccount(CustomerAccount account) {
    _account = account;
    notifyListeners();
  }

  void signOut() {
    _account = null;
    _brand = null;
    _table = null;
    _guest = false;
    notifyListeners();
  }
}
