import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'desktop_auth.dart';
import 'desktop_session.dart';
import 'desktop_workbench.dart';
import 'realtime/realtime_link.dart';
import 'receipts/desktop_receipt_printer.dart';
import 'recovery_journal.dart';
import 'screens/desktop_change_password_screen.dart';
import 'screens/desktop_login_screen.dart';
import 'screens/desktop_shell.dart';

/// Root of the Windows app. Signed out shows the sign-in; signed in shows the shell. There are no named routes to guard: the screen is a
/// function of the session, so an expired token or a sign-out can never leave a workspace on screen.
class DesktopApp extends StatefulWidget {
  const DesktopApp({
    required this.session,
    this.workbenchFor,
    this.journal,
    this.realtime,
    this.receiptPrinter = const UnavailableReceiptPrinter(),
    super.key,
  });

  final DesktopSession session;

  /// The recovery journal of this machine (a file on Windows). Without one, a run keeps pending commands in memory only.
  final RecoveryJournal? journal;

  /// Live updates and the safety poll for a Main session. Without it the workspaces refresh only when the user asks.
  final RealtimeSetup? realtime;

  /// The receipt printing adapter. The default prints nothing and says so.
  final DesktopReceiptPrinter receiptPrinter;

  /// Test hook: builds the state of a signed-in user (default: Demo or Main from the gateway).
  final DesktopWorkbench Function(DesktopUser user)? workbenchFor;

  @override
  State<DesktopApp> createState() => _DesktopAppState();
}

class _DesktopAppState extends State<DesktopApp> {
  DesktopWorkbench? _workbench;
  DesktopUser? _owner;
  late final RecoveryJournal _journal =
      widget.journal ?? RecoveryJournal(MemoryJournalStore());

  DesktopSession get _session => widget.session;

  @override
  void initState() {
    super.initState();
    _apply();
    _session.addListener(_sync);
  }

  @override
  void dispose() {
    _session.removeListener(_sync);
    _workbench?.dispose();
    super.dispose();
  }

  /// The workbench follows the signed-in user: created at sign-in, thrown away at sign-out, so nobody sees the previous user's cart.
  void _sync() {
    if (_apply() && mounted) setState(() {});
  }

  bool _apply() {
    final user = _session.user;
    if (identical(user, _owner)) return false;
    _workbench?.dispose();
    _workbench = null;
    _owner = user;
    if (user != null) {
      _workbench =
          widget.workbenchFor?.call(user) ??
          switch (_session.gateway) {
            final MainDesktopAuth main => DesktopWorkbench.main(
              user,
              main.operations,
              journal: _journal,
              realtime: widget.realtime,
              receiptPrinter: widget.receiptPrinter,
              onExpired: _session.expire,
            ),
            _ when _session.gateway.isDemo => DesktopWorkbench.demo(user),
            _ => DesktopWorkbench.unconnected(),
          };
    }
    return true;
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'AICOS Quầy',
    debugShowCheckedModeBanner: false,
    theme: AppTheme.light.copyWith(
      // Default chips draw a black outline; the desktop chips use the same soft outline as the cards around them.
      chipTheme: const ChipThemeData(
        side: BorderSide(color: AppColors.outlineVariant),
        backgroundColor: AppColors.surfaceContainerLowest,
        selectedColor: AppColors.secondaryContainer,
      ),
    ),
    home: _home(),
  );

  Widget _home() {
    final user = _session.user;
    if (_workbench == null || user == null) {
      return DesktopLoginScreen(session: _session);
    }
    // Staff created by Brand Admin must change the temp password before cash ops.
    // Dashboard reads still work; this gate keeps the rule visible on first entry.
    if (user.mustChangePassword && _session.gateway is MainDesktopAuth) {
      return DesktopChangePasswordScreen(
        session: _session,
        auth: _session.gateway as MainDesktopAuth,
      );
    }
    return DesktopShell(session: _session, workbench: _workbench!);
  }
}
