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

class DesktopUser {
  const DesktopUser({
    required this.id,
    required this.name,
    required this.roleLabel,
    required this.branchId,
    required this.branchName,
    required this.workspaces,
  });

  final String id;
  final String name;
  final String roleLabel;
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
abstract interface class DesktopAuthGateway {
  bool get isDemo;
  String get label;
  Future<List<DesktopBranch>> branches();
  Future<DesktopUser> signIn({
    required String account,
    required String password,
    required String branchId,
  });
  Future<void> signOut();
}

/// Demo accounts of the desktop app. NV1024 comes from the shared demo credentials; the others only exist here.
abstract final class DesktopDemoAccounts {
  static const password = '123456';
  static const cashier = DemoCredentials.account;
  static const barista = 'PC3001';
  static const manager = 'QL0001';
}

class DemoDesktopAuth implements DesktopAuthGateway {
  const DemoDesktopAuth();

  static const _branches = [
    DesktopBranch(id: 'demo-q3', name: 'Hồ Con Rùa (Q.3)'),
    DesktopBranch(id: 'demo-q1', name: 'Nguyễn Huệ (Q.1)'),
    DesktopBranch(id: 'demo-pn', name: 'Phan Xích Long (Phú Nhuận)'),
  ];

  @override
  bool get isDemo => true;

  @override
  String get label => 'Chế độ Demo';

  @override
  Future<List<DesktopBranch>> branches() async => _branches;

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
    final code = account.trim().toUpperCase();
    final denied = const AuthenticationException(
      'Sai tài khoản hoặc mật khẩu.',
    );
    if (code == DesktopDemoAccounts.barista &&
        password == DesktopDemoAccounts.password) {
      return _user(code, 'Gia Bảo', 'Nhân viên pha chế', branch, {
        DesktopWorkspace.barista,
      });
    }
    if (code == DesktopDemoAccounts.manager &&
        password == DesktopDemoAccounts.password) {
      return _user(code, 'Quốc Khánh', 'Quản lý chi nhánh', branch, {
        ...DesktopWorkspace.values,
      });
    }
    final demo = DemoCredentials.authenticate(
      account: account,
      password: password,
    );
    if (demo == null) throw denied;
    if (demo.role != StaffRole.cashier) {
      throw const AuthenticationException(
        'Tài khoản này không dùng máy quầy. Phục vụ bàn dùng ứng dụng điện thoại.',
      );
    }
    return _user(demo.account, demo.name, 'Thu ngân', branch, {
      DesktopWorkspace.cashier,
    });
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

  @override
  bool get isDemo => false;

  @override
  String get label => 'Máy chủ AICOS';

  @override
  Future<List<DesktopBranch>> branches() async {
    final list = await _identity.branches(_tenant);
    _known = [for (final b in list) DesktopBranch(id: b.id, name: b.name)];
    return _known;
  }

  @override
  Future<DesktopUser> signIn({
    required String account,
    required String password,
    required String branchId,
  }) async {
    await _identity.login(account, password, branchId: branchId);
    await _identity.activateBranch();
    final MainIdentity? identity = _identity.user;
    if (identity == null) throw const SessionExpiredException();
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
    );
  }

  @override
  Future<void> signOut() async {
    await _identity.logout();
  }
}
