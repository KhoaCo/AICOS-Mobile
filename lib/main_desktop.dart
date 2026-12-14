import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/widgets.dart';

import 'config/main_backend_config.dart';
import 'desktop/desktop_app.dart';
import 'desktop/desktop_auth.dart';
import 'desktop/desktop_session.dart';
import 'desktop/realtime/realtime_link.dart';
import 'desktop/recovery_journal.dart';
import 'firebase_options.dart';
import 'services/app_dependencies.dart';

/// Windows entry point: one app, two workspaces (Cashier/POS and Barista/KDS).
///
///   flutter run -d windows -t lib/main_desktop.dart --dart-define=AICOS_MAIN_API=false      (Demo)
///   flutter run -d windows -t lib/main_desktop.dart --dart-define=AICOS_MAIN_BASE_URL=...   (Main API through the gateway)
///
/// Nothing here opens the camera or a printer: the Guest scanner and the Android receipt printer are not used. The only file it writes
/// is the recovery journal (commands without an answer) in the user's own profile.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  final DesktopAuthGateway gateway = MainBackendConfig.enabled
      ? MainDesktopAuth(AppDependencies.mainIdentity)
      : const DemoDesktopAuth();
  // Commands without an answer from a previous run are read now (and only read): the cashier settles them on the Cashier screen.
  final store = FileJournalStore.standard();
  final journal = RecoveryJournal(store ?? MemoryJournalStore());
  await journal.load();
  runApp(
    DesktopApp(
      session: DesktopSession(gateway),
      journal: journal,
      // Live updates through the gateway (and a polling fallback) for a server session.
      realtime: MainBackendConfig.enabled
          ? RealtimeSetup.signalR(AppDependencies.mainIdentity)
          : null,
    ),
  );
}
