import 'package:flutter/material.dart';

import '../../controllers/customer_session_controller.dart';
import '../../navigation/app_router.dart';
import '../../repositories/customer_repository.dart';
import '../../theme/app_theme.dart';
import '../../widgets/aicos_logo.dart';

/// Member sign-up, as on the web: name, email, password twice and the terms. No email code: the account is signed in at once.
class CustomerRegisterScreen extends StatefulWidget {
  const CustomerRegisterScreen({required this.session, super.key});

  final CustomerSessionController session;

  @override
  State<CustomerRegisterScreen> createState() => _CustomerRegisterScreenState();
}

class _CustomerRegisterScreenState extends State<CustomerRegisterScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  var _terms = false;
  var _hide = true;
  var _busy = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_name, _email, _password, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    if (!_terms) {
      setState(() => _error = 'Bạn cần đồng ý điều khoản sử dụng.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.session.register(
        fullName: _name.text,
        email: _email.text,
        password: _password.text,
      );
      if (!mounted) return;
      Navigator.pushNamedAndRemoveUntil(
        context,
        AppRoutes.customer,
        (route) => false,
      );
    } on CustomerException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  InputDecoration _field(String label, {Widget? suffix}) => InputDecoration(
    labelText: label,
    filled: true,
    fillColor: AppColors.surfaceContainerLowest,
    suffixIcon: suffix,
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Đăng ký khách hàng'),
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
      ),
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const Center(child: AicosLogo(width: 90)),
              const SizedBox(height: 8),
              const Text(
                'Tạo tài khoản để đặt mang đi, tích điểm và dùng voucher ở mọi quán trên AICOS.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.onSurfaceVariant),
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                decoration: _field('Họ và tên'),
                validator: (v) =>
                    (v ?? '').trim().length < 2 ? 'Nhập họ tên' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                decoration: _field('Email'),
                validator: (v) =>
                    RegExp(
                      r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                    ).hasMatch((v ?? '').trim())
                    ? null
                    : 'Email chưa đúng',
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _password,
                obscureText: _hide,
                decoration: _field(
                  'Mật khẩu',
                  suffix: IconButton(
                    onPressed: () => setState(() => _hide = !_hide),
                    icon: Icon(_hide ? Icons.visibility : Icons.visibility_off),
                  ),
                ),
                validator: (v) {
                  final s = v ?? '';
                  return s.length >= 8 &&
                          RegExp('[A-Za-z]').hasMatch(s) &&
                          RegExp(r'\d').hasMatch(s)
                      ? null
                      : 'Tối thiểu 8 ký tự, có chữ và số';
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _confirm,
                obscureText: _hide,
                decoration: _field('Nhập lại mật khẩu'),
                validator: (v) =>
                    v == _password.text ? null : 'Mật khẩu nhập lại chưa khớp',
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: _terms,
                onChanged: (v) => setState(() => _terms = v ?? false),
                title: const Text(
                  'Tôi đồng ý Điều khoản sử dụng và Chính sách bảo mật',
                  style: TextStyle(fontSize: 13),
                ),
              ),
              if (_error != null)
                Text(_error!, style: const TextStyle(color: AppColors.error)),
              const SizedBox(height: 12),
              FilledButton(
                key: const Key('register-submit'),
                onPressed: _busy ? null : _submit,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primaryContainer,
                  minimumSize: const Size.fromHeight(50),
                ),
                child: Text(_busy ? 'Đang tạo tài khoản...' : 'Tạo tài khoản'),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: null,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(46),
                ),
                icon: const Icon(Icons.g_mobiledata, size: 28),
                label: const Text('Tiếp tục với Google (khi nối Backend)'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Đã có tài khoản? Đăng nhập'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
