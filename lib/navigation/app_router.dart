import 'package:flutter/material.dart';

import '../config/main_backend_config.dart';
import '../screens/customer/customer_forgot_password_screen.dart';
import '../screens/customer/customer_register_screen.dart';
import '../screens/customer/customer_shell_screen.dart';
import '../screens/customer/guest_entry_screen.dart';
import '../screens/main_staff_screen.dart';
import '../screens/main_barista_screen.dart';
import '../screens/main_backend_account_screen.dart';
import '../repositories/demo_session_repository.dart';
import '../services/app_dependencies.dart';
import '../screens/home_screen.dart';
import '../screens/login_screen.dart';
import '../screens/notifications_screen.dart';
import '../screens/orders_screen.dart';
import '../screens/profile_screen.dart';
import '../screens/table_screen.dart';
import '../theme/app_theme.dart';

abstract final class AppRoutes {
  static const login = '/login';
  static const home = '/home';
  static const tables = '/tables';
  static const orders = '/orders';
  static const notifications = '/notifications';
  static const profile = '/profile';

  static const protected = {home, tables, orders, notifications, profile};

  /// Customer side: members land on [customer]; guests on [guest] (table QR or browsing the menu).
  static const customer = '/customer';
  static const guest = '/guest';
  static const customerRegister = '/customer/register';
  static const customerForgotPassword = '/customer/forgot-password';
}

abstract final class AppRouter {
  static Route<void> onGenerateRoute(RouteSettings settings) {
    final requestedRoute = settings.name ?? AppRoutes.login;
    final route = _guardedRoute(requestedRoute);
    return MaterialPageRoute<void>(
      settings: RouteSettings(name: route),
      builder: (_) => _screenFor(route, requestedRoute),
    );
  }

  static String _guardedRoute(String route) {
    if (route == AppRoutes.customer &&
        !AppDependencies.customerSession.isMember) {
      return AppRoutes.login;
    }
    if (MainBackendConfig.enabled && AppRoutes.protected.contains(route)) {
      return AppDependencies.mainIdentity.user == null
          ? AppRoutes.login
          : route;
    }
    if (AppRoutes.protected.contains(route) &&
        !DemoSessionRepository.instance.hasActiveSession) {
      return AppRoutes.login;
    }
    return route;
  }

  static Widget _screenFor(String route, String requestedRoute) {
    switch (route) {
      case AppRoutes.customer:
        return CustomerShellScreen(session: AppDependencies.customerSession);
      case AppRoutes.guest:
        return GuestEntryScreen(session: AppDependencies.customerSession);
      case AppRoutes.customerRegister:
        return CustomerRegisterScreen(session: AppDependencies.customerSession);
      case AppRoutes.customerForgotPassword:
        return CustomerForgotPasswordScreen(
          repository: AppDependencies.customers,
        );
    }
    if (MainBackendConfig.enabled && AppRoutes.protected.contains(route)) {
      final identity = AppDependencies.mainIdentity.user;
      if (identity?.hasRole('Barista') == true &&
          !identity!.canOperateCounter) {
        if (route == AppRoutes.profile) {
          return MainBackendAccountScreen(
            identity: AppDependencies.mainIdentity,
          );
        }
        return MainBaristaScreen(
          operations: AppDependencies.mainStaff.repository,
          initialIndex: switch (route) {
            AppRoutes.tables => 2,
            AppRoutes.orders || AppRoutes.notifications => 1,
            _ => 0,
          },
        );
      }
      return MainStaffScreen(
        controller: AppDependencies.mainStaff,
        initialIndex: switch (route) {
          AppRoutes.tables => 1,
          AppRoutes.orders => 2,
          AppRoutes.notifications => 3,
          AppRoutes.profile => 4,
          _ => 0,
        },
      );
    }
    return switch (route) {
      AppRoutes.login => const LoginScreen(),
      AppRoutes.home => HomeScreen(operations: AppDependencies.staffOperations),
      AppRoutes.tables => const TableScreen(),
      AppRoutes.orders => const OrdersScreen(),
      AppRoutes.notifications => const NotificationsScreen(),
      AppRoutes.profile => const ProfileScreen(),
      _ => _UnknownRouteScreen(routeName: requestedRoute),
    };
  }
}

class _UnknownRouteScreen extends StatelessWidget {
  const _UnknownRouteScreen({required this.routeName});

  final String routeName;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.route_outlined,
                  size: 44,
                  color: AppColors.outline,
                ),
                const SizedBox(height: 10),
                const Text(
                  'Không tìm thấy màn hình',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  'Route “$routeName” không tồn tại trong AICOS Staff.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.onSurfaceVariant,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: () => Navigator.pushNamedAndRemoveUntil(
                    context,
                    DemoSessionRepository.instance.hasActiveSession
                        ? AppRoutes.home
                        : AppRoutes.login,
                    (_) => false,
                  ),
                  child: const Text('Quay lại'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
