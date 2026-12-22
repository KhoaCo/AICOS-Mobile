import 'package:flutter/material.dart';

import '../config/main_backend_config.dart';
import '../models/authentication_models.dart';
import '../models/demo_credentials.dart';
import '../models/main_identity.dart';
import '../models/staff_session.dart';
import '../repositories/main_identity_repository.dart';
import '../repositories/main_operations_repository.dart';

/// The two Windows workspaces. A user only sees the ones the role allows.
enum DesktopWorkspace {
  cashier('Thu ngân', 'Bán hàng, bàn, bill', Icons.point_of_sale_outlined),
  barista('Pha chế', 'Hàng chờ phiếu pha chế', Icons.coffee_maker_outlined);

  const DesktopWorkspace(this.label, this.subtitle, this.icon);
  final String label;
  final String subtitle;
  final IconData icon;
}

class DesktopBranch {
  const DesktopBranch({required this.id, required this.name});
  final String id;
  final String name;
}

/// The brand an account works for, as the website shows it: its name and its logo (a picture saved as a data link, or a web link).
class DesktopBrand {
  const DesktopBrand({required this.name, this.logo});
  final String name;
  final String? logo;
}

class DesktopUser {
  const DesktopUser({
    required this.id,
    required this.name,
    required this.roleLabel,
    required this.branchId,
    required this.branchName,
    required this.workspaces,
    this.brand,
  });

  final String id;
  final String name;
  final String roleLabel;

  /// The brand of the account; null when it could not be read (the AICOS artwork is shown then).
  final DesktopBrand? brand;
  final String? branchId;
  final String branchName;
  final Set<DesktopWorkspace> workspaces;

  bool can(DesktopWorkspace workspace) => workspaces.contains(workspace);

  /// Fixed order, whatever the set's insertion order was.
  List<DesktopWorkspace> get orderedWorkspaces => [
    for (final workspace in DesktopWorkspace.values)
      if (can(workspace)) workspace,
  ];
}

/// Sign-in boundary of the desktop app. Demo and Main are separate implementations: a failing Main API is shown as such and never falls
/// back to Demo data.
///
/// Order matches web: [verifyCredentials] first, then [branches], then [signIn] with the chosen branch — never branch before the account.
abstract interface class DesktopAuthGateway {
  bool get isDemo;
  String get label;
  Future<List<DesktopBranch>> branches();

  /// Step 1 — throws [AuthenticationException] if the account/password is wrong. Does not finish the session.
  Future<void> verifyCredentials({
    required String account,
    required String password,
  });

  Future<DesktopUser> signIn({
    required String account,
    required String password,
    required String branchId,
  });
  Future<void> signOut();

  /// Sets the first password of an account the Backend asks to change it. The account is signed out afterwards: sign in again with the new one.
  Future<void> changePassword({
    required String account,
    required String currentPassword,
    required String newPassword,
  });
}

/// Demo accounts shared with web CapheNha (`Brand@12345`). Codes NV/PC/QL are aliases of the emails.
abstract final class DesktopDemoAccounts {
  /// Same as Frontend `VITE_DEMO_PASSWORD` / CapheNha mock.
  static const password = 'Brand@12345';

  /// Legacy POS password — still accepted so older demos keep working.
  static const legacyPassword = '123456';

  static const cashier = 'NV1024';
  static const barista = 'PC3001';
  static const manager = 'QL0001';

  static const cashierEmail = 'cashier@caphenha.local';
  static const baristaEmail = 'barista@caphenha.local';
  static const managerEmail = 'manager@caphenha.local';

  static bool passwordOk(String value) =>
      value == password || value == legacyPassword;
}

class DemoDesktopAuth implements DesktopAuthGateway {
  const DemoDesktopAuth();

  /// CapheNha branch names (aligned with web mock), ids stay local for demo storage.
  static const _branches = [
    DesktopBranch(id: 'demo-q1', name: 'AICOS Quận 1'),
    DesktopBranch(id: 'demo-td', name: 'AICOS Thủ Đức'),
    DesktopBranch(id: 'demo-q3', name: 'AICOS Quận 3'),
  ];

  @override
  bool get isDemo => true;

  @override
  String get label => 'Chế độ Demo';

  @override
  Future<List<DesktopBranch>> branches() async => _branches;

  /// Resolves the demo POS/web account; throws if wrong password or waiter-only.
  _DemoIdentity _resolve(String account, String password) {
    if (!DesktopDemoAccounts.passwordOk(password)) {
      throw const AuthenticationException('Sai tài khoản hoặc mật khẩu.');
    }
    final key = account.trim().toLowerCase();
    final denied = const AuthenticationException(
      'Sai tài khoản hoặc mật khẩu.',
    );

    if (key == DesktopDemoAccounts.barista.toLowerCase() ||
        key == DesktopDemoAccounts.baristaEmail) {
      return const _DemoIdentity(
        'PC3001',
        'Pha chế Quận 1',
        'Nhân viên pha chế',
        {DesktopWorkspace.barista},
      );
    }
    if (key == DesktopDemoAccounts.manager.toLowerCase() ||
        key == DesktopDemoAccounts.managerEmail) {
      return _DemoIdentity('QL0001', 'Quản lý Quận 1', 'Quản lý chi nhánh', {
        ...DesktopWorkspace.values,
      });
    }
    if (key == DesktopDemoAccounts.cashier.toLowerCase() ||
        key == DesktopDemoAccounts.cashierEmail ||
        key == DemoCredentials.account.toLowerCase()) {
      return const _DemoIdentity('NV1024', 'Thu ngân Quận 1', 'Thu ngân', {
        DesktopWorkspace.cashier,
      });
    }
    final demo = DemoCredentials.authenticate(
      account: account,
      password: DesktopDemoAccounts.legacyPassword,
    );
    if (demo != null && demo.role != StaffRole.cashier) {
      throw const AuthenticationException(
        'Tài khoản này không dùng máy quầy. Phục vụ bàn dùng ứng dụng điện thoại.',
      );
    }
    throw denied;
  }

  @override
  Future<void> verifyCredentials({
    required String account,
    required String password,
  }) async {
    _resolve(account, password);
  }

  @override
  Future<DesktopUser> signIn({
    required String account,
    required String password,
    required String branchId,
  }) async {
    final branch = _branches.where((b) => b.id == branchId).firstOrNull;
    if (branch == null) {
      throw const AuthenticationException('Chọn chi nhánh làm việc.');
    }
    final id = _resolve(account, password);
    return _user(id.code, id.name, id.roleLabel, branch, id.workspaces);
  }

  DesktopUser _user(
    String id,
    String name,
    String role,
    DesktopBranch branch,
    Set<DesktopWorkspace> workspaces,
  ) => DesktopUser(
    id: id,
    name: name,
    roleLabel: role,
    branchId: branch.id,
    branchName: branch.name,
    workspaces: workspaces,
  );

  @override
  Future<void> signOut() async {}

  @override
  Future<void> changePassword({
    required String account,
    required String currentPassword,
    required String newPassword,
  }) async {
    throw const AuthenticationException('Chế độ Demo không có đổi mật khẩu.');
  }
}

/// Main API sign-in through the same Identity repository as the mobile app. Which workspaces open comes from the role the Backend
/// returned (the same rules as `MainIdentity.canOperateCounter` / `canPrepare`), never from a local flag. Tokens stay in memory only.
class MainDesktopAuth implements DesktopAuthGateway {
  MainDesktopAuth(this._identity, {this.tenantCode = ''});

  final MainIdentityRepository _identity;
  final String tenantCode;

  /// The operations repository of the signed-in user: the Main workspaces read and write through it, with the same token as the sign-in.
  late final MainOperationsRepository operations = MainOperationsRepository(
    _identity,
  );
  List<DesktopBranch> _known = const [];

  String get _tenant =>
      tenantCode.isEmpty ? MainBackendConfig.tenantCode : tenantCode;

  /// An account the Backend still marks "must change password" (every account an admin creates starts that way) is refused by every
  /// cashier and barista read. Saying so at sign-in beats opening workspaces whose pages all fail, so the sign-in screen asks for the
  /// new password right away ([PasswordChangeRequiredException]) and then signs in again.
  static const mustChangePasswordMessage =
      'Tài khoản này đang bị yêu cầu đổi mật khẩu nên chưa dùng được ở máy quầy hoặc pha chế. '
      'Hãy đổi mật khẩu rồi đăng nhập lại.';

  @override
  bool get isDemo => false;

  @override
  String get label => 'Máy chủ AICOS';

  /// Before sign-in: the branches of the configured brand. After the credentials were checked: the branches of the account's own brand,
  /// and only its own branch when the account is assigned to one (a cashier or barista never picks another branch).
  @override
  Future<List<DesktopBranch>> branches() async {
    final me = _identity.user;
    final list = me == null
        ? await _identity.branches(_tenant)
        : await _identity.ownBranches();
    final assigned = me?.branchId;
    final visible = assigned == null
        ? list
        : list.where((b) => b.id == assigned).toList();
    if (assigned != null && visible.isEmpty) {
      throw const AuthenticationException(
        'Chi nhánh được phân công cho tài khoản này đang ngừng hoạt động. Liên hệ quản lý.',
      );
    }
    _known = [for (final b in visible) DesktopBranch(id: b.id, name: b.name)];
    return _known;
  }

  @override
  Future<void> verifyCredentials({
    required String account,
    required String password,
  }) async {
    await _identity.login(account, password);
    final identity = _identity.user;
    if (identity == null) throw const SessionExpiredException();
    if (identity.mustChangePassword) {
      await _identity.logout();
      throw const PasswordChangeRequiredException(mustChangePasswordMessage);
    }
    final workspaces = <DesktopWorkspace>{
      if (identity.canOperateCounter) DesktopWorkspace.cashier,
      if (identity.canPrepare) DesktopWorkspace.barista,
    };
    if (workspaces.isEmpty) {
      await _identity.logout();
      throw const AuthenticationException(
        'Tài khoản chưa có quyền dùng máy quầy hoặc pha chế.',
      );
    }
  }

  @override
  Future<DesktopUser> signIn({
    required String account,
    required String password,
    required String branchId,
  }) async {
    // Re-login with the branch so Identity sets ActiveBranchId, then activate (same as web step 2).
    await _identity.login(account, password, branchId: branchId);
    await _identity.activateBranch();
    final MainIdentity? identity = _identity.user;
    if (identity == null) throw const SessionExpiredException();
    if (identity.mustChangePassword) {
      await _identity.logout();
      throw const PasswordChangeRequiredException(mustChangePasswordMessage);
    }
    final workspaces = <DesktopWorkspace>{
      if (identity.canOperateCounter) DesktopWorkspace.cashier,
      if (identity.canPrepare) DesktopWorkspace.barista,
    };
    if (workspaces.isEmpty) {
      await _identity.logout();
      throw const AuthenticationException(
        'Tài khoản chưa có quyền dùng máy quầy hoặc pha chế.',
      );
    }
    if (_known.isEmpty) {
      try {
        await branches();
      } catch (_) {}
    }
    final selected = _identity.selectedBranchId ?? identity.branchId;
    return DesktopUser(
      id: identity.id,
      name: identity.fullName,
      roleLabel: identity.roleLabel,
      branchId: selected,
      branchName:
          _known.where((b) => b.id == selected).firstOrNull?.name ??
          'Chi nhánh đã chọn',
      workspaces: workspaces,
      brand: await _brandOf(identity.tenantId),
    );
  }

  /// The name and logo of the account's brand. Signing in never waits on it failing: without it the AICOS artwork is shown.
  Future<DesktopBrand?> _brandOf(String? tenantId) async {
    if (tenantId == null) return null;
    try {
      final brand = await _identity.brand(tenantId);
      return brand == null
          ? null
          : DesktopBrand(name: brand.name, logo: brand.logoUrl);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> signOut() async {
    await _identity.logout();
  }

  @override
  Future<void> changePassword({
    required String account,
    required String currentPassword,
    required String newPassword,
  }) async {
    // The Backend lets an account with a required change sign in; the token is only used for this one call and then revoked.
    await _identity.login(account, currentPassword);
    try {
      await _identity.changePassword(
        currentPassword: currentPassword,
        newPassword: newPassword,
      );
    } finally {
      await _identity.logout();
    }
  }
}

class _DemoIdentity {
  const _DemoIdentity(this.code, this.name, this.roleLabel, this.workspaces);
  final String code;
  final String name;
  final String roleLabel;
  final Set<DesktopWorkspace> workspaces;
}
