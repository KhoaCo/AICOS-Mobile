import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../controllers/customer/customer_hub.dart';
import '../../models/customer/customer_models.dart';
import '../../theme/app_theme.dart';
import 'customer_register_sheet.dart' show registerPasswordError;
import 'customer_state_views.dart';

/// "Quên mật khẩu": the email, then the 6-digit code mailed to it with a new password. The answer to the first step is the same whether or
/// not the address has an account. The code is valid for 10 minutes, 5 tries, and can be mailed again after 60 seconds. Returns true once
/// the password was changed (every old session is signed out).
Future<bool> showCustomerForgotPassword(
  BuildContext context,
  CustomerHub hub, {
  String email = '',
}) async {
  final ok = await showCustomerSheet<bool>(
    context,
    builder: (_) => _ForgotSheet(hub: hub, email: email),
  );
  return ok == true;
}

class _ForgotSheet extends StatefulWidget {
  const _ForgotSheet({required this.hub, required this.email});
  final CustomerHub hub;
  final String email;

  @override
  State<_ForgotSheet> createState() => _ForgotSheetState();
}

class _ForgotSheetState extends State<_ForgotSheet> {
  final _form = GlobalKey<FormState>();
  late final _email = TextEditingController(text: widget.email.trim());
  final _code = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  var _obscure = true;
  var _busy = false;
  var _sent = false;
  var _cooldown = 0;
  String? _error;
  Timer? _ticker;

  @override
  void dispose() {
    _ticker?.cancel();
    _email.dispose();
    _code.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  void _startCooldown() {
    _ticker?.cancel();
    setState(() => _cooldown = 60);
    _ticker = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted || _cooldown <= 1) {
        t.cancel();
        if (mounted) setState(() => _cooldown = 0);
        return;
      }
      setState(() => _cooldown -= 1);
    });
  }

  Future<void> _run(Future<void> Function() work) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await work();
    } on CustomerApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _send() => _run(() async {
    await widget.hub.context.requestPasswordReset(_email.text);
    if (!mounted) return;
    setState(() => _sent = true);
    _startCooldown();
  });

  Future<void> _resend() => _run(() async {
    await widget.hub.context.requestPasswordReset(_email.text);
    if (!mounted) return;
    _code.clear();
    _startCooldown();
  });

  Future<void> _reset() async {
    if (_busy || !_form.currentState!.validate()) return;
    await _run(() async {
      await widget.hub.context.resetPassword(
        email: _email.text,
        code: _code.text,
        newPassword: _password.text,
      );
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(
          content: Text('Mật khẩu đã được thay đổi. Hãy đăng nhập lại.'),
        ),
      );
      Navigator.pop(context, true);
    });
  }

  Widget _errorBox() => Container(
    key: const ValueKey('forgot-error'),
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

  InputDecoration _passwordDecoration(String label) => InputDecoration(
    labelText: label,
    prefixIcon: const Icon(Icons.lock_outline),
    border: const OutlineInputBorder(),
    suffixIcon: IconButton(
      tooltip: _obscure ? 'Hiện mật khẩu' : 'Ẩn mật khẩu',
      icon: Icon(
        _obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
      ),
      onPressed: () => setState(() => _obscure = !_obscure),
    ),
  );

  List<Widget> _emailStep() => [
    const Text(
      'Nhập email đã đăng ký, mình gửi mã xác thực gồm 6 số tới hộp thư của bạn.',
      style: TextStyle(
        color: AppColors.onSurfaceVariant,
        fontSize: 12,
        height: 1.4,
      ),
    ),
    const SizedBox(height: 14),
    TextFormField(
      key: const ValueKey('forgot-email'),
      controller: _email,
      keyboardType: TextInputType.emailAddress,
      autocorrect: false,
      enableSuggestions: false,
      textCapitalization: TextCapitalization.none,
      textInputAction: TextInputAction.done,
      onFieldSubmitted: (_) => _send(),
      decoration: const InputDecoration(
        labelText: 'Email',
        prefixIcon: Icon(Icons.mail_outline),
        border: OutlineInputBorder(),
      ),
    ),
    if (_error != null) _errorBox(),
    const SizedBox(height: 14),
    FilledButton(
      key: const ValueKey('forgot-send'),
      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
      onPressed: _busy ? null : _send,
      child: Text(_busy ? 'Đang gửi mã…' : 'Gửi mã xác thực'),
    ),
  ];

  List<Widget> _resetStep() => [
    Text(
      'Nếu ${_email.text.trim()} có tài khoản, mã xác thực đã được gửi tới hộp thư của bạn. Mã có hiệu lực 10 phút.',
      key: const ValueKey('forgot-hint'),
      style: const TextStyle(
        color: AppColors.onSurfaceVariant,
        fontSize: 12,
        height: 1.4,
      ),
    ),
    const SizedBox(height: 14),
    TextFormField(
      key: const ValueKey('forgot-code'),
      controller: _code,
      autofocus: true,
      keyboardType: TextInputType.number,
      autofillHints: const [AutofillHints.oneTimeCode],
      textAlign: TextAlign.center,
      style: const TextStyle(
        fontSize: 22,
        letterSpacing: 10,
        fontWeight: FontWeight.w700,
      ),
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(6),
      ],
      decoration: const InputDecoration(
        labelText: 'Mã xác thực (6 số)',
        border: OutlineInputBorder(),
        counterText: '',
      ),
      validator: (value) => RegExp(r'^[0-9]{6}$').hasMatch((value ?? '').trim())
          ? null
          : 'Nhập đủ 6 số trong email.',
    ),
    const SizedBox(height: 10),
    TextFormField(
      key: const ValueKey('forgot-password'),
      controller: _password,
      obscureText: _obscure,
      keyboardType: TextInputType.visiblePassword,
      autocorrect: false,
      enableSuggestions: false,
      enableIMEPersonalizedLearning: false,
      textCapitalization: TextCapitalization.none,
      textInputAction: TextInputAction.next,
      decoration: _passwordDecoration('Mật khẩu mới'),
      validator: (value) => registerPasswordError(value ?? ''),
    ),
    const SizedBox(height: 10),
    TextFormField(
      key: const ValueKey('forgot-confirm'),
      controller: _confirm,
      obscureText: _obscure,
      keyboardType: TextInputType.visiblePassword,
      autocorrect: false,
      enableSuggestions: false,
      enableIMEPersonalizedLearning: false,
      textCapitalization: TextCapitalization.none,
      textInputAction: TextInputAction.done,
      onFieldSubmitted: (_) => _reset(),
      decoration: _passwordDecoration('Nhập lại mật khẩu mới'),
      validator: (value) =>
          value == _password.text ? null : 'Mật khẩu nhập lại chưa khớp.',
    ),
    if (_error != null) _errorBox(),
    const SizedBox(height: 14),
    FilledButton(
      key: const ValueKey('forgot-submit'),
      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
      onPressed: _busy ? null : _reset,
      child: Text(_busy ? 'Đang đổi mật khẩu…' : 'Đổi mật khẩu'),
    ),
    TextButton(
      key: const ValueKey('forgot-resend'),
      onPressed: _busy || _cooldown > 0 ? null : _resend,
      child: Text(
        _cooldown > 0 ? 'Gửi lại mã sau ${_cooldown}s' : 'Gửi lại mã',
      ),
    ),
    TextButton(
      key: const ValueKey('forgot-edit'),
      onPressed: _busy
          ? null
          : () => setState(() {
              _sent = false;
              _error = null;
              _ticker?.cancel();
              _cooldown = 0;
            }),
      child: const Text('Đổi email'),
    ),
  ];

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
              'Quên mật khẩu',
              style: TextStyle(
                color: AppColors.primary,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 4),
            ...(_sent ? _resetStep() : _emailStep()),
            TextButton(
              onPressed: _busy ? null : () => Navigator.pop(context, false),
              child: const Text('Quay lại'),
            ),
          ],
        ),
      ),
    ),
  );
}
