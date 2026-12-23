import 'main_operations.dart';

/// A time of day the Backend sends as "HH:mm" or "HH:mm:ss", as minutes since midnight.
int scheduleMinutes(Object? value) {
  final parts = '$value'.split(':');
  if (parts.length < 2) throw const FormatException('Giờ ca không hợp lệ.');
  final h = int.parse(parts[0]), m = int.parse(parts[1]);
  if (h < 0 || h > 23 || m < 0 || m > 59) {
    throw const FormatException('Giờ ca không hợp lệ.');
  }
  return h * 60 + m;
}

/// A shop-local date the Backend sends as "yyyy-MM-dd", as a date with no time.
DateTime scheduleDate(Object? value) {
  final parts = '$value'.split('-');
  if (parts.length != 3) throw const FormatException('Ngày ca không hợp lệ.');
  return DateTime(
    int.parse(parts[0]),
    int.parse(parts[1]),
    int.parse(parts[2]),
  );
}

String scheduleDateKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

String scheduleClock(int minutes) =>
    '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';

double _hours(int start, int end) =>
    (end >= start ? end - start : end + 24 * 60 - start) / 60;

/// A shift template of the branch ("Ca Sáng 07:00-12:00"): the rows of the week grid.
class WorkShiftTemplate {
  WorkShiftTemplate.fromJson(JsonObject json)
    : id = json['id'] as String,
      branchId = json['branchId'] as String,
      name = json['name'] as String,
      start = scheduleMinutes(json['startTime']),
      end = scheduleMinutes(json['endTime']),
      isActive = json['isActive'] as bool? ?? true,
      baristasNeeded = (json['baristasNeeded'] as num?)?.toInt() ?? 0,
      cashiersNeeded = (json['cashiersNeeded'] as num?)?.toInt() ?? 0;
  final String id, branchId, name;
  final int start, end;
  final bool isActive;

  /// How many baristas and cashiers the manager wants on the shift; 0 when the manager did not say.
  final int baristasNeeded, cashiersNeeded;

  /// The people of [role] (Barista or Cashier) the shift needs; 0 when unknown.
  int neededFor(String? role) => switch (role?.toLowerCase()) {
    'barista' => baristasNeeded,
    'cashier' => cashiersNeeded,
    _ => 0,
  };
  double get hours => _hours(start, end);
  String get range => '${scheduleClock(start)}-${scheduleClock(end)}';
}

/// Somebody of the branch on a shift of the week (the Backend's branch calendar): registered and waiting, or scheduled.
class TeamShift {
  TeamShift.fromJson(JsonObject json)
    : id = json['id'] as String,
      workShiftId = json['workShiftId'] as String?,
      date = scheduleDate(json['workDate']),
      employeeName = json['employeeName'] as String? ?? '',
      role = json['role'] as String? ?? '',
      status = json['status'] as String? ?? '',
      isMine = json['isMine'] as bool? ?? false;
  final String id, employeeName, role, status;
  final String? workShiftId;
  final DateTime date;
  final bool isMine;

  /// The manager put them on the shift (not just a registration waiting to be approved).
  bool get scheduled => status == 'Assigned' || status == 'Confirmed';
}

/// What the Backend says about one shift given to the signed-in employee.
class ShiftAssignment {
  ShiftAssignment.fromJson(JsonObject json)
    : id = json['id'] as String,
      branchId = json['branchId'] as String,
      employeeName = json['employeeName'] as String? ?? '',
      workShiftId = json['workShiftId'] as String?,
      shiftName = json['shiftName'] as String? ?? 'Ca',
      date = scheduleDate(json['workDate']),
      start = scheduleMinutes(json['startTime']),
      end = scheduleMinutes(json['endTime']),
      status = json['status'] as String,
      declineReason = json['declineReason'] as String?,
      isReplacement = json['isReplacement'] as bool? ?? false,
      checkedIn = json['checkInAtUtc'] != null,
      isAbsent = json['isAbsent'] as bool? ?? false;
  final String id, branchId, employeeName, shiftName, status;
  final String? workShiftId, declineReason;
  final DateTime date;
  final int start, end;
  final bool isReplacement, checkedIn, isAbsent;

  double get hours => _hours(start, end);
  String get range => '${scheduleClock(start)}-${scheduleClock(end)}';

  /// 'Assigned' waits for the employee; 'Replaced' no longer counts for the employee.
  bool get counts => status == 'Assigned' || status == 'Confirmed';
  bool get canConfirm => status == 'Assigned';

  /// The employee registered for this shift and the manager has not decided yet: it can still be taken back.
  bool get canWithdraw => status == 'Requested';

  /// The employee may still hand the shift back before working it.
  bool get canHandBack => counts && !checkedIn && !isAbsent;
  String get statusLabel => switch (status) {
    'Assigned' => 'Chờ xác nhận',
    'Confirmed' => 'Đã xác nhận',
    'Declined' => 'Đã từ chối',
    'Requested' => 'Chờ quản lý duyệt',
    'Rejected' => 'Quản lý không duyệt',
    'Replaced' => 'Đã có người thay',
    _ => 'Chưa xác định',
  };
}

/// A shift somebody needs covered. [applications] is how many colleagues signed up; [mine] is the signed-in employee's own sign-up.
class ReplacementShift {
  ReplacementShift.fromJson(JsonObject json)
    : id = json['id'] as String,
      branchId = json['branchId'] as String,
      date = scheduleDate(json['workDate']),
      start = scheduleMinutes(json['startTime']),
      end = scheduleMinutes(json['endTime']),
      shiftName = json['shiftName'] as String? ?? 'Ca',
      originalAssignmentId = json['originalAssignmentId'] as String?,
      originalEmployeeName = json['originalEmployeeName'] as String?,
      reason = json['reason'] as String? ?? '',
      status = json['status'] as String,
      approvedEmployeeName = json['approvedEmployeeName'] as String?,
      managerNote = json['managerNote'] as String?,
      applications = (json['applications'] as num?)?.toInt() ?? 0,
      mine = json['myApplication'] as String?;
  final String id, branchId, shiftName, reason, status;
  final String? originalAssignmentId,
      originalEmployeeName,
      approvedEmployeeName,
      managerNote,
      mine;
  final DateTime date;
  final int start, end, applications;

  double get hours => _hours(start, end);
  String get range => '${scheduleClock(start)}-${scheduleClock(end)}';
  bool get open => status == 'Open';

  /// The signed-in employee has signed up and is waiting for the manager.
  bool get iApplied => mine == 'Pending';

  /// The note the Backend puts on a request the employee took back themself.
  static const retractedNote = 'Taken back by the employee.';

  /// The employee took the request back (the shift stays theirs).
  bool get retracted => status == 'Cancelled' && managerNote == retractedNote;

  /// The manager turned the request down; [managerNote] is the reason, when the manager gave one.
  bool get rejected => status == 'Cancelled' && !retracted;

  /// The manager's reason or note, never the Backend's own note for a request taken back.
  String? get managerReason {
    final n = managerNote?.trim();
    return n == null || n.isEmpty || retracted ? null : n;
  }

  String get statusLabel => switch (status) {
    'Open' => 'Đang tìm người',
    'Filled' => 'Đã có người nhận',
    'Cancelled' => 'Đã hủy',
    _ => 'Chưa xác định',
  };
}

/// A full-time employee's request for a whole day off, which the branch manager answers. Approving it makes the day a paid leave day.
class LeaveRequestItem {
  LeaveRequestItem.fromJson(JsonObject json)
    : id = json['id'] as String,
      date = scheduleDate(json['date']),
      reason = json['reason'] as String? ?? '',
      status = json['status'] as String,
      reviewNote = json['reviewNote'] as String?;
  final String id, reason, status;
  final String? reviewNote;
  final DateTime date;

  bool get pending => status == 'Pending';
  bool get approved => status == 'Approved';

  /// Still in the way of asking for the same day again: waiting for the manager, or already granted.
  bool get holdsDay => pending || approved;
  String get statusLabel => switch (status) {
    'Pending' => 'Chờ quản lý duyệt',
    'Approved' => 'Đã duyệt · nghỉ có lương',
    'Rejected' => 'Quản lý từ chối',
    'Withdrawn' => 'Đã rút đơn',
    _ => status,
  };
}
