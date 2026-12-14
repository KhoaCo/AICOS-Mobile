import 'package:flutter/material.dart';

import '../../models/authentication_models.dart';
import '../../services/main_backend_client.dart';
import '../../theme/app_theme.dart';
import '../desktop_auth.dart';
import '../desktop_session.dart';

/// First-login password change for staff created by Brand Admin (mustChangePassword).
class DesktopChangePasswordScreen extends StatefulWidget {
  const DesktopChangePasswordScreen({
    required this.session,
    required this.auth,
    super.key,
  });

  final DesktopSession session;
  final MainDesktopAuth auth;

  @override
  State<DesktopChangePasswordScreen> createState() =>
      _DesktopChangePasswordScreenState();
}

class _DesktopChangePasswordScreenState
    extends State<DesktopChangePasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  String? _error;
  bool _obscure = true;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.auth.changePassword(
        currentPassword: _current.text,
        newPassword: _next.text,
        confirmNewPassword: _confirm.text,
      );
      // Server revoked every session — back to login with a clear reason.
      widget.session.expire(
        'Đã đổi mật khẩu. Đăng nhập lại bằng mật khẩu mới.',
      );
    } on AuthenticationException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } on MainBackendException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } on SessionExpiredException {
      widget.session.expire();
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Không đổi được mật khẩu. Thử lại.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final name = widget.session.user?.name ?? '';
    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Đổi mật khẩu lần đầu',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    name.isEmpty
                        ? 'Tài khoản đang dùng mật khẩu do quản trị cấp. Đổi mật khẩu trước khi thu tiền / mở ca.'
                        : '$name — tài khoản đang dùng mật khẩu do quản trị cấp. Đổi mật khẩu trước khi thu tiền / mở ca.',
                    style: const TextStyle(color: AppColors.onSurfaceVariant),
                  ),
                  const SizedBox(height: 16),
                  if (_error != null) ...[
                    Text(_error!, style: const TextStyle(color: AppColors.error)),
                    const SizedBox(height: 12),
                  ],
                  TextFormField(
                    controller: _current,
                    obscureText: _obscure,
                    enabled: !_busy,
                    decoration: const InputDecoration(
                      labelText: 'Mật khẩu hiện tại',
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) =>
                        v == null || v.isEmpty ? 'Nhập mật khẩu hiện tại.' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _next,
                    obscureText: _obscure,
                    enabled: !_busy,
                    decoration: const InputDecoration(
                      labelText: 'Mật khẩu mới',
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) {
                      if (v == null || v.length < 8) {
                        return 'Mật khẩu mới tối thiểu 8 ký tự.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _confirm,
                    obscureText: _obscure,
                    enabled: !_busy,
                    onFieldSubmitted: (_) => _submit(),
                    decoration: InputDecoration(
                      labelText: 'Nhập lại mật khẩu mới',
                      border: const OutlineInputBorder(),
                      suffixIcon: IconButton(
                        onPressed: () => setState(() => _obscure = !_obscure),
                        icon: Icon(
                          _obscure
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                      ),
                    ),
                    validator: (v) =>
                        v != _next.text ? 'Hai mật khẩu mới chưa khớp.' : null,
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: _busy ? null : _submit,
                    child: _busy
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text('Đổi mật khẩu'),
                  ),
                  TextButton(
                    onPressed: _busy ? null : () => widget.session.signOut(),
                    child: const Text('Đăng xuất'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
