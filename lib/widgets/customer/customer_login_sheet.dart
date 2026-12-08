import 'package:flutter/material.dart';

import '../../controllers/customer/customer_hub.dart';
import '../../models/customer/customer_models.dart';
import '../../repositories/customer/customer_demo_fixtures.dart';
import '../../theme/app_theme.dart';
import 'customer_state_views.dart';

/// Customer sign-in. It only sets identity: the cart, table session and operation keys are left untouched, and no
/// order or payment is created or repeated. Demo credentials are shown only in Demo Mode.
Future<bool> showCustomerLogin(BuildContext context, CustomerHub hub) async {
  final ok = await showCustomerSheet<bool>(
    context,
    builder: (_) => _LoginSheet(hub: hub),
  );
  return ok == true;
}

class _LoginSheet extends StatefulWidget {
  const _LoginSheet({required this.hub});
  final CustomerHub hub;

  @override
  State<_LoginSheet> createState() => _LoginSheetState();
}

class _LoginSheetState extends State<_LoginSheet> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  var _obscure = true;
  var _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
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
                        _password.text = CustomerDemoFixtures.customerPassword;
                      },
                      child: const Text('Điền tài khoản Demo'),
                    ),
                  ],
                ),
              ),
            ],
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
