import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/authentication_models.dart';
import '../models/work_schedule.dart';
import '../repositories/main_workforce_repository.dart';
import '../services/main_backend_client.dart';

/// The three tabs of the Đăng ký ca page. "register" signs the employee up for shifts, which the manager approves or rejects.
enum ScheduleTab {
  register('Đăng ký ca'),
  mine('Lịch làm của tôi'),
  swap('Đổi ca / Xin nghỉ');

  const ScheduleTab(this.label);
  final String label;
}

/// The first day (Monday) of the week that holds [day].
DateTime scheduleWeekStart(DateTime day) {
  final d = DateTime(day.year, day.month, day.day);
  return d.subtract(Duration(days: d.weekday - 1));
}

/// Lịch làm: the shifts the manager gave the signed-in employee in one week, the replacement shifts of the branch, and what the employee
/// can do about them (confirm, hand back, ask a colleague, sign up). Everything comes from the Backend's workforce service; nothing is
/// kept on this machine, so a failed action is simply read again.
class DesktopScheduleController extends ChangeNotifier {
  DesktopScheduleController({
    required this.repository,
    this.onExpired,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now {
    weekStart = scheduleWeekStart(_now());
  }

  final MainWorkforceRepository repository;
  final VoidCallback? onExpired;
  final DateTime Function() _now;

  ScheduleTab tab = ScheduleTab.mine;
  late DateTime weekStart;
  DateTime get weekEnd => weekStart.add(const Duration(days: 6));
  DateTime get today {
    final n = _now();
    return DateTime(n.year, n.month, n.day);
  }

  /// ISO week number of [weekStart].
  int get weekNumber {
    final thursday = weekStart.add(const Duration(days: 3));
    final jan1 = DateTime(thursday.year, 1, 1);
    return ((thursday.difference(jan1).inDays) ~/ 7) + 1;
  }

  List<WorkShiftTemplate> templates = const [];
  List<ShiftAssignment> assignments = const [];
  List<ReplacementShift> replacements = const [];
  bool loading = false;
  bool loaded = false;
  String? error;

  /// An action is being sent; every action button waits for it.
  bool busy = false;

  /// The result of the last action, shown on the page.
  String? notice;
  bool noticeIsError = false;

  /// The assignment the right-hand panel shows.
  String? selectedId;
  int _generation = 0;
  bool _disposed = false;

  ShiftAssignment? get selected {
    for (final a in assignments) {
      if (a.id == selectedId) return a;
    }
    return null;
  }

  /// The page's clock (the real one, or the one a test gives).
  DateTime get now => _now();

  /// The employee's next shift of the loaded week that counts and has not ended: the earliest start first, so today's shift comes before
  /// tomorrow's. Null when the week has none left.
  ShiftAssignment? get upcoming {
    final n = _now();
    DateTime starts(ShiftAssignment a) =>
        a.date.add(Duration(minutes: a.start));
    DateTime ends(ShiftAssignment a) => a.date.add(
      Duration(minutes: a.end <= a.start ? a.end + 24 * 60 : a.end),
    );
    ShiftAssignment? next;
    for (final a in assignments) {
      if (!a.counts || a.isAbsent || !ends(a).isAfter(n)) continue;
      if (next == null || starts(a).isBefore(starts(next))) next = a;
    }
    return next;
  }

  /// The shifts that count for the employee this week (not declined, not replaced).
  List<ShiftAssignment> get counting => [
    for (final a in assignments)
      if (a.counts) a,
  ];
  double get weekHours => counting.fold(0.0, (sum, a) => sum + a.hours);

  /// Waiting for the employee's answer.
  List<ShiftAssignment> get toConfirm => [
    for (final a in assignments)
      if (a.canConfirm) a,
  ];

  List<ShiftAssignment> on(DateTime day) => [
    for (final a in assignments)
      if (a.date == day) a,
  ];

  /// The replacement shifts the employee's own shifts opened.
  Set<String> get _myAssignmentIds => {for (final a in assignments) a.id};
  List<ReplacementShift> get requestedByMe => [
    for (final r in replacements)
      if (r.originalAssignmentId != null &&
          _myAssignmentIds.contains(r.originalAssignmentId))
        r,
  ];

  /// Open shifts a colleague can sign up for (not the employee's own request).
  List<ReplacementShift> get forColleagues {
    final mine = requestedByMe.map((r) => r.id).toSet();
    return [
      for (final r in replacements)
        if (r.open && !mine.contains(r.id)) r,
    ];
  }

  void setTab(ScheduleTab next) {
    if (tab == next) return;
    tab = next;
    _notify();
  }

  void select(String? id) {
    selectedId = selectedId == id ? null : id;
    _notify();
  }

  void clearNotice() {
    if (notice == null) return;
    notice = null;
    _notify();
  }

  Future<void> previousWeek() =>
      _goTo(weekStart.subtract(const Duration(days: 7)));
  Future<void> nextWeek() => _goTo(weekStart.add(const Duration(days: 7)));
  Future<void> thisWeek() => _goTo(scheduleWeekStart(_now()));

  Future<void> _goTo(DateTime monday) {
    weekStart = DateTime(monday.year, monday.month, monday.day);
    selectedId = null;
    return load();
  }

  Future<void> load({bool quiet = false}) async {
    if (_disposed) return;
    final generation = ++_generation;
    if (!quiet) {
      loading = true;
      error = null;
      _notify();
    }
    try {
      final from = weekStart, to = weekEnd;
      final shifts = await repository.workShifts();
      final mine = await repository.mine(from, to);
      final others = await repository.replacements(from, to);
      if (_disposed || generation != _generation) return;
      templates = shifts;
      assignments = mine;
      replacements = others;
      loaded = true;
      error = null;
      if (selectedId != null && selected == null) selectedId = null;
    } catch (e) {
      if (e is SessionExpiredException) onExpired?.call();
      if (!quiet && !_disposed && generation == _generation) {
        error = _failure(e);
      }
    } finally {
      if (!_disposed && generation == _generation) {
        loading = false;
        _notify();
      }
    }
  }

  String _failure(Object e) {
    if (e is SessionExpiredException) return 'Phiên đăng nhập đã hết hạn.';
    if (e is MainBackendException) {
      if (e.statusCode == 404) {
        return 'Tài khoản này chưa có hồ sơ nhân viên nên chưa có lịch làm. Nhờ quản lý thêm hồ sơ.';
      }
      if (e.statusCode == 503) {
        return 'Backend chưa bật lịch làm. Thử lại sau.';
      }
      if (e.statusCode == 403) return 'Tài khoản không đủ quyền xem lịch làm.';
      return e.message;
    }
    if (e is AuthenticationException) return e.message;
    if (e is FormatException) return e.message;
    return 'Chưa tải được lịch làm. Kiểm tra kết nối và thử lại.';
  }

  Future<bool> confirm(ShiftAssignment a) => _act(
    () => repository.confirm(a.id),
    'Đã xác nhận ca ${a.shiftName} ngày ${_dm(a.date)}.',
  );

  /// The employee cannot work the shift; the manager sees it as declined.
  Future<bool> decline(ShiftAssignment a, String reason) => _act(
    () => repository.decline(a.id, reason),
    'Đã báo không làm được ca ${a.shiftName} ngày ${_dm(a.date)}. Quản lý sẽ tìm người thay.',
  );

  /// The employee asks colleagues to take the shift; they stay on it until the manager approves somebody.
  Future<bool> askForReplacement(ShiftAssignment a, String reason) => _act(
    () => repository.askForReplacement(a.id, reason),
    'Đã nhờ đồng nghiệp nhận ca ${a.shiftName} ngày ${_dm(a.date)}. Bạn vẫn làm ca này đến khi quản lý duyệt người thay.',
  );

  /// The employee's own sign-up for [t] on [day] that still counts: waiting for the manager, or already scheduled.
  ShiftAssignment? signUpFor(WorkShiftTemplate t, DateTime day) {
    for (final a in assignments) {
      if (a.workShiftId == t.id &&
          a.date == day &&
          (a.status == 'Requested' || a.counts)) {
        return a;
      }
    }
    return null;
  }

  /// The manager turned the employee's sign-up for [t] on [day] down (shown so the employee knows why nothing is scheduled).
  bool wasRejected(WorkShiftTemplate t, DateTime day) {
    if (signUpFor(t, day) != null) return false;
    for (final a in assignments) {
      if (a.workShiftId == t.id && a.date == day && a.status == 'Rejected') {
        return true;
      }
    }
    return false;
  }

  /// A shift can be signed up for until it is over: a day before today, or today after the shift ended, is closed.
  bool canSignUp(WorkShiftTemplate t, DateTime day) {
    if (!t.isActive || signUpFor(t, day) != null) return false;
    if (day.isBefore(today)) return false;
    if (day == today) {
      final n = _now();
      return n.hour * 60 + n.minute < (t.end <= t.start ? 24 * 60 : t.end);
    }
    return true;
  }

  /// Signs the employee up for a shift; the manager approves or rejects it.
  Future<bool> signUp(WorkShiftTemplate t, DateTime day) => _act(
    () => repository.registerShift(t.id, day),
    'Đã đăng ký ca ${t.name} ngày ${_dm(day)}. Đang chờ quản lý duyệt.',
  );

  /// Takes back a sign-up the manager has not decided yet.
  Future<bool> withdrawSignUp(ShiftAssignment a) => _act(
    () => repository.withdrawRegistration(a.id),
    'Đã rút đăng ký ca ${a.shiftName} ngày ${_dm(a.date)}.',
  );

  Future<bool> register(ReplacementShift r, String note) => _act(
    () => repository.register(r.id, note),
    'Đã đăng ký nhận ca ${r.shiftName} ngày ${_dm(r.date)}. Quản lý sẽ chọn người nhận.',
  );

  Future<bool> withdraw(ReplacementShift r) => _act(
    () => repository.withdraw(r.id),
    'Đã rút đăng ký ca ${r.shiftName} ngày ${_dm(r.date)}.',
  );

  Future<bool> retract(ReplacementShift r) => _act(
    () => repository.retract(r.id),
    'Đã rút yêu cầu nhờ người thay ca ${r.shiftName} ngày ${_dm(r.date)}.',
  );

  String _dm(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';

  Future<bool> _act(Future<void> Function() send, String done) async {
    if (busy || _disposed) return false;
    busy = true;
    notice = null;
    _notify();
    var ok = false;
    try {
      await send();
      ok = true;
      notice = done;
      noticeIsError = false;
    } on SessionExpiredException {
      onExpired?.call();
      notice = 'Phiên đăng nhập đã hết hạn.';
      noticeIsError = true;
    } on MainBackendException catch (e) {
      notice = e.message;
      noticeIsError = true;
    } catch (_) {
      notice =
          'Chưa gửi được. Kiểm tra kết nối rồi đọc lại lịch để biết kết quả.';
      noticeIsError = true;
    }
    busy = false;
    _notify();
    // Whatever happened, the Backend's own answer is read again.
    await load(quiet: true);
    return ok;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
