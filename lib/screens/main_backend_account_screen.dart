import 'package:flutter/material.dart';

import '../models/authentication_models.dart';
import '../models/main_identity.dart';
import '../repositories/main_identity_repository.dart';
import '../theme/app_theme.dart';

/// First integration stage: verified identity, without demo orders or billing.
class MainBackendAccountScreen extends StatefulWidget {
  const MainBackendAccountScreen({
    required this.identity,
    this.bottomNavigationBar,
    this.onSignedOut,
    super.key,
  });

  final MainIdentityRepository identity;
  final Widget? bottomNavigationBar;
  final VoidCallback? onSignedOut;

  @override
  State<MainBackendAccountScreen> createState() => _MainBackendAccountState();
}

class _MainBackendAccountState extends State<MainBackendAccountScreen> {
  MainIdentity? _user;
  String? _error;
  bool _busy = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final user = await widget.identity.currentUser();
      if (mounted) setState(() => _user = user);
    } on SessionExpiredException {
      _login();
    } on AuthenticationException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Không đọc được thông tin tài khoản.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _login() {
    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
  }

  Future<void> _logout() async {
    setState(() => _busy = true);
    final revoked = await widget.identity.logout();
    widget.onSignedOut?.call();
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    _login();
    if (!revoked) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Đã đăng xuất trên thiết bị. Chưa thể thu hồi phiên trên hệ thống.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    bottomNavigationBar: widget.bottomNavigationBar,
    appBar: AppBar(title: const Text('Tài khoản AICOS')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_busy) const LinearProgressIndicator(),
          if (_error != null) ...[
            Text(_error!, style: const TextStyle(color: AppColors.error)),
            TextButton(
              onPressed: _busy ? null : _load,
              child: const Text('Thử lại'),
            ),
          ],
          if (_user case final user?)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user.fullName,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(user.email),
                    Text(user.roleLabel),
                    if (user.mustChangePassword)
                      const Padding(
                        padding: EdgeInsets.only(top: 8),
                        child: Text(
                          'Tài khoản cần đổi mật khẩu. Vui lòng liên hệ quản lý.',
                        ),
                      ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 16),
          const Text(
            'Tài khoản được xác minh bởi hệ thống. Dữ liệu ca làm việc '
            'và quyền quản lý bổ sung chưa được đồng bộ.',
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: _busy ? null : _load,
            icon: const Icon(Icons.refresh),
            label: const Text('Kiểm tra phiên đăng nhập'),
          ),
          TextButton(
            onPressed: _busy ? null : _logout,
            child: const Text('Đăng xuất'),
          ),
        ],
      ),
    ),
  );
}
