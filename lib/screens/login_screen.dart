import 'package:flutter/material.dart';

import '../config/main_backend_config.dart';
import '../models/authentication_models.dart';
import '../models/demo_credentials.dart';
import '../models/main_branch.dart';
import '../navigation/app_router.dart';
import '../repositories/authentication_repository.dart';
import '../repositories/customer_repository.dart';
import '../repositories/demo_customer_repository.dart';
import '../widgets/login/login_customer_entry.dart';
import '../repositories/demo_session_repository.dart';
import '../repositories/main_identity_repository.dart';
import '../services/app_dependencies.dart';
import '../theme/app_theme.dart';
import '../widgets/login/login_brand_header.dart';
import '../widgets/login/login_footer.dart';
import '../widgets/login/login_form_card.dart';
import '../widgets/login/login_branch_selector.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({this.authentication, this.mainIdentity, super.key});

  final AuthenticationRepository? authentication;
  final MainIdentityRepository? mainIdentity;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  static const _demoBranches = [
    'Hồ Con Rùa (Q.3)',
    'Nguyễn Huệ (Q.1)',
    'Phan Xích Long (Phú Nhuận)',
  ];

  final _formKey = GlobalKey<FormState>();
  late final AuthenticationRepository _authentication;
  late final TextEditingController _branchController;
  late final TextEditingController _accountController;
  final _passwordController = TextEditingController();

  bool _obscurePassword = true;
  bool _rememberShift = true;
  bool _isLoading = false;
  bool _showError = false;
  String? _errorMessage;
  List<MainBranch> _onlineBranches = [];
  String? _selectedBranchId;
  String? _branchError;
  bool _branchesLoading = false;

  bool get _online => widget.mainIdentity != null || MainBackendConfig.enabled;
  MainIdentityRepository get _identity =>
      widget.mainIdentity ?? AppDependencies.mainIdentity;

  List<String> get _branches => _demoBranches;

  @override
  void initState() {
    super.initState();
    _authentication = widget.authentication ?? AppDependencies.authentication;
    _branchController = TextEditingController(text: _branches.first);
    _accountController = TextEditingController(
      text: _online ? '' : DemoCredentials.account,
    );
    if (_online) _loadBranches();
  }

  Future<void> _loadBranches() async {
    setState(() {
      _branchesLoading = true;
      _branchError = null;
    });
    try {
      final branches = await _identity.branches(MainBackendConfig.tenantCode);
      if (!mounted) return;
      setState(() {
        _onlineBranches = branches;
        if (!branches.any((branch) => branch.id == _selectedBranchId)) {
          _selectedBranchId = null;
        }
        if (branches.isEmpty) {
          _branchError = 'Chưa có chi nhánh đang hoạt động.';
        }
      });
    } on AuthenticationException catch (error) {
      if (mounted) setState(() => _branchError = error.message);
    } catch (_) {
      if (mounted) {
        setState(() => _branchError = 'Không tải được danh sách chi nhánh.');
      }
    } finally {
      if (mounted) setState(() => _branchesLoading = false);
    }
  }

  @override
  void dispose() {
    _branchController.dispose();
    _accountController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  /// A customer account typed in the staff form goes to the customer side (one app, the account decides the role).
  /// With the Backend this becomes the role in the login answer; the demo recognises the demo customer email.
  bool get _looksLikeCustomer =>
      _accountController.text.trim().toLowerCase() ==
      DemoCustomerRepository.demoEmail;

  Future<void> _signInCustomer(String login, String password) async {
    setState(() {
      _isLoading = true;
      _showError = false;
    });
    try {
      await AppDependencies.customerSession.signIn(login, password);
      _passwordController.clear();
      if (!mounted) return;
      Navigator.pushReplacementNamed(context, AppRoutes.customer);
    } on CustomerException catch (error) {
      _showLoginError(error.message);
    }
  }

  void _enterAsGuest() {
    AppDependencies.customerSession.enterAsGuest();
    Navigator.pushNamed(context, AppRoutes.guest);
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate() || _isLoading) return;
    if (_looksLikeCustomer) {
      await _signInCustomer(_accountController.text, _passwordController.text);
      return;
    }
    if (_online && (_branchesLoading || _branchError != null)) return;

    setState(() {
      _isLoading = true;
      _showError = false;
    });
    try {
      if (_online) {
        await _identity.login(
          _accountController.text,
          _passwordController.text,
          branchId: _selectedBranchId,
        );
        _passwordController.clear();
        if (!mounted) return;
        DemoSessionRepository.instance.clear();
        Navigator.pushReplacementNamed(context, '/home');
        return;
      }
      var result = await _authentication.login(
        account: _accountController.text,
        password: _passwordController.text,
      );
      if (result is BranchSelectionRequired) {
        final branch = await _selectBranch(result.branches);
        if (branch == null) {
          if (mounted) setState(() => _isLoading = false);
          return;
        }
        result = await _authentication.login(
          account: _accountController.text,
          password: _passwordController.text,
          branchId: branch.id,
        );
      }

      if (result is! AuthenticatedStaff) {
        throw const AuthenticationException('Máy chủ chưa hoàn tất đăng nhập.');
      }
      if (!mounted) return;
      final session = result.session.copyWith(
        branchName: 'AICOS Coffee · ${_branchController.text}',
      );
      DemoSessionRepository.instance.start(session);
      Navigator.pushReplacementNamed(context, '/home');
    } on AuthenticationException catch (error) {
      _showLoginError(error.message);
    } on FormatException {
      _showLoginError('Cần cấu hình URL gốc của API Gateway.');
    } catch (_) {
      _showLoginError();
    }
  }

  void _showLoginError([String? message]) {
    if (!mounted) return;
    setState(() {
      _isLoading = false;
      _showError = true;
      _errorMessage = message;
    });
  }

  Future<StaffBranch?> _selectBranch(List<StaffBranch> branches) =>
      showDialog<StaffBranch>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Chọn chi nhánh làm việc'),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: branches
                  .map(
                    (branch) => ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.storefront_outlined),
                      title: Text(branch.name),
                      subtitle: Text(branch.code),
                      onTap: () => Navigator.pop(dialogContext, branch),
                    ),
                  )
                  .toList(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Hủy'),
            ),
          ],
        ),
      );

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
                minHeight: constraints.hasBoundedHeight
                    ? (constraints.maxHeight - 40).clamp(0.0, double.maxFinite)
                    : 0,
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
                    showDemoCredentials: !_online,
                    online: _online,
                    branchSelector: _online
                        ? LoginBranchSelector(
                            branches: _onlineBranches,
                            selectedId: _selectedBranchId,
                            loading: _branchesLoading,
                            enabled: !_isLoading,
                            error: _branchError,
                            onChanged: (id) =>
                                setState(() => _selectedBranchId = id),
                            onRetry: _loadBranches,
                          )
                        : null,
                    errorMessage: _errorMessage,
                    onTogglePassword: () =>
                        setState(() => _obscurePassword = !_obscurePassword),
                    onRememberChanged: (value) =>
                        setState(() => _rememberShift = value ?? false),
                    onDismissError: () => setState(() => _showError = false),
                    onForgotPassword: _showForgotPasswordDialog,
                    onSubmit: _submit,
                  ),
                  LoginCustomerEntry(
                    busy: _isLoading,
                    onGuest: _enterAsGuest,
                    onDemoMember: () => _signInCustomer(
                      DemoCustomerRepository.demoEmail,
                      DemoCustomerRepository.demoPassword,
                    ),
                    onRegister: () => Navigator.pushNamed(
                      context,
                      AppRoutes.customerRegister,
                    ),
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
