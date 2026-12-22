import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../controllers/customer/customer_hub.dart';
import '../../models/customer/customer_models.dart';
import '../../repositories/customer/customer_demo_fixtures.dart';
import '../../services/customer/google_sign_in_service.dart';
import '../../services/customer/phone_otp_service.dart';
import '../../theme/app_theme.dart';
import 'customer_forgot_password_sheet.dart';
import 'customer_state_views.dart';

/// Customer sign-in. It only sets identity: the cart, table session and operation keys are left untouched, and no
/// order or payment is created or repeated. Against the real Backend the customer signs in with a phone number and an SMS code
/// (a new number gets an account at once). The email form is hidden then unless [emailLogin] (see [PhoneAuthConfig.emailLogin]);
/// without phone sign-in it is the only form. Demo credentials are shown only in Demo Mode.
Future<bool> showCustomerLogin(
  BuildContext context,
  CustomerHub hub, {
  PhoneOtpService? otp,
  GoogleSignInService? google,
  bool emailLogin = PhoneAuthConfig.emailLogin,
}) async {
  final ok = await showCustomerSheet<bool>(
    context,
    builder: (_) => _LoginSheet(
      hub: hub,
      otp: otp ?? FirebasePhoneOtpService.instance,
      google: google ?? PluginGoogleSignInService.instance,
      emailLogin: emailLogin,
    ),
  );
  return ok == true;
}

/// Whether customers sign in with a phone number and an SMS code in this build.
bool phoneLoginReady(CustomerHub hub, [PhoneOtpService? otp]) =>
    hub.context.phoneLogin &&
    (otp ?? FirebasePhoneOtpService.instance).available;

class _LoginSheet extends StatefulWidget {
  const _LoginSheet({
    required this.hub,
    required this.otp,
    required this.google,
    required this.emailLogin,
  });
  final CustomerHub hub;
  final PhoneOtpService otp;
  final GoogleSignInService google;
  final bool emailLogin;

  @override
  State<_LoginSheet> createState() => _LoginSheetState();
}

class _LoginSheetState extends State<_LoginSheet> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _phone = TextEditingController();
  final _code = TextEditingController();
  var _obscure = true;
  var _busy = false;
  String? _error;

  late final _phoneReady = phoneLoginReady(widget.hub, widget.otp);
  late var _byPhone = _phoneReady;
  late final _googleReady =
      widget.hub.context.phoneLogin && widget.google.available;
  String? _verificationId, _sentTo;
  int? _resendToken;
  var _resendIn = 0;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    _email.dispose();
    _password.dispose();
    _phone.dispose();
    _code.dispose();
    super.dispose();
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

  Future<void> _sendCode({bool resend = false}) => _run(() async {
    final e164 = toE164Vn(resend ? _sentTo ?? '' : _phone.text);
    if (e164 == null) {
      throw const CustomerApiException(
        'Số điện thoại chưa hợp lệ (ví dụ 0912 345 678).',
      );
    }
    final sent = await widget.otp.sendCode(
      e164,
      resendToken: resend ? _resendToken : null,
    );
    if (sent.idToken != null) {
      // Android read the SMS by itself.
      await _finish(sent.idToken!);
      return;
    }
    if (!mounted) return;
    setState(() {
      _sentTo = e164;
      _verificationId = sent.verificationId;
      _resendToken = sent.resendToken;
      _code.clear();
    });
    _startResendTimer();
  });

  void _startResendTimer() {
    _timer?.cancel();
    setState(() => _resendIn = 60);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted || _resendIn <= 1) {
        t.cancel();
        if (mounted) setState(() => _resendIn = 0);
        return;
      }
      setState(() => _resendIn -= 1);
    });
  }

  Future<void> _confirmCode() => _run(() async {
    final code = _code.text.trim();
    if (!RegExp(r'^[0-9]{6}$').hasMatch(code)) {
      throw const CustomerApiException('Nhập đủ 6 số của mã OTP.');
    }
    await _finish(await widget.otp.confirm(_verificationId!, code));
  });

  /// True while the Google sign-in runs, so the OTP button does not say it is sending a code.
  var _googleBusy = false;

  Future<void> _google() async {
    _googleBusy = true;
    try {
      await _run(() async {
        final token = await widget.google.idToken();
        if (token == null) return; // The customer closed the account picker.
        await widget.hub.context.loginWithGoogle(token);
        if (mounted) Navigator.pop(context, true);
      });
    } finally {
      _googleBusy = false;
    }
  }

  /// "hoặc" + "Tiếp tục với Google", under the phone form (only before a code was sent) and under the email form.
  List<Widget> _googleButton() => [
    const SizedBox(height: 12),
    const Row(
      children: [
        Expanded(child: Divider()),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 10),
          child: Text(
            'hoặc',
            style: TextStyle(color: AppColors.onSurfaceVariant, fontSize: 12),
          ),
        ),
        Expanded(child: Divider()),
      ],
    ),
    const SizedBox(height: 12),
    OutlinedButton.icon(
      key: const ValueKey('login-google'),
      style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
      onPressed: _busy ? null : _google,
      icon: const Text(
        'G',
        style: TextStyle(
          color: Color(0xFF4285F4),
          fontSize: 18,
          fontWeight: FontWeight.w800,
        ),
      ),
      label: Text(_googleBusy ? 'Đang mở Google…' : 'Tiếp tục với Google'),
    ),
  ];

  Future<void> _finish(String idToken) async {
    await widget.hub.context.loginWithPhone(idToken);
    if (mounted) Navigator.pop(context, true);
  }

  static String _pretty(String e164) {
    final d = '0${e164.substring(3)}';
    return d.length == 10
        ? '${d.substring(0, 4)} ${d.substring(4, 7)} ${d.substring(7)}'
        : d;
  }

  Widget _errorBox() => Container(
    key: const ValueKey('login-error'),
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

  List<Widget> _phoneStep() {
    final sentTo = _sentTo;
    if (sentTo == null) {
      return [
        const Text(
          'Nhập số điện thoại, mình gửi mã OTP qua SMS. Chưa có tài khoản thì hệ thống tự tạo, không cần email hay mật khẩu.',
          style: TextStyle(
            color: AppColors.onSurfaceVariant,
            fontSize: 12,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 14),
        TextField(
          key: const ValueKey('login-phone'),
          controller: _phone,
          keyboardType: TextInputType.phone,
          autofillHints: const [AutofillHints.telephoneNumber],
          textInputAction: TextInputAction.done,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[0-9+ ]')),
            LengthLimitingTextInputFormatter(15),
          ],
          onSubmitted: (_) => _sendCode(),
          decoration: const InputDecoration(
            labelText: 'Số điện thoại',
            hintText: '0912 345 678',
            prefixIcon: Icon(Icons.phone_iphone),
            border: OutlineInputBorder(),
          ),
        ),
        if (_error != null) _errorBox(),
        const SizedBox(height: 14),
        FilledButton(
          key: const ValueKey('login-send-otp'),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
          onPressed: _busy ? null : _sendCode,
          child: Text(_busy && !_googleBusy ? 'Đang gửi mã…' : 'Gửi mã OTP'),
        ),
        if (_googleReady) ..._googleButton(),
      ];
    }
    return [
      Row(
        children: [
          Expanded(
            child: Text(
              'Mã OTP đã gửi tới ${_pretty(sentTo)}',
              style: const TextStyle(
                color: AppColors.onSurfaceVariant,
                fontSize: 13,
              ),
            ),
          ),
          TextButton(
            key: const ValueKey('login-change-phone'),
            onPressed: _busy
                ? null
                : () => setState(() {
                    _sentTo = _verificationId = null;
                    _error = null;
                    _timer?.cancel();
                    _resendIn = 0;
                  }),
            child: const Text('Đổi số'),
          ),
        ],
      ),
      const SizedBox(height: 8),
      TextField(
        key: const ValueKey('login-otp'),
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
        onChanged: (v) {
          if (v.length == 6) _confirmCode();
        },
        decoration: const InputDecoration(
          labelText: 'Mã OTP (6 số)',
          border: OutlineInputBorder(),
          counterText: '',
        ),
      ),
      if (_error != null) _errorBox(),
      const SizedBox(height: 14),
      FilledButton(
        key: const ValueKey('login-confirm-otp'),
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
        onPressed: _busy ? null : _confirmCode,
        child: Text(_busy ? 'Đang xác nhận…' : 'Xác nhận'),
      ),
      TextButton(
        key: const ValueKey('login-resend-otp'),
        onPressed: _busy || _resendIn > 0
            ? null
            : () => _sendCode(resend: true),
        child: Text(
          _resendIn > 0 ? 'Gửi lại mã sau ${_resendIn}s' : 'Gửi lại mã',
        ),
      ),
    ];
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.hub.context.login(_email.text, _password.text);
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
              'Đăng nhập khách hàng',
              style: TextStyle(
                color: AppColors.primary,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 4),
            if (_byPhone)
              ..._phoneStep()
            else ...[
              const Text(
                'Tài khoản tách riêng với khách: bàn và giỏ hàng của khách không chuyển sang tài khoản. Sau khi đăng nhập, quét lại QR trên bàn để gọi món.',
                style: TextStyle(
                  color: AppColors.onSurfaceVariant,
                  fontSize: 12,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 14),
              TextFormField(
                key: const ValueKey('login-email'),
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                // The keyboard must not "fix" an address (Vietnamese Telex keyboards turn "test" into "tét").
                autocorrect: false,
                enableSuggestions: false,
                textCapitalization: TextCapitalization.none,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.email],
                decoration: const InputDecoration(
                  labelText: 'Email',
                  prefixIcon: Icon(Icons.mail_outline),
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  final text = value?.trim() ?? '';
                  if (text.isEmpty) return 'Nhập email.';
                  if (!text.contains('@')) return 'Email chưa hợp lệ.';
                  return null;
                },
              ),
              const SizedBox(height: 10),
              TextFormField(
                key: const ValueKey('login-password'),
                controller: _password,
                obscureText: _obscure,
                // A password is typed exactly as the keys are pressed: no composing (Telex), suggestions, auto-capital or learning by the
                // keyboard. Otherwise the stored password differs from the one the person thinks they typed and they can never sign in again.
                keyboardType: TextInputType.visiblePassword,
                autocorrect: false,
                enableSuggestions: false,
                enableIMEPersonalizedLearning: false,
                textCapitalization: TextCapitalization.none,
                autofillHints: const [AutofillHints.password],
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _submit(),
                decoration: InputDecoration(
                  labelText: 'Mật khẩu',
                  prefixIcon: const Icon(Icons.lock_outline),
                  border: const OutlineInputBorder(),
                  suffixIcon: IconButton(
                    tooltip: _obscure ? 'Hiện mật khẩu' : 'Ẩn mật khẩu',
                    icon: Icon(
                      _obscure
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                    onPressed: () => setState(() => _obscure = !_obscure),
                  ),
                ),
                validator: (value) =>
                    (value ?? '').isEmpty ? 'Nhập mật khẩu.' : null,
              ),
              if (_error != null)
                Container(
                  key: const ValueKey('login-error'),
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
                key: const ValueKey('login-submit'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                ),
                onPressed: _busy ? null : _submit,
                child: Text(_busy ? 'Đang đăng nhập…' : 'Đăng nhập'),
              ),
              TextButton(
                key: const ValueKey('login-forgot'),
                onPressed: _busy
                    ? null
                    : () async {
                        final done = await showCustomerForgotPassword(
                          context,
                          widget.hub,
                          email: _email.text,
                        );
                        if (done && mounted) {
                          _password.clear();
                          setState(() => _error = null);
                        }
                      },
                child: const Text('Quên mật khẩu?'),
              ),
              if (_googleReady) ..._googleButton(),
              if (widget.hub.isDemo) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Wrap(
                        spacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          DemoBadge(),
                          Text(
                            'Tài khoản Demo',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${CustomerDemoFixtures.customer.email} · ${CustomerDemoFixtures.customerPassword}',
                        style: const TextStyle(
                          fontFamily: 'SpaceGrotesk',
                          fontSize: 12,
                        ),
                      ),
                      TextButton(
                        key: const ValueKey('login-fill-demo'),
                        onPressed: () {
                          _email.text = CustomerDemoFixtures.customer.email;
                          _password.text =
                              CustomerDemoFixtures.customerPassword;
                        },
                        child: const Text('Điền tài khoản Demo'),
                      ),
                    ],
                  ),
                ),
              ],
            ],
            if (_phoneReady && widget.emailLogin)
              TextButton(
                key: const ValueKey('login-switch-method'),
                onPressed: _busy
                    ? null
                    : () => setState(() {
                        _byPhone = !_byPhone;
                        _error = null;
                      }),
                child: Text(
                  _byPhone
                      ? 'Đăng nhập bằng email'
                      : 'Đăng nhập bằng số điện thoại',
                ),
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
