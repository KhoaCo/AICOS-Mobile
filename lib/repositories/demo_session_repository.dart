import 'package:flutter/foundation.dart';

import '../models/staff_session.dart';

class DemoSessionRepository extends ChangeNotifier {
  DemoSessionRepository._();

  static final instance = DemoSessionRepository._();

  StaffSession? _session;

  StaffSession? get session => _session;

  bool get hasActiveSession => _session != null;

  bool can(StaffPermission permission) => _session?.can(permission) ?? false;

  void start(StaffSession session) {
    _session = session;
    notifyListeners();
  }

  void clear() {
    _session = null;
    notifyListeners();
  }
}
