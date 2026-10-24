import 'package:flutter/material.dart';

import 'config/app_config.dart';
import 'navigation/app_router.dart';
import 'repositories/authentication_repository.dart';
import 'repositories/demo_session_repository.dart';
import 'services/app_dependencies.dart';
import 'theme/app_theme.dart';
import 'widgets/auth/session_bootstrap_view.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const AicosApp());
}

class AicosApp extends StatefulWidget {
  const AicosApp({
    this.initialRoute = AppRoutes.login,
    this.apiMode,
    this.authentication,
    super.key,
  });

  final String initialRoute;
  final bool? apiMode;
  final AuthenticationRepository? authentication;

  @override
  State<AicosApp> createState() => _AicosAppState();
}

class _AicosAppState extends State<AicosApp> {
  Future<void>? _restoreFuture;

  bool get _apiMode => widget.apiMode ?? AppConfig.apiMode;

  AuthenticationRepository get _authentication =>
      widget.authentication ?? AppDependencies.authentication;

  @override
  void initState() {
    super.initState();
    if (_apiMode) _restoreFuture = _restoreSession();
  }

  @override
  Widget build(BuildContext context) {
    if (_apiMode) {
      return FutureBuilder<void>(
        future: _restoreFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return _bootstrapApp(const SessionBootstrapView.loading());
          }
          if (snapshot.hasError) {
            return _bootstrapApp(
              SessionBootstrapView.error(onRetry: _retryRestore),
            );
          }
          return _application(
            DemoSessionRepository.instance.hasActiveSession
                ? AppRoutes.home
                : AppRoutes.login,
          );
        },
      );
    }

    return _application(widget.initialRoute);
  }

  Future<void> _restoreSession() async {
    final session = await _authentication.restoreSession();
    if (session == null) {
      DemoSessionRepository.instance.clear();
      return;
    }
    DemoSessionRepository.instance.start(session);
  }

  void _retryRestore() {
    setState(() => _restoreFuture = _restoreSession());
  }

  Widget _bootstrapApp(Widget home) => MaterialApp(
    key: const ValueKey('session-bootstrap-app'),
    title: 'AICOS Staff',
    debugShowCheckedModeBanner: false,
    theme: AppTheme.light,
    home: home,
  );

  Widget _application(String initialRoute) {
    return MaterialApp(
      key: ValueKey('aicos-application-$initialRoute'),
      title: 'AICOS Staff',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      initialRoute: initialRoute,
      onGenerateRoute: AppRouter.onGenerateRoute,
    );
  }
}
