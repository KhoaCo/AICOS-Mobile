import 'package:aicos_mobile/widgets/login/login_form_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// Regression: pressing "login" repeatedly hid and re-showed the same error
// within the 300ms animation. The old AnimatedSwitcher then held two children
// with key 'error' and threw "Duplicate keys found" (device log, 24/11/2026).
void main() {
  testWidgets('login error can toggle quickly without duplicate keys', (
    tester,
  ) async {
    final showError = ValueNotifier<bool>(false);
    final formKey = GlobalKey<FormState>();
    final branch = TextEditingController();
    final account = TextEditingController();
    final password = TextEditingController();
    addTearDown(() {
      showError.dispose();
      branch.dispose();
      account.dispose();
      password.dispose();
    });

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ValueListenableBuilder<bool>(
              valueListenable: showError,
              builder: (_, visible, _) => LoginFormCard(
                formKey: formKey,
                branchController: branch,
                accountController: account,
                passwordController: password,
                branches: const ['Test Branch'],
                obscurePassword: true,
                rememberShift: false,
                isLoading: false,
                showError: visible,
                showDemoCredentials: false,
                errorMessage: 'Tài khoản tạm khóa.',
                onTogglePassword: () {},
                onRememberChanged: (_) {},
                onDismissError: () => showError.value = false,
                onForgotPassword: () {},
                onSubmit: () {},
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.text('Đăng nhập không thành công'), findsNothing);

    for (var attempt = 0; attempt < 4; attempt++) {
      showError.value = true;
      await tester.pump(const Duration(milliseconds: 40));
      expect(find.text('Đăng nhập không thành công'), findsOneWidget);
      showError.value = false;
      await tester.pump(const Duration(milliseconds: 40));
      expect(find.text('Đăng nhập không thành công'), findsNothing);
    }

    showError.value = true;
    await tester.pumpAndSettle();
    expect(find.text('Đăng nhập không thành công'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
