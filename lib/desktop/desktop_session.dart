import 'package:flutter/foundation.dart';

import '../models/authentication_models.dart';
import 'desktop_auth.dart';

/// Who is signed in on this machine and which workspace is open. Lives above the layout, so resize, maximise and restore never touch it.
///
/// Auth order matches web (BR-05): credentials first, then branch from the account — never branch before login.
class DesktopSession extends ChangeNotifier {
  DesktopSession(this.gateway);

  final DesktopAuthGateway gateway;

  DesktopUser? user;
  DesktopWorkspace? workspace;
  bool busy = false;
  String? error;
  List<DesktopBranch> branches = const [];
  bool branchesLoading = false;
  String? branchError;
  int _generation = 0;
  bool _disposed = false;

  /// After credentials succeed and more than one branch is available — UI shows the picker.
  String? _pendingAccount;
  String? _pendingPassword;

  /// The account the Backend asked to set a new password, and the password it just signed in with (kept in memory only).
  String? _changeAccount;
  String? _changeCurrentPassword;

  /// Said on the sign-in screen after the password was changed and the account is signing in again.
  String? notice;

  bool get signedIn => user != null;

  /// Step 2 of sign-in: account is known, pick the working branch.
  bool get selectingBranch => _pendingAccount != null && user == null;

  /// The sign-in found the account must set a new password: the screen asks for it before anything else.
  bool get changingPassword => _changeAccount != null && user == null;

  void _askPasswordChange(String account, String password) {
    _changeAccount = account.trim();
    _changeCurrentPassword = password;
    _pendingAccount = null;
    _pendingPassword = null;
    error = null;
  }

  void _clearPasswordChange() {
    _changeAccount = null;
    _changeCurrentPassword = null;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> loadBranches() async {
    if (branchesLoading) return;
    branchesLoading = true;
    branchError = null;
    _notify();
    try {
      final list = await gateway.branches();
      if (_disposed) return;
      branches = list;
      if (list.isEmpty) branchError = 'Chưa có chi nhánh đang hoạt động.';
    } on AuthenticationException catch (e) {
      branchError = e.message;
    } catch (_) {
      branchError = 'Không tải được danh sách chi nhánh. Kiểm tra kết nối.';
    } finally {
      branchesLoading = false;
      _notify();
    }
  }

  /// Step 1: check account + password. If only one branch, enters the app; otherwise [selectingBranch] becomes true.
  Future<bool> beginSignIn({
    required String account,
    required String password,
  }) async {
    if (busy) return false;
    final generation = ++_generation;
    busy = true;
    error = null;
    branchError = null;
    notice = null;
    _pendingAccount = null;
    _pendingPassword = null;
    _clearPasswordChange();
    _notify();
    try {
      await gateway.verifyCredentials(account: account, password: password);
      if (_disposed || generation != _generation) {
        await gateway.signOut();
        return false;
      }
      final list = await gateway.branches();
      if (_disposed || generation != _generation) {
        await gateway.signOut();
        return false;
      }
      branches = list;
      if (list.isEmpty) {
        error = 'Chưa có chi nhánh đang hoạt động.';
        await gateway.signOut();
        return false;
      }
      _pendingAccount = account.trim();
      _pendingPassword = password;
      if (list.length == 1) {
        return await _finishSignIn(list.first.id, generation);
      }
      return true;
    } on PasswordChangeRequiredException {
      _askPasswordChange(account, password);
      await gateway.signOut();
    } on AuthenticationException catch (e) {
      error = e.message;
      await gateway.signOut();
    } on SessionExpiredException {
      error = 'Phiên đăng nhập đã hết hạn. Đăng nhập lại.';
    } on FormatException {
      error = 'Cần cấu hình URL gốc của API Gateway.';
    } catch (_) {
      error = 'Không kết nối được máy chủ. Kiểm tra mạng rồi thử lại.';
      await gateway.signOut();
    } finally {
      busy = false;
      _notify();
    }
    return false;
  }

  /// Step 2: activate the chosen branch with the pending credentials.
  Future<bool> completeSignIn(String branchId) async {
    if (busy || _pendingAccount == null || _pendingPassword == null)
      return false;
    final generation = ++_generation;
    busy = true;
    error = null;
    _notify();
    try {
      return await _finishSignIn(branchId, generation);
    } finally {
      busy = false;
      _notify();
    }
  }

  /// Direct sign-in (tests / helpers). Prefer [beginSignIn] + [completeSignIn] in the UI.
  Future<bool> signIn({
    required String account,
    required String password,
    required String? branchId,
  }) async {
    if (busy) return false;
    if (branchId == null) {
      error = 'Chọn chi nhánh làm việc.';
      _notify();
      return false;
    }
    final generation = ++_generation;
    busy = true;
    error = null;
    _pendingAccount = account.trim();
    _pendingPassword = password;
    _notify();
    try {
      return await _finishSignIn(branchId, generation);
    } finally {
      busy = false;
      _notify();
    }
  }

  Future<bool> _finishSignIn(String branchId, int generation) async {
    final account = _pendingAccount;
    final password = _pendingPassword;
    if (account == null || password == null) return false;
    try {
      final signed = await gateway.signIn(
        account: account,
        password: password,
        branchId: branchId,
      );
      if (_disposed || generation != _generation) {
        await gateway.signOut();
        return false;
      }
      _pendingAccount = null;
      _pendingPassword = null;
      user = signed;
      workspace = signed.orderedWorkspaces.first;
      return true;
    } on PasswordChangeRequiredException {
      _askPasswordChange(account, password);
    } on AuthenticationException catch (e) {
      error = e.message;
    } on SessionExpiredException {
      error = 'Phiên đăng nhập đã hết hạn. Đăng nhập lại.';
    } on FormatException {
      error = 'Cần cấu hình URL gốc của API Gateway.';
    } catch (_) {
      error = 'Không kết nối được máy chủ. Kiểm tra mạng rồi thử lại.';
    }
    return false;
  }

  /// Sets the new password asked for at sign-in, then signs in again with it (the branch step follows as usual). Returns whether the
  /// password was changed; the sign-in that follows reports its own result through [user] / [selectingBranch] / [error].
  Future<bool> changePassword(String newPassword) async {
    final account = _changeAccount;
    final current = _changeCurrentPassword;
    if (busy || account == null || current == null) return false;
    final generation = ++_generation;
    busy = true;
    error = null;
    _notify();
    var changed = false;
    try {
      await gateway.changePassword(
        account: account,
        currentPassword: current,
        newPassword: newPassword,
      );
      changed = true;
    } on AuthenticationException catch (e) {
      error = e.message;
    } on SessionExpiredException {
      error = 'Phiên đăng nhập đã hết hạn. Đăng nhập lại.';
    } on FormatException {
      error = 'Cần cấu hình URL gốc của API Gateway.';
    } catch (_) {
      error =
          'Chưa nhận được phản hồi từ máy chủ. Thử đăng nhập bằng mật khẩu mới; nếu không được, đổi lại.';
    } finally {
      busy = false;
      _notify();
    }
    if (!changed || _disposed || generation != _generation) return false;
    _clearPasswordChange();
    await beginSignIn(account: account, password: newPassword);
    if (error == null) {
      notice = 'Đã đổi mật khẩu.';
      _notify();
    }
    return true;
  }

  /// Back to the credentials from the change-password form.
  void cancelPasswordChange() {
    ++_generation;
    _clearPasswordChange();
    error = null;
    notice = null;
    _notify();
  }

  /// Back to credentials from the branch step (wrong account / change user).
  Future<void> cancelBranchSelection() async {
    ++_generation;
    _pendingAccount = null;
    _pendingPassword = null;
    error = null;
    _notify();
    try {
      await gateway.signOut();
    } catch (_) {}
  }

  /// Only a workspace the role allows can be opened.
  bool select(DesktopWorkspace next) {
    if (user?.can(next) != true) return false;
    if (workspace != next) {
      workspace = next;
      _notify();
    }
    return true;
  }

  Future<void> signOut() async {
    ++_generation;
    user = null;
    workspace = null;
    error = null;
    notice = null;
    _pendingAccount = null;
    _pendingPassword = null;
    _clearPasswordChange();
    _notify();
    try {
      await gateway.signOut();
    } catch (_) {
      // Tokens are already forgotten locally; a failed revoke only leaves the refresh token to expire on the server.
    }
  }

  /// The Backend ended the session (expired or revoked token): back to sign-in with a reason, nothing stays on screen.
  void expire([String message = 'Phiên đăng nhập đã hết hạn. Đăng nhập lại.']) {
    ++_generation;
    user = null;
    workspace = null;
    error = message;
    _pendingAccount = null;
    _pendingPassword = null;
    _notify();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
