import 'package:flutter/material.dart';

import '../../models/demo_credentials.dart';
import '../../theme/app_theme.dart';
import 'login_error_alert.dart';
import 'login_input_field.dart';

class LoginFormCard extends StatelessWidget {
  const LoginFormCard({
    required this.formKey,
    required this.branchController,
    required this.accountController,
    required this.passwordController,
    required this.branches,
    required this.obscurePassword,
    required this.rememberShift,
    required this.isLoading,
    required this.showError,
    required this.showDemoCredentials,
    required this.onTogglePassword,
    required this.onRememberChanged,
    required this.onDismissError,
    required this.onForgotPassword,
    required this.onSubmit,
    this.online = false,
    this.branchSelector,
    this.errorMessage,
    super.key,
  });

  final GlobalKey<FormState> formKey;
  final TextEditingController branchController;
  final TextEditingController accountController;
  final TextEditingController passwordController;
  final List<String> branches;
  final bool obscurePassword;
  final bool rememberShift;
  final bool isLoading;
  final bool showError;
  final bool showDemoCredentials;
  final VoidCallback onTogglePassword;
  final ValueChanged<bool?> onRememberChanged;
  final VoidCallback onDismissError;
  final VoidCallback onForgotPassword;
  final VoidCallback onSubmit;
  final bool online;
  final Widget? branchSelector;
  final String? errorMessage;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(12),
        boxShadow: const [
          BoxShadow(
            color: Color(0x14000000),
            blurRadius: 4,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          // AnimatedSize has no keyed children, so dismissing and showing the
          // same error again within the animation cannot create duplicate keys.
          AnimatedSize(
            duration: const Duration(milliseconds: 300),
            alignment: Alignment.topCenter,
            child: showError
                ? Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: LoginErrorAlert(
                      onDismiss: onDismissError,
                      message: errorMessage,
                    ),
                  )
                : const SizedBox(width: double.infinity),
          ),
          Form(
            key: formKey,
            child: Column(
              children: [
                if (online && branchSelector != null) ...[
                  branchSelector!,
                  const SizedBox(height: 12),
                ],
                if (!online) ...[
                  LoginInputField(
                    label: 'Chi nhánh làm việc',
                    trailingLabel: 'Ca Sáng',
                    trailingColor: AppColors.secondary,
                    controller: branchController,
                    hint: 'Chọn hoặc nhập chi nhánh (vd: Hồ Con Rùa)',
                    icon: Icons.storefront_outlined,
                    iconColor: AppColors.secondary,
                    action: TextInputAction.next,
                    suffix: _BranchMenu(
                      branches: branches,
                      onSelected: (value) => branchController.text = value,
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                LoginInputField(
                  label: online
                      ? 'Email hoặc tên đăng nhập'
                      : 'Email hoặc Mã nhân viên',
                  trailingLabel: online ? null : 'Ví dụ: NV1024',
                  controller: accountController,
                  hint: online
                      ? 'Nhập tài khoản nhân viên'
                      : 'nv.linh@aicos.coffee hoặc NV1024',
                  icon: Icons.badge_outlined,
                  action: TextInputAction.next,
                ),
                const SizedBox(height: 12),
                LoginInputField(
                  label: online ? 'Mật khẩu' : 'Mật khẩu ca trực',
                  controller: passwordController,
                  hint: '••••••••',
                  icon: Icons.lock_outline,
                  obscureText: obscurePassword,
                  action: TextInputAction.done,
                  onSubmitted: (_) => onSubmit(),
                  suffix: IconButton(
                    tooltip: obscurePassword ? 'Hiện mật khẩu' : 'Ẩn mật khẩu',
                    onPressed: onTogglePassword,
                    icon: Icon(
                      obscurePassword
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      size: 20,
                      color: AppColors.outline,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                if (!online)
                  _LoginOptions(
                    rememberShift: rememberShift,
                    onRememberChanged: onRememberChanged,
                    onForgotPassword: onForgotPassword,
                  ),
                const SizedBox(height: 10),
                _SubmitButton(isLoading: isLoading, onPressed: onSubmit),
                if (showDemoCredentials) ...[
                  const SizedBox(height: 8),
                  const Text(
                    'Thu ngân: ${DemoCredentials.account} · Phục vụ: NV2048 · MK: ${DemoCredentials.password}',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.outline,
                      fontFamily: 'SpaceGrotesk',
                      fontSize: 11,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          const _CashierCapabilities(),
        ],
      ),
    );
  }
}

class _BranchMenu extends StatelessWidget {
  const _BranchMenu({required this.branches, required this.onSelected});

  final List<String> branches;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      tooltip: 'Chọn chi nhánh',
      icon: const Icon(
        Icons.arrow_drop_down,
        size: 20,
        color: AppColors.outline,
      ),
      onSelected: onSelected,
      itemBuilder: (context) => branches
          .map(
            (branch) => PopupMenuItem(
              value: branch,
              child: Text(branch, style: const TextStyle(fontSize: 14)),
            ),
          )
          .toList(),
    );
  }
}

class _LoginOptions extends StatelessWidget {
  const _LoginOptions({
    required this.rememberShift,
    required this.onRememberChanged,
    required this.onForgotPassword,
  });

  final bool rememberShift;
  final ValueChanged<bool?> onRememberChanged;
  final VoidCallback onForgotPassword;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      runSpacing: 4,
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(4),
          onTap: () => onRememberChanged(!rememberShift),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 20,
                height: 20,
                child: Checkbox(
                  value: rememberShift,
                  onChanged: onRememberChanged,
                  activeColor: AppColors.primaryContainer,
                  checkColor: AppColors.onPrimary,
                  side: const BorderSide(color: AppColors.outline, width: 1.5),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(4),
                  ),
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
              const SizedBox(width: 8),
              const Flexible(
                child: Text(
                  'Ghi nhớ ca này',
                  style: TextStyle(
                    color: AppColors.onSurfaceVariant,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
        ),
        TextButton(
          onPressed: onForgotPassword,
          style: TextButton.styleFrom(
            foregroundColor: AppColors.secondary,
            padding: EdgeInsets.zero,
            minimumSize: const Size(0, 32),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          child: const Text(
            'Quên mật khẩu?',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}

class _SubmitButton extends StatelessWidget {
  const _SubmitButton({required this.isLoading, required this.onPressed});

  final bool isLoading;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: FilledButton(
        onPressed: isLoading ? null : onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.primaryContainer,
          disabledBackgroundColor: AppColors.primaryContainer.withValues(
            alpha: .8,
          ),
          foregroundColor: AppColors.onPrimary,
          disabledForegroundColor: AppColors.onPrimary,
          elevation: 3,
          shadowColor: const Color(0x40000000),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 180),
          child: isLoading
              ? const _ButtonContent(
                  key: ValueKey('loading'),
                  label: 'Đang xác thực...',
                  loading: true,
                )
              : const _ButtonContent(
                  key: ValueKey('idle'),
                  label: 'Đăng nhập ca làm việc',
                ),
        ),
      ),
    );
  }
}

class _ButtonContent extends StatelessWidget {
  const _ButtonContent({required this.label, this.loading = false, super.key});

  final String label;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (loading)
            const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.onPrimary,
              ),
            )
          else
            const Icon(Icons.login, size: 20),
          const SizedBox(width: 8),
          Text(
            label,
            style: const TextStyle(
              fontSize: 15,
              height: 20 / 15,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _CashierCapabilities extends StatelessWidget {
  const _CashierCapabilities();

  @override
  Widget build(BuildContext context) {
    return const Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Icons.coffee_outlined, size: 16, color: AppColors.secondary),
        SizedBox(width: 6),
        Flexible(
          child: Text(
            'Phục vụ bàn • Order • Phục vụ món • Thu ngân',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.onSurfaceVariant,
              fontSize: 12,
              height: 16 / 12,
            ),
          ),
        ),
      ],
    );
  }
}
