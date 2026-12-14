import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'firebase_options.dart';
import 'navigation/app_router.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.windows)) {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  }
  // Customers open the app straight into the guest area (menu, QR scan); signing in or signing up is offered on the Cá nhân tab.
  runApp(const AicosApp(initialRoute: AppRoutes.guest));
}

class AicosApp extends StatelessWidget {
  const AicosApp({this.initialRoute = AppRoutes.login, super.key});

  final String initialRoute;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'AICOS',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      initialRoute: initialRoute,
      // Flutter would otherwise also push a bare "/" route below "/login", which does not exist: Back from Home then ended on a
      // "Không tìm thấy màn hình" page. Only the requested route is created, so Back at the root leaves the app.
      onGenerateInitialRoutes: (name) => [
        AppRouter.onGenerateRoute(RouteSettings(name: name)),
      ],
      onGenerateRoute: AppRouter.onGenerateRoute,
    );
  }
}
