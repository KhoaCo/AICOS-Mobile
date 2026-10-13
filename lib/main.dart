import 'package:flutter/material.dart';

import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'screens/table_screen.dart';
import 'theme/app_theme.dart';

void main() => runApp(const AicosApp());

class AicosApp extends StatelessWidget {
  const AicosApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'AICOS Staff',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      initialRoute: '/home',
      routes: {
        '/home': (_) => const HomeScreen(),
        '/tables': (_) => const TableScreen(),
        '/login': (_) => const LoginScreen(),
      },
    );
  }
}
