import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../../widgets/aicos_logo.dart';
import '../../widgets/desktop/aicos_logo_on_dark.dart';
import '../../widgets/desktop/desktop_state_views.dart';
import '../desktop_auth.dart';
import '../desktop_layout.dart';
import '../desktop_session.dart';
import '../desktop_style.dart';

/// Windows counter sign-in — same order as web: credentials first, then branch (never branch before login).
class DesktopLoginScreen extends StatefulWidget {
  const DesktopLoginScreen({required this.session, super.key});
  final DesktopSession session;

  @override
  State<DesktopLoginScreen> createState() => _DesktopLoginScreenState();
}

class _DesktopLoginScreenState extends State<DesktopLoginScreen> {
  final _account = TextEditingController();
  final _password = TextEditingController();
  final _newPassword = TextEditingController();
  final _confirmPassword = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  final _changeKey = GlobalKey<FormState>();
  String? _pickedBranchId;
  bool _obscure = true;

  /// The password the account just signed in with, to refuse a "new" password that is the same.
  String _signedInWith = '';

  DesktopSession get _session => widget.session;

  @override
  void dispose() {
    _account.dispose();
    _password.dispose();
    _newPassword.dispose();
    _confirmPassword.dispose();
    super.dispose();
  }

  Future<void> _submitCredentials() async {
    if (_session.busy) return;
    if (!_formKey.currentState!.validate()) return;
    _signedInWith = _password.text;
    final ok = await _session.beginSignIn(
      account: _account.text,
      password: _password.text,
    );
    if (!ok && mounted) {
      _password.clear();
      setState(() => _pickedBranchId = null);
    } else if (ok && _session.selectingBranch && mounted) {
      setState(() {
        _pickedBranchId = _session.branches.firstOrNull?.id;
      });
    }
  }

  Future<void> _submitNewPassword() async {
    if (_session.busy) return;
    if (!_changeKey.currentState!.validate()) return;
    await _session.changePassword(_newPassword.text);
    if (!mounted) return;
    _newPassword.clear();
    _confirmPassword.clear();
    setState(() => _pickedBranchId = _session.branches.firstOrNull?.id);
  }

  /// The Backend's own rules for a new password: 8 to 100 characters with a letter and a digit.
  String? _newPasswordProblem(String? value) {
    final v = value ?? '';
    if (v.isEmpty) return 'Nhập mật khẩu mới.';
    if (v.length < 8 || v.length > 100) {
      return 'Mật khẩu mới dài từ 8 đến 100 ký tự.';
    }
    if (!RegExp(r'\p{L}', unicode: true).hasMatch(v) ||
        !RegExp(r'\d').hasMatch(v)) {
      return 'Mật khẩu mới cần có chữ cái và chữ số.';
    }
    if (v == _signedInWith) {
      return 'Mật khẩu mới phải khác mật khẩu cũ.';
    }
    return null;
  }

  Future<void> _submitBranch() async {
    if (_session.busy || _pickedBranchId == null) return;
    final ok = await _session.completeSignIn(_pickedBranchId!);
    if (!ok && mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _session,
    builder: (context, _) {
      final wide = DesktopSize.of(context) != DesktopSize.compact;
      final form = _session.selectingBranch
          ? _branchStep(context)
          : _session.changingPassword
          ? _changePasswordForm(context)
          : _credentialsForm(context);
      return Scaffold(
        body: SafeArea(
          child: wide
              ? Row(
                  children: [
                    Expanded(
                      flex: 5,
                      child: _Brand(demo: _session.gateway.isDemo),
                    ),
                    Expanded(flex: 4, child: _scroll(form)),
                  ],
                )
              : _scroll(
                  Column(
                    children: [
                      const AicosLogo(width: 96),
                      const SizedBox(height: 16),
                      form,
                    ],
                  ),
                ),
        ),
      );
    },
  );

  Widget _scroll(Widget child) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: child,
      ),
    ),
  );

  Widget _credentialsForm(BuildContext context) {
    final s = _session;
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Đăng nhập máy quầy',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            s.gateway.isDemo
                ? 'Chế độ Demo: đăng nhập trước — chi nhánh chọn sau theo tài khoản (như bản web).'
                : 'Đăng nhập bằng tài khoản nhân viên. Chi nhánh chọn sau khi hệ thống biết quán của bạn.',
            style: const TextStyle(color: AppColors.onSurfaceVariant),
          ),
          const SizedBox(height: 16),
          if (s.notice != null) DesktopBanner(message: s.notice!),
          if (s.error != null) DesktopBanner(message: s.error!, isError: true),
          TextFormField(
            key: const Key('login-account'),
            controller: _account,
            enabled: !s.busy,
            autofillHints: const [AutofillHints.username],
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: 'Tài khoản',
              border: OutlineInputBorder(),
            ),
            validator: (v) =>
                v == null || v.trim().isEmpty ? 'Nhập tài khoản.' : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            key: const Key('login-password'),
            controller: _password,
            enabled: !s.busy,
            obscureText: _obscure,
            autofillHints: const [AutofillHints.password],
            onFieldSubmitted: (_) => _submitCredentials(),
            decoration: InputDecoration(
              labelText: 'Mật khẩu',
              border: const OutlineInputBorder(),
              suffixIcon: IconButton(
                tooltip: _obscure ? 'Hiện mật khẩu' : 'Ẩn mật khẩu',
                onPressed: () => setState(() => _obscure = !_obscure),
                icon: Icon(
                  _obscure
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                ),
              ),
            ),
            validator: (v) => v == null || v.isEmpty ? 'Nhập mật khẩu.' : null,
          ),
          const SizedBox(height: 16),
          FilledButton(
            key: const Key('login-submit'),
            onPressed: s.busy ? null : _submitCredentials,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: s.busy
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Đăng nhập'),
            ),
          ),
          if (s.gateway.isDemo) ...[
            const SizedBox(height: 16),
            const Text(
              'Đồng bộ web CapheNha — mật khẩu Brand@12345 (hoặc 123456):\n'
              'NV1024 / cashier@caphenha.local · thu ngân\n'
              'PC3001 / barista@caphenha.local · pha chế\n'
              'QL0001 / manager@caphenha.local · quản lý (cả hai).',
              style: TextStyle(
                fontSize: 12,
                color: AppColors.outline,
                height: 1.35,
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Shown when the account signs in but the Backend asks for a new password first. The password it just signed in with is the current one.
  Widget _changePasswordForm(BuildContext context) {
    final s = _session;
    return Form(
      key: _changeKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Đổi mật khẩu lần đầu',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          const Text(
            'Tài khoản mới phải đặt mật khẩu của riêng bạn trước khi dùng máy quầy. Mật khẩu dài 8 ký tự trở lên, có chữ cái và chữ số.',
            style: TextStyle(color: AppColors.onSurfaceVariant),
          ),
          const SizedBox(height: 16),
          if (s.error != null) DesktopBanner(message: s.error!, isError: true),
          TextFormField(
            key: const Key('change-new-password'),
            controller: _newPassword,
            enabled: !s.busy,
            obscureText: _obscure,
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(
              labelText: 'Mật khẩu mới',
              border: const OutlineInputBorder(),
              suffixIcon: IconButton(
                tooltip: _obscure ? 'Hiện mật khẩu' : 'Ẩn mật khẩu',
                onPressed: () => setState(() => _obscure = !_obscure),
                icon: Icon(
                  _obscure
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                ),
              ),
            ),
            validator: _newPasswordProblem,
          ),
          const SizedBox(height: 12),
          TextFormField(
            key: const Key('change-confirm-password'),
            controller: _confirmPassword,
            enabled: !s.busy,
            obscureText: _obscure,
            onFieldSubmitted: (_) => _submitNewPassword(),
            decoration: const InputDecoration(
              labelText: 'Nhập lại mật khẩu mới',
              border: OutlineInputBorder(),
            ),
            validator: (v) =>
                v != _newPassword.text ? 'Hai mật khẩu chưa giống nhau.' : null,
          ),
          const SizedBox(height: 16),
          FilledButton(
            key: const Key('change-submit'),
            onPressed: s.busy ? null : _submitNewPassword,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: s.busy
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Đổi mật khẩu và đăng nhập'),
            ),
          ),
          const SizedBox(height: 12),
          TextButton(
            key: const Key('change-cancel'),
            onPressed: s.busy
                ? null
                : () {
                    _newPassword.clear();
                    _confirmPassword.clear();
                    s.cancelPasswordChange();
                  },
            child: const Text('Quay lại'),
          ),
        ],
      ),
    );
  }

  Widget _branchStep(BuildContext context) {
    final s = _session;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Chọn chi nhánh làm việc',
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 4),
        const Text(
          'Chọn sau khi đăng nhập — theo tài khoản của quán (giống bản web).',
          style: TextStyle(color: AppColors.onSurfaceVariant),
        ),
        const SizedBox(height: 16),
        if (s.error != null) DesktopBanner(message: s.error!, isError: true),
        for (final b in s.branches) ...[
          _BranchTile(
            key: Key('login-branch-${b.id}'),
            branch: b,
            selected: b.id == _pickedBranchId,
            enabled: !s.busy,
            onTap: () => setState(() => _pickedBranchId = b.id),
          ),
          const SizedBox(height: 8),
        ],
        const SizedBox(height: 8),
        FilledButton(
          key: const Key('login-enter'),
          onPressed: s.busy || _pickedBranchId == null ? null : _submitBranch,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: s.busy
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Text('Vào hệ thống'),
          ),
        ),
        const SizedBox(height: 12),
        TextButton(
          key: const Key('login-other-account'),
          onPressed: s.busy
              ? null
              : () async {
                  await s.cancelBranchSelection();
                  if (mounted) {
                    _password.clear();
                    setState(() => _pickedBranchId = null);
                  }
                },
          child: const Text('Đăng nhập tài khoản khác'),
        ),
      ],
    );
  }
}

class _BranchTile extends StatelessWidget {
  const _BranchTile({
    super.key,
    required this.branch,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final DesktopBranch branch;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? const Color(0xFFF8EEE2) : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: selected
              ? DesktopColors.sidebarSelected
              : AppColors.outlineVariant,
          width: selected ? 1.5 : 1,
        ),
      ),
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Icon(
                selected ? Icons.radio_button_checked : Icons.radio_button_off,
                color: selected ? DesktopColors.sidebar : AppColors.outline,
                size: 22,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  branch.name,
                  style: TextStyle(
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    fontSize: 15,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Brand extends StatelessWidget {
  const _Brand({required this.demo});
  final bool demo;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: DesktopColors.sidebar,
    child: Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const AicosLogoOnDark(width: 190),
            const SizedBox(height: 20),
            const Text(
              'AICOS Quầy',
              style: TextStyle(
                color: DesktopColors.sidebarText,
                fontSize: 28,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Thu ngân · Pha chế',
              style: TextStyle(color: DesktopColors.sidebarMuted, fontSize: 16),
            ),
            if (demo) ...[
              const SizedBox(height: 16),
              const DesktopChip(
                'CHẾ ĐỘ DEMO',
                color: AppColors.secondaryContainer,
                onColor: AppColors.onSecondaryContainer,
              ),
            ],
          ],
        ),
      ),
    ),
  );
}
