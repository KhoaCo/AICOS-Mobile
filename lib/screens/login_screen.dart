import 'package:flutter/material.dart';

import '../models/demo_credentials.dart';
import '../repositories/demo_session_repository.dart';
import '../theme/app_theme.dart';
import '../widgets/login/login_brand_header.dart';
import '../widgets/login/login_footer.dart';
import '../widgets/login/login_form_card.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  static const _branches = [
    'Hồ Con Rùa (Q.3)',
    'Nguyễn Huệ (Q.1)',
    'Phan Xích Long (Phú Nhuận)',
  ];

  final _formKey = GlobalKey<FormState>();
  final _branchController = TextEditingController(text: _branches.first);
  final _accountController = TextEditingController(
    text: DemoCredentials.account,
  );
  final _passwordController = TextEditingController();

  bool _obscurePassword = true;
  bool _rememberShift = true;
  bool _isLoading = false;
  bool _showError = false;

  @override
  void dispose() {
    _branchController.dispose();
    _accountController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate() || _isLoading) return;

    setState(() {
      _isLoading = true;
      _showError = false;
    });
    await Future<void>.delayed(const Duration(milliseconds: 600));
    if (!mounted) return;

    final account = DemoCredentials.authenticate(
      account: _accountController.text,
      password: _passwordController.text,
    );
    if (account != null) {
      DemoSessionRepository.instance.start(
        account.toSession(
          branchName: 'AICOS Coffee · ${_branchController.text}',
        ),
      );
      Navigator.pushReplacementNamed(context, '/home');
      return;
    }

    setState(() {
      _isLoading = false;
      _showError = true;
    });
  }

  void _showForgotPasswordDialog() {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text(
          'Quên mật khẩu?',
          style: TextStyle(
            color: AppColors.primary,
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
        content: const Text(
          'Vui lòng liên hệ Trưởng ca (Shift Leader) hoặc Quản trị chi nhánh để cấp lại mã PIN ca làm việc!',
          style: TextStyle(
            color: AppColors.onSurfaceVariant,
            fontSize: 14,
            height: 20 / 14,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Đã hiểu'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: true,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: constraints.maxHeight - 40,
              ),
              child: Column(
                children: [
                  const LoginBrandHeader(),
                  LoginFormCard(
                    formKey: _formKey,
                    branchController: _branchController,
                    accountController: _accountController,
                    passwordController: _passwordController,
                    branches: _branches,
                    obscurePassword: _obscurePassword,
                    rememberShift: _rememberShift,
                    isLoading: _isLoading,
                    showError: _showError,
                    onTogglePassword: () =>
                        setState(() => _obscurePassword = !_obscurePassword),
                    onRememberChanged: (value) =>
                        setState(() => _rememberShift = value ?? false),
                    onDismissError: () => setState(() => _showError = false),
                    onForgotPassword: _showForgotPasswordDialog,
                    onSubmit: _submit,
                  ),
                  const LoginFooter(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
