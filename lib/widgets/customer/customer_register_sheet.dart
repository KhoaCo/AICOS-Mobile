import 'package:flutter/material.dart';

import '../../controllers/customer/customer_hub.dart';
import '../../models/customer/customer_models.dart';
import '../../theme/app_theme.dart';
import 'customer_state_views.dart';
import '../../utils/telex_input_formatter.dart';

/// Customer sign-up with the same rules as the web form (POST /identity/auth/register): full name, email, a password of 8–100
/// characters with at least one letter and one digit, and the same password again. A new account is signed in at once; the cart and
/// the table in use are kept.
Future<bool> showCustomerRegister(BuildContext context, CustomerHub hub) async {
  final ok = await showCustomerSheet<bool>(
    context,
    builder: (_) => _RegisterSheet(hub: hub),
  );
  return ok == true;
}

/// The web password rule, also used by tests.
String? registerPasswordError(String value) {
  if (value.isEmpty) return 'Nhập mật khẩu.';
  if (value.length < 8) return 'Mật khẩu cần ít nhất 8 ký tự.';
  if (value.length > 100) return 'Mật khẩu tối đa 100 ký tự.';
  if (!RegExp(r'[A-Za-z]').hasMatch(value) || !RegExp(r'\d').hasMatch(value)) {
    return 'Mật khẩu cần có cả chữ và số.';
  }
  return null;
}

class _RegisterSheet extends StatefulWidget {
  const _RegisterSheet({required this.hub});
  final CustomerHub hub;

  @override
  State<_RegisterSheet> createState() => _RegisterSheetState();
}

class _RegisterSheetState extends State<_RegisterSheet> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  var _obscure = true;
  var _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.hub.context.register(
        fullName: _name.text.trim(),
        email: _email.text.trim(),
        password: _password.text,
      );
      if (mounted) Navigator.pop(context, true);
    } on CustomerApiException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.message;
        });
      }
    }
  }

  InputDecoration _field(String label, IconData icon, {Widget? suffix}) =>
      InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon),
        suffixIcon: suffix,
        border: const OutlineInputBorder(),
      );

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.fromLTRB(
        20,
        18,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Tạo tài khoản khách hàng',
              style: TextStyle(
                color: AppColors.primary,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              widget.hub.context.brand == null
                  ? 'Dùng chung tài khoản với website khách hàng.'
                  : 'Dùng chung tài khoản với website. Bạn sẽ là thành viên của ${widget.hub.context.brand!.name}.',
              style: const TextStyle(
                color: AppColors.onSurfaceVariant,
                fontSize: 12,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 14),
            TextFormField(
              key: const ValueKey('register-name'),
              inputFormatters: const [TelexInputFormatter()],
              controller: _name,
              textInputAction: TextInputAction.next,
              textCapitalization: TextCapitalization.words,
              autofillHints: const [AutofillHints.name],
              decoration: _field('Họ và tên', Icons.person_outline),
              validator: (value) {
                final text = value?.trim() ?? '';
                if (text.isEmpty) return 'Nhập họ và tên.';
                if (text.length > 100) return 'Họ tên tối đa 100 ký tự.';
                return null;
              },
            ),
            const SizedBox(height: 10),
            TextFormField(
              key: const ValueKey('register-email'),
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              enableSuggestions: false,
              textCapitalization: TextCapitalization.none,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.email],
              decoration: _field('Email', Icons.mail_outline),
              validator: (value) {
                final text = value?.trim() ?? '';
                if (text.isEmpty) return 'Nhập email.';
                if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(text)) {
                  return 'Email chưa hợp lệ.';
                }
                return null;
              },
            ),
            const SizedBox(height: 10),
            TextFormField(
              key: const ValueKey('register-password'),
              controller: _password,
              obscureText: _obscure,
              // Typed exactly as the keys are pressed (see the login sheet): no Telex composing, suggestions or auto-capital.
              keyboardType: TextInputType.visiblePassword,
              autocorrect: false,
              enableSuggestions: false,
              enableIMEPersonalizedLearning: false,
              textCapitalization: TextCapitalization.none,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.newPassword],
              decoration: _field(
                'Mật khẩu',
                Icons.lock_outline,
                suffix: IconButton(
                  tooltip: _obscure ? 'Hiện mật khẩu' : 'Ẩn mật khẩu',
                  icon: Icon(
                    _obscure
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                  onPressed: () => setState(() => _obscure = !_obscure),
                ),
              ),
              validator: (value) => registerPasswordError(value ?? ''),
            ),
            const Padding(
              padding: EdgeInsets.only(top: 4, left: 4),
              child: Text(
                '8–100 ký tự, có cả chữ và số.',
                style: TextStyle(color: AppColors.outline, fontSize: 11),
              ),
            ),
            const SizedBox(height: 10),
            TextFormField(
              key: const ValueKey('register-confirm'),
              controller: _confirm,
              obscureText: _obscure,
              keyboardType: TextInputType.visiblePassword,
              autocorrect: false,
              enableSuggestions: false,
              enableIMEPersonalizedLearning: false,
              textCapitalization: TextCapitalization.none,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _submit(),
              decoration: _field('Nhập lại mật khẩu', Icons.lock_outline),
              validator: (value) {
                if ((value ?? '').isEmpty) return 'Nhập lại mật khẩu.';
                if (value != _password.text) {
                  return 'Mật khẩu nhập lại không khớp.';
                }
                return null;
              },
            ),
            if (_error != null)
              Container(
                key: const ValueKey('register-error'),
                margin: const EdgeInsets.only(top: 10),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.errorContainer,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  _error!,
                  style: const TextStyle(
                    color: AppColors.onErrorContainer,
                    fontSize: 13,
                  ),
                ),
              ),
            const SizedBox(height: 14),
            FilledButton(
              key: const ValueKey('register-submit'),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              onPressed: _busy ? null : _submit,
              child: Text(_busy ? 'Đang tạo tài khoản…' : 'Đăng ký'),
            ),
            TextButton(
              onPressed: _busy ? null : () => Navigator.pop(context, false),
              child: const Text('Để sau'),
            ),
          ],
        ),
      ),
    ),
  );
}
