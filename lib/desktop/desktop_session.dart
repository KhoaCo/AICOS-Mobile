import 'package:flutter/foundation.dart';

import '../models/authentication_models.dart';
import 'desktop_auth.dart';

/// Who is signed in on this machine and which workspace is open. Lives above the layout, so resize, maximise and restore never touch it.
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

  bool get signedIn => user != null;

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

  /// A second call while one is running (double click, key repeat) is ignored, so one sign-in sends one request.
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
    _notify();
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
      user = signed;
      workspace = signed.orderedWorkspaces.first;
      return true;
    } on AuthenticationException catch (e) {
      error = e.message;
    } on SessionExpiredException {
      error = 'Phiên đăng nhập đã hết hạn. Đăng nhập lại.';
    } on FormatException {
      error = 'Cần cấu hình URL gốc của API Gateway.';
    } catch (_) {
      error = 'Không kết nối được máy chủ. Kiểm tra mạng rồi thử lại.';
    } finally {
      busy = false;
      _notify();
    }
    return false;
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
    _notify();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
