import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../controllers/customer/customer_hub.dart';
import '../../models/customer/customer_models.dart';
import '../../theme/app_theme.dart';
import 'customer_state_views.dart';
import '../../utils/telex_input_formatter.dart';

/// Customer sign-up with the same rules as the web form (POST /identity/auth/register): full name, email, a password of 8–100
/// characters with at least one letter and one digit, and the same password again. The account is created once the 6-digit code mailed to
/// the address is entered (it is valid for 10 minutes, 5 tries, and can be mailed again after 60 seconds); then the customer is signed in.
/// The cart and the table in use are kept.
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
  final _code = TextEditingController();
  var _obscure = true;
  var _busy = false;
  String? _error;
  SignUpPending? _pending;
  var _cooldown = 0;
  Timer? _ticker;

  @override
  void dispose() {
    _ticker?.cancel();
    _code.dispose();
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
      final pending = await widget.hub.context.register(
        fullName: _name.text.trim(),
        email: _email.text.trim(),
        password: _password.text,
      );
      if (mounted) _enterCodeStep(pending);
    } on CustomerApiException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.message;
        });
      }
    }
  }

  void _enterCodeStep(SignUpPending pending) {
    setState(() {
      _pending = pending;
      _busy = false;
      _error = null;
      _code.clear();
    });
    _startCooldown(pending.resendAfterSeconds);
  }

  void _startCooldown(int seconds) {
    _ticker?.cancel();
    setState(() => _cooldown = seconds);
    _ticker = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted || _cooldown <= 1) {
        timer.cancel();
        if (mounted) setState(() => _cooldown = 0);
        return;
      }
      setState(() => _cooldown -= 1);
    });
  }

  Future<void> _verify() async {
    final pending = _pending;
    if (_busy || pending == null) return;
    final digits = _code.text.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(digits)) {
      setState(() => _error = 'Nhập mã gồm 6 chữ số đã gửi qua email.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.hub.context.verifyRegistration(pending.email, digits);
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

  Future<void> _resend() async {
    final pending = _pending;
    if (_busy || pending == null || _cooldown > 0) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final next = await widget.hub.context.resendRegistration(pending.email);
      if (!mounted) return;
      setState(() {
        _pending = next;
        _busy = false;
        _code.clear();
      });
      _startCooldown(next.resendAfterSeconds);
    } on CustomerApiException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.message;
        });
      }
    }
  }

  void _backToForm() {
    _ticker?.cancel();
    setState(() {
      _pending = null;
      _cooldown = 0;
      _error = null;
      _code.clear();
    });
  }

  Widget _errorBox() => Container(
    key: const ValueKey('register-error'),
    margin: const EdgeInsets.only(top: 10),
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: AppColors.errorContainer,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Text(
      _error!,
      style: const TextStyle(color: AppColors.onErrorContainer, fontSize: 13),
    ),
  );

  Widget _codeStep(SignUpPending pending) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Text(
        'Xác thực email',
        style: TextStyle(
          color: AppColors.primary,
          fontSize: 18,
          fontWeight: FontWeight.w800,
        ),
      ),
      const SizedBox(height: 4),
      Text(
        'Mã gồm 6 chữ số đã được gửi tới ${pending.email}. Mã có hiệu lực trong ${(pending.expiresInSeconds / 60).ceil()} phút.',
        key: const ValueKey('register-code-hint'),
        style: const TextStyle(
          color: AppColors.onSurfaceVariant,
          fontSize: 12,
          height: 1.4,
        ),
      ),
      const SizedBox(height: 14),
      TextFormField(
        key: const ValueKey('register-code'),
        controller: _code,
        keyboardType: TextInputType.number,
        autocorrect: false,
        enableSuggestions: false,
        textInputAction: TextInputAction.done,
        autofillHints: const [AutofillHints.oneTimeCode],
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(6),
        ],
        onFieldSubmitted: (_) => _verify(),
        decoration: _field('Mã xác thực', Icons.pin_outlined),
      ),
      if (_error != null) _errorBox(),
      const SizedBox(height: 14),
      FilledButton(
        key: const ValueKey('register-verify'),
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
        onPressed: _busy ? null : _verify,
        child: Text(_busy ? 'Đang xác thực…' : 'Xác nhận'),
      ),
      TextButton(
        key: const ValueKey('register-resend'),
        onPressed: _busy || _cooldown > 0 ? null : _resend,
        child: Text(
          _cooldown > 0 ? 'Gửi lại mã sau $_cooldown giây' : 'Gửi lại mã',
        ),
      ),
      TextButton(
        key: const ValueKey('register-edit'),
        onPressed: _busy ? null : _backToForm,
        child: const Text('Sửa thông tin'),
      ),
    ],
  );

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
      child: _pending != null
          ? _codeStep(_pending!)
          : Form(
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
                      if (!RegExp(
                        r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                      ).hasMatch(text)) {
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
                  if (_error != null) _errorBox(),
                  const SizedBox(height: 14),
                  FilledButton(
                    key: const ValueKey('register-submit'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                    ),
                    onPressed: _busy ? null : _submit,
                    child: Text(_busy ? 'Đang gửi mã…' : 'Đăng ký'),
                  ),
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () => Navigator.pop(context, false),
                    child: const Text('Để sau'),
                  ),
                ],
              ),
            ),
    ),
  );
}
