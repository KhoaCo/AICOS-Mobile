import 'package:flutter/material.dart';

import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'screens/notifications_screen.dart';
import 'screens/orders_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/table_screen.dart';
import 'theme/app_theme.dart';

void main() => runApp(const AicosApp());

class AicosApp extends StatelessWidget {
  const AicosApp({this.initialRoute = '/login', super.key});

  final String initialRoute;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'AICOS Staff',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      initialRoute: initialRoute,
      routes: {
        '/home': (_) => const HomeScreen(),
        '/tables': (_) => const TableScreen(),
        '/orders': (_) => const OrdersScreen(),
        '/notifications': (_) => const NotificationsScreen(),
        '/profile': (_) => const ProfileScreen(),
        '/login': (_) => const LoginScreen(),
      },
    );
  }
}
