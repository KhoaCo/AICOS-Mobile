import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../../widgets/aicos_logo.dart';
import '../../widgets/desktop/aicos_logo_on_dark.dart';
import '../../widgets/desktop/desktop_state_views.dart';
import '../desktop_auth.dart';
import '../desktop_layout.dart';
import '../desktop_session.dart';
import '../desktop_style.dart';

/// Sign-in of the Windows app: branch, account, password. A short or narrow window scrolls the form instead of cutting it.
class DesktopLoginScreen extends StatefulWidget {
  const DesktopLoginScreen({required this.session, super.key});
  final DesktopSession session;

  @override
  State<DesktopLoginScreen> createState() => _DesktopLoginScreenState();
}

class _DesktopLoginScreenState extends State<DesktopLoginScreen> {
  final _account = TextEditingController();
  final _password = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  String? _branchId;
  bool _obscure = true;

  DesktopSession get _session => widget.session;

  @override
  void initState() {
    super.initState();
    // After the first frame: the session notifies its listeners, which must not happen while the tree is being built.
    if (_session.branches.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _session.loadBranches();
      });
    }
  }

  @override
  void dispose() {
    _account.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_session.busy) return;
    if (!_formKey.currentState!.validate()) return;
    final password = _password.text;
    final ok = await _session.signIn(
      account: _account.text,
      password: password,
      branchId: _branchId,
    );
    if (!ok && mounted) _password.clear();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _session,
    builder: (context, _) {
      final wide = DesktopSize.of(context) != DesktopSize.compact;
      final form = _form(context);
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

  Widget _form(BuildContext context) {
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
                ? 'Chế độ Demo: dữ liệu mẫu, không gửi lên máy chủ.'
                : 'Đăng nhập bằng tài khoản nhân viên của chi nhánh.',
            style: const TextStyle(color: AppColors.onSurfaceVariant),
          ),
          const SizedBox(height: 16),
          if (s.error != null) DesktopBanner(message: s.error!, isError: true),
          if (s.branchError != null)
            DesktopBanner(
              message: s.branchError!,
              isError: true,
              actionLabel: 'Tải lại',
              onAction: s.branchesLoading ? null : s.loadBranches,
            ),
          DropdownButtonFormField<String>(
            key: const Key('login-branch'),
            initialValue: _branchId,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Chi nhánh',
              border: OutlineInputBorder(),
            ),
            hint: Text(
              s.branchesLoading ? 'Đang tải chi nhánh…' : 'Chọn chi nhánh',
            ),
            items: [
              for (final DesktopBranch b in s.branches)
                DropdownMenuItem(value: b.id, child: Text(b.name)),
            ],
            onChanged: s.busy ? null : (v) => setState(() => _branchId = v),
            validator: (v) => v == null ? 'Chọn chi nhánh làm việc.' : null,
          ),
          const SizedBox(height: 12),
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
            onFieldSubmitted: (_) => _submit(),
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
            onPressed: s.busy ? null : _submit,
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
              'Tài khoản Demo (mật khẩu 123456): NV1024 thu ngân · PC3001 pha chế · QL0001 quản lý (cả hai).',
              style: TextStyle(fontSize: 12, color: AppColors.outline),
            ),
          ],
        ],
      ),
    );
  }
}

class _Brand extends StatelessWidget {
  const _Brand({required this.demo});
  final bool demo;

  @override
  Widget build(BuildContext context) => ColoredBox(
    // The same dark brown as the sidebar after sign-in, with the logo redrawn for it (no white tile).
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
