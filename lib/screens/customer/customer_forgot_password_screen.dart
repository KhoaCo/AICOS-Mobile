import 'package:flutter/material.dart';

import '../../repositories/customer_repository.dart';
import '../../theme/app_theme.dart';

/// Member password reset in two steps, as on the web: the 6-digit code mailed to the email, then the new password.
class CustomerForgotPasswordScreen extends StatefulWidget {
  const CustomerForgotPasswordScreen({required this.repository, super.key});

  final CustomerRepository repository;

  @override
  State<CustomerForgotPasswordScreen> createState() =>
      _CustomerForgotPasswordScreenState();
}

class _CustomerForgotPasswordScreenState
    extends State<CustomerForgotPasswordScreen> {
  final _email = TextEditingController();
  final _code = TextEditingController();
  final _password = TextEditingController();
  var _sent = false;
  var _busy = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_email, _code, _password]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } on CustomerException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  InputDecoration _field(String label) => InputDecoration(
    labelText: label,
    filled: true,
    fillColor: AppColors.surfaceContainerLowest,
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Quên mật khẩu'),
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            _sent
                ? 'Mã 6 số đã gửi tới ${_email.text.trim()} (hiệu lực 15 phút). Bản demo dùng mã 123456.'
                : 'Nhập email tài khoản khách, AICOS gửi mã 6 số để đặt lại mật khẩu.',
            style: const TextStyle(
              color: AppColors.onSurfaceVariant,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _email,
            enabled: !_sent,
            keyboardType: TextInputType.emailAddress,
            decoration: _field('Email'),
          ),
          if (_sent) ...[
            const SizedBox(height: 12),
            TextField(
              controller: _code,
              keyboardType: TextInputType.number,
              maxLength: 6,
              decoration: _field('Mã xác nhận'),
            ),
            TextField(
              controller: _password,
              obscureText: true,
              decoration: _field('Mật khẩu mới'),
            ),
          ],
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                _error!,
                style: const TextStyle(color: AppColors.error),
              ),
            ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _busy
                ? null
                : () => _run(() async {
                    if (!_sent) {
                      await widget.repository.requestPasswordReset(
                        _email.text.trim(),
                      );
                      setState(() => _sent = true);
                      return;
                    }
                    await widget.repository.resetPassword(
                      email: _email.text.trim(),
                      code: _code.text.trim(),
                      newPassword: _password.text,
                    );
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Đã đặt lại mật khẩu. Hãy đăng nhập.'),
                      ),
                    );
                    Navigator.pop(context);
                  }),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primaryContainer,
              minimumSize: const Size.fromHeight(50),
            ),
            child: Text(_sent ? 'Đặt lại mật khẩu' : 'Gửi mã'),
          ),
        ],
      ),
    );
  }
}
