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

/// How the signed-in employee is paid and scheduled. A full-timer has a fixed schedule the manager makes (the employee confirms or asks to
/// swap) and may still sign up for more shifts; a part-timer signs up for the shifts they can work. The manager approves every sign-up.
enum ScheduleContract {
  fullTime(
    'Toàn thời gian',
    'Quản lý xếp lịch cố định, bạn vẫn đăng ký thêm ca được',
  ),
  partTime('Bán thời gian', 'Tự đăng ký ca, chờ quản lý duyệt');

  const ScheduleContract(this.label, this.hint);
  final String label;
  final String hint;

  static ScheduleContract? parse(String? value) => switch (value) {
    'FullTime' => ScheduleContract.fullTime,
    'PartTime' => ScheduleContract.partTime,
    _ => null,
  };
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

  /// The kind of contract, once the Backend said it; null before that or when it did not.
  ScheduleContract? contract;

  /// The employee's role (Barista or Cashier), once the Backend said it.
  String? role;

  /// Who of the branch registered for or works each shift of the week (empty when the Backend could not say).
  List<TeamShift> team = const [];

  /// The day-off requests of a full-timer (empty for everybody else).
  List<LeaveRequestItem> leaves = const [];

  /// A full-timer asks the manager for a day off; a part-timer just does not sign up for the shifts they cannot work.
  bool get canAskLeave => contract == ScheduleContract.fullTime;

  /// Requests that still wait for the manager.
  List<LeaveRequestItem> get pendingLeaves => [
    for (final l in leaves)
      if (l.pending) l,
  ];

  /// The days from today on that can still be asked for: no request waits or is granted for them yet.
  List<DateTime> get leaveDays {
    final taken = {
      for (final l in leaves)
        if (l.holdsDay) l.date,
    };
    final first = today;
    return [
      for (var i = 0; i < 30; i++)
        if (!taken.contains(DateTime(first.year, first.month, first.day + i)))
          DateTime(first.year, first.month, first.day + i),
    ];
  }

  /// The tabs this employee sees: every employee, full-time or not, can sign up for shifts.
  List<ScheduleTab> get tabs => ScheduleTab.values;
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

  /// What the employee had the week before the one on screen; read with the week, so the sign-up slip can offer to repeat it.
  List<ShiftAssignment> lastWeek = const [];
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

  /// The employee's latest request for someone to take [a]: the open one if there is one, else the last the manager turned down.
  ReplacementShift? requestFor(ShiftAssignment a) {
    ReplacementShift? rejected;
    for (final r in replacements) {
      if (r.originalAssignmentId != a.id) continue;
      if (r.open) return r;
      if (r.rejected) rejected = r;
    }
    return rejected;
  }

  /// The shift of [r] is over by the clock of the page (a day before today, or today after it ended): nobody can take it any more.
  bool isOver(ReplacementShift r) {
    if (r.date.isBefore(today)) return true;
    if (r.date != today) return false;
    final n = _now();
    return n.hour * 60 + n.minute >= (r.end <= r.start ? 24 * 60 : r.end);
  }

  /// Why the employee cannot sign up to take [r], checked as the Backend will before it is sent; null when they can.
  String? cannotTake(ReplacementShift r) {
    if (isOver(r)) return 'Ca này đã qua giờ, không nhận được nữa.';
    final end = r.end <= r.start ? 24 * 60 : r.end;
    for (final a in assignments) {
      final aEnd = a.end <= a.start ? 24 * 60 : a.end;
      if (a.date == r.date &&
          (a.counts || a.status == 'Requested') &&
          a.start < end &&
          r.start < aEnd) {
        return 'Trùng giờ với ${a.shiftName} ${a.range} của bạn hôm đó.';
      }
    }
    return null;
  }

  /// Open shifts a colleague can sign up for (not the employee's own request, and not one already over).
  List<ReplacementShift> get forColleagues {
    final mine = requestedByMe.map((r) => r.id).toSet();
    return [
      for (final r in replacements)
        if (r.open && !mine.contains(r.id) && !isOver(r)) r,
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
      final before = await _lastWeekOrNone(from);
      final profile = await _profileOrNone();
      final kind = ScheduleContract.parse(profile?.contractType);
      final branch = await _teamOrNone(from, to);
      final asked = (kind ?? contract) == ScheduleContract.fullTime
          ? await _leavesOrNone()
          : const <LeaveRequestItem>[];
      if (_disposed || generation != _generation) return;
      contract = kind ?? contract;
      role = profile?.role ?? role;
      team = branch;
      leaves = asked;
      templates = shifts;
      assignments = mine;
      replacements = others;
      lastWeek = before;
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

  /// The kind of contract. A failure leaves it unknown instead of failing the page (the sign-up then stays as it was).
  Future<({String? contractType, String? role})?> _profileOrNone() async {
    try {
      return await repository.workProfile();
    } catch (e) {
      if (e is SessionExpiredException) onExpired?.call();
      return null;
    }
  }

  /// The branch calendar of the week. Only a help to spot a full shift, so a failure leaves it empty instead of failing the page.
  Future<List<TeamShift>> _teamOrNone(DateTime from, DateTime to) async {
    try {
      return await repository.team(from, to);
    } catch (e) {
      if (e is SessionExpiredException) onExpired?.call();
      return const [];
    }
  }

  /// The day-off requests. A failure leaves the list empty instead of failing the page.
  Future<List<LeaveRequestItem>> _leavesOrNone() async {
    try {
      return await repository.leaveRequests();
    } catch (e) {
      if (e is SessionExpiredException) onExpired?.call();
      return const [];
    }
  }

  /// The week before [monday]. Only a convenience for the slip, so a failure leaves it empty instead of failing the page.
  Future<List<ShiftAssignment>> _lastWeekOrNone(DateTime monday) async {
    final from = monday.subtract(const Duration(days: 7));
    try {
      return await repository.mine(from, from.add(const Duration(days: 6)));
    } catch (_) {
      return const [];
    }
  }

  /// A shift of the week before that "copy last week" can repeat: worked or asked for, and still one of the branch's shifts.
  bool _repeatable(ShiftAssignment a) =>
      (a.counts || a.status == 'Requested') &&
      templates.any((t) => t.id == a.workShiftId);

  /// The shifts of last week the employee could repeat this week, and their hours.
  List<ShiftAssignment> get lastWeekShifts =>
      lastWeek.where(_repeatable).toList();
  double get lastWeekHours => lastWeekShifts.fold(0.0, (v, a) => v + a.hours);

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

  /// The employee asks colleagues to take the shift; they stay on it until the manager approves somebody.
  Future<bool> askForReplacement(ShiftAssignment a, String reason) => _act(
    () => repository.askForReplacement(a.id, reason),
    'Đã nhờ đồng nghiệp nhận ca ${a.shiftName} ngày ${_dm(a.date)}. Bạn vẫn làm ca này đến khi quản lý duyệt người thay.',
  );

  /// A shift of the employee that can still be handed back: it counts, nobody has checked in, and it is not over yet
  /// (a day before today, or today after it ended, is closed).
  bool canHandBackNow(ShiftAssignment a) {
    if (!a.canHandBack || a.date.isBefore(today)) return false;
    if (a.date != today) return true;
    final n = _now();
    return n.hour * 60 + n.minute < (a.end <= a.start ? 24 * 60 : a.end);
  }

  /// How long until [a] starts by the clock of the page; zero or less once it has started.
  Duration untilStart(ShiftAssignment a) =>
      a.date.add(Duration(minutes: a.start)).difference(_now());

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

  /// A full-timer asks the manager for the whole of [day] off. The manager approves it (a paid leave day) or rejects it.
  Future<bool> askLeave(DateTime day, String reason) => _act(
    () => repository.requestLeave(day, reason),
    'Đã gửi đơn xin nghỉ ngày ${_dm(day)}. Đang chờ quản lý duyệt.',
  );

  /// Takes back a day-off request the manager has not answered.
  Future<bool> withdrawLeave(LeaveRequestItem l) => _act(
    () => repository.withdrawLeave(l.id),
    'Đã rút đơn xin nghỉ ngày ${_dm(l.date)}.',
  );

  /// Signs the employee up for a shift; the manager approves or rejects it.
  Future<bool> signUp(WorkShiftTemplate t, DateTime day) => _act(
    () => repository.registerShift(t.id, day),
    'Đã đăng ký ca ${t.name} ngày ${_dm(day)}. Đang chờ quản lý duyệt.',
  );

  // ---- The sign-up slip (Đăng ký ca): pick cells of the week, then send them all to the manager at once. ----

  final Map<String, DraftPick> _draft = {};

  /// What the Backend said about a pick it refused, shown on the slip until the employee removes the pick or tries again.
  final Map<String, String> draftErrors = {};

  String _pickKey(WorkShiftTemplate t, DateTime day) =>
      '${t.id}|${scheduleDateKey(day)}';

  /// The picks of the week on screen, in the order of the week.
  List<DraftPick> get draftPicks =>
      [
        for (final p in _draft.values)
          if (!p.date.isBefore(weekStart) && !p.date.isAfter(weekEnd)) p,
      ]..sort((a, b) {
        final byDay = a.date.compareTo(b.date);
        return byDay != 0
            ? byDay
            : a.template.start.compareTo(b.template.start);
      });

  String pickKeyOf(DraftPick p) => _pickKey(p.template, p.date);

  bool inDraft(WorkShiftTemplate t, DateTime day) =>
      _draft.containsKey(_pickKey(t, day));

  double get draftHours => draftPicks.fold(0.0, (v, p) => v + p.template.hours);

  /// Hours of the week once everything is given: shifts already scheduled, those waiting for the manager and the picks of the slip.
  double get projectedHours =>
      assignments
          .where((a) => a.counts || a.status == 'Requested')
          .fold(0.0, (v, a) => v + a.hours) +
      draftHours;

  /// Sign-ups the manager has not decided yet, this week.
  List<ShiftAssignment> get pendingSignUps => [
    for (final a in assignments)
      if (a.status == 'Requested') a,
  ];

  /// Another shift of that day (given, waiting, or picked) overlaps [t]: the Backend refuses two shifts at the same time.
  bool clashes(WorkShiftTemplate t, DateTime day) {
    bool overlap(int start, int end) => start < t.end && t.start < end;
    for (final a in assignments) {
      if (a.date == day &&
          a.workShiftId != t.id &&
          (a.counts || a.status == 'Requested') &&
          overlap(a.start, a.end)) {
        return true;
      }
    }
    for (final p in _draft.values) {
      if (p.date == day &&
          p.template.id != t.id &&
          overlap(p.template.start, p.template.end)) {
        return true;
      }
    }
    return false;
  }

  /// A cell can be picked when the shift is still open for the day, not already signed up for, and does not overlap another.
  bool canPick(WorkShiftTemplate t, DateTime day) =>
      canSignUp(t, day) &&
      !clashes(t, day) &&
      !takenOver(t, day) &&
      !isFull(t, day);

  /// The employee had [t] on [day] and a colleague the manager approved now works it instead: signing up again would put two people on
  /// the place the employee gave away.
  bool takenOver(WorkShiftTemplate t, DateTime day) =>
      signUpFor(t, day) == null &&
      assignments.any(
        (a) => a.workShiftId == t.id && a.date == day && a.status == 'Replaced',
      );

  /// Colleagues of the employee's role the manager already put on [t] that [day].
  int filled(WorkShiftTemplate t, DateTime day) => team
      .where(
        (m) =>
            !m.isMine &&
            m.scheduled &&
            m.workShiftId == t.id &&
            m.date == day &&
            m.role.toLowerCase() == role?.toLowerCase(),
      )
      .length;

  /// The manager said how many of the employee's role [t] needs, and that many already work it that [day].
  bool isFull(WorkShiftTemplate t, DateTime day) {
    final needed = t.neededFor(role);
    return needed > 0 && filled(t, day) >= needed;
  }

  /// Picks or unpicks a cell. Returns whether the slip changed.
  bool toggleDraft(WorkShiftTemplate t, DateTime day) {
    final key = _pickKey(t, day);
    if (_draft.remove(key) != null) {
      draftErrors.remove(key);
      _notify();
      return true;
    }
    if (busy || !canPick(t, day)) return false;
    _draft[key] = DraftPick(t, day);
    _notify();
    return true;
  }

  /// The days of the week on screen.
  List<DateTime> get weekDays => [
    for (var i = 0; i < 7; i++) weekStart.add(Duration(days: i)),
  ];

  /// Whether the whole row of [t] is on the slip: nothing more of it can be added, and something is there to take off.
  bool rowPicked(WorkShiftTemplate t) {
    final days = weekDays;
    return days.any((d) => inDraft(t, d)) &&
        !days.any((d) => canPick(t, d) && !inDraft(t, d));
  }

  /// Picks every day of the week still open for [t], or, when all of them are already picked, takes the row off the slip.
  void toggleRow(WorkShiftTemplate t) {
    if (busy) return;
    final days = weekDays;
    final open = days.where((d) => canPick(t, d) && !inDraft(t, d)).toList();
    if (open.isEmpty) {
      for (final d in days) {
        final key = _pickKey(t, d);
        _draft.remove(key);
        draftErrors.remove(key);
      }
    } else {
      for (final d in open) {
        _draft[_pickKey(t, d)] = DraftPick(t, d);
      }
    }
    _notify();
  }

  /// Hours the employee would work on [day]: shifts given or waiting, and the picks of the slip.
  double hoursOn(DateTime day) =>
      assignments
          .where((a) => a.date == day && (a.counts || a.status == 'Requested'))
          .fold(0.0, (v, a) => v + a.hours) +
      _draft.values
          .where((p) => p.date == day)
          .fold(0.0, (v, p) => v + p.template.hours);

  void removeDraft(DraftPick p) {
    final key = pickKeyOf(p);
    if (_draft.remove(key) == null) return;
    draftErrors.remove(key);
    _notify();
  }

  void clearDraft() {
    final mine = draftPicks.map(pickKeyOf).toList();
    if (mine.isEmpty) return;
    for (final k in mine) {
      _draft.remove(k);
      draftErrors.remove(k);
    }
    _notify();
  }

  /// Picks, for the week on screen, the shifts the employee worked or asked for the week before (same weekday, same shift).
  /// Returns how many were added; the ones already signed up for, closed or overlapping are left out.
  Future<int> copyLastWeek() async {
    if (busy || _disposed) return 0;
    busy = true;
    notice = null;
    _notify();
    var added = 0;
    try {
      final from = weekStart.subtract(const Duration(days: 7));
      final before = await repository.mine(
        from,
        from.add(const Duration(days: 6)),
      );
      for (final a in before) {
        if (!_repeatable(a)) continue;
        final t = templates.firstWhere((t) => t.id == a.workShiftId);
        final day = weekStart.add(
          Duration(days: a.date.difference(from).inDays),
        );
        if (!canPick(t, day) || inDraft(t, day)) continue;
        _draft[_pickKey(t, day)] = DraftPick(t, day);
        added++;
      }
      notice = added == 0
          ? 'Tuần trước không có ca nào có thể chép sang tuần này.'
          : 'Đã chọn $added ca giống tuần trước. Xem lại phiếu rồi bấm gửi.';
      noticeIsError = false;
    } on SessionExpiredException {
      onExpired?.call();
      notice = 'Phiên đăng nhập đã hết hạn.';
      noticeIsError = true;
    } catch (e) {
      notice = e is MainBackendException
          ? e.message
          : 'Chưa đọc được lịch tuần trước. Kiểm tra kết nối rồi thử lại.';
      noticeIsError = true;
    }
    busy = false;
    _notify();
    return added;
  }

  /// Sends every pick of the week to the manager, one sign-up each. A pick the Backend refuses stays on the slip with its reason;
  /// the others are sent. Returns how many were taken.
  Future<int> submitDraft() async {
    if (busy || _disposed) return 0;
    final picks = draftPicks;
    if (picks.isEmpty) return 0;
    busy = true;
    notice = null;
    _notify();
    var sent = 0;
    var expired = false;
    for (final p in picks) {
      final key = pickKeyOf(p);
      try {
        await repository.registerShift(p.template.id, p.date);
        _draft.remove(key);
        draftErrors.remove(key);
        sent++;
      } on SessionExpiredException {
        expired = true;
        break;
      } on MainBackendException catch (e) {
        draftErrors[key] = e.message;
      } catch (_) {
        draftErrors[key] =
            'Chưa gửi được ca này. Kiểm tra kết nối rồi thử lại.';
      }
    }
    final failed = picks.length - sent;
    if (expired) {
      onExpired?.call();
      notice = 'Phiên đăng nhập đã hết hạn.';
      noticeIsError = true;
    } else if (failed == 0) {
      notice = 'Đã gửi $sent ca cho quản lý duyệt.';
      noticeIsError = false;
    } else {
      notice = sent == 0
          ? 'Chưa gửi được ca nào. Xem lý do ở từng ca trong phiếu.'
          : 'Đã gửi $sent/${picks.length} ca. $failed ca chưa gửi được, xem lý do trong phiếu.';
      noticeIsError = true;
    }
    busy = false;
    _notify();
    // Whatever happened, the Backend's own answer is read again.
    await load(quiet: true);
    return sent;
  }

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

/// One cell the employee picked on the sign-up slip: a shift on a day. Nothing is sent until the slip is.
class DraftPick {
  const DraftPick(this.template, this.date);
  final WorkShiftTemplate template;
  final DateTime date;
}
