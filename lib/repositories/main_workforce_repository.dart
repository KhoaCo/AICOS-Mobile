import '../models/authentication_models.dart';
import '../models/main_operations.dart';
import '../models/payslip.dart';
import '../models/work_schedule.dart';
import 'main_identity_repository.dart';

/// The staff side of the Backend's workforce scheduling (`/api/v1/workforce`): the shifts the manager gave the signed-in employee and
/// the replacement shifts of the branch. Nothing here is invented: the manager's assignments, the confirmation, the sign-up for a shift
/// somebody needs covered. Every row is checked to belong to the branch being shown.
class MainWorkforceRepository {
  MainWorkforceRepository(this.identity, this.branchId);
  final MainIdentityRepository identity;
  final String branchId;

  static const _base = '/api/v1/workforce';

  void _authorize() {
    if (identity.user == null || identity.user!.mustChangePassword != false) {
      throw const AuthenticationException(
        'Cần đăng nhập và đổi mật khẩu trước khi xem lịch làm.',
      );
    }
  }

  void _scope(JsonObject row) {
    if (row['branchId'] != branchId) {
      throw const FormatException('Ca không thuộc chi nhánh đang xem.');
    }
  }

  String get _branch => 'branchId=${Uri.encodeQueryComponent(branchId)}';

  Future<List<WorkShiftTemplate>> workShifts() async {
    _authorize();
    final rows = jsonObjects(
      await identity.request(
        'GET',
        '$_base/work-shifts?$_branch&activeOnly=true',
      ),
    );
    for (final row in rows) {
      _scope(row);
    }
    return [for (final row in rows) WorkShiftTemplate.fromJson(row)];
  }

  /// The signed-in employee's kind of contract (`FullTime` or `PartTime`) and role (`Barista` or `Cashier`), each null when the Backend
  /// does not say. The contract decides how the employee gets shifts; the role, which colleagues fill the same places on a shift.
  Future<({String? contractType, String? role})> workProfile() async {
    _authorize();
    final json = await identity.request('GET', '$_base/employees/me');
    String? text(String key) {
      final value = json is Map ? json[key] : null;
      return value is String ? value : null;
    }

    return (contractType: text('contractType'), role: text('role'));
  }

  /// Who of the branch registered for or works each shift from [from] to [to] (names and roles only), so a full shift shows before
  /// the employee signs up for it.
  Future<List<TeamShift>> team(DateTime from, DateTime to) async {
    _authorize();
    final rows = jsonObjects(
      await identity.request(
        'GET',
        '$_base/shift-assignments/team?from=${scheduleDateKey(from)}&to=${scheduleDateKey(to)}',
      ),
    );
    return [for (final row in rows) TeamShift.fromJson(row)];
  }

  /// The signed-in employee's payslips: one per finalized payroll period, newest first (the Backend keeps the last 24). A period paid
  /// in another branch is the employee's too, so these are not limited to the branch being shown.
  Future<List<Payslip>> payslips() async {
    _authorize();
    final json = await identity.request('GET', '$_base/payroll/payslips/mine');
    final rows = json is Map ? jsonObjects(json['items']) : jsonObjects(json);
    return [for (final row in rows) Payslip.fromJson(row)];
  }

  /// The employee says the money of one period arrived. Only their own line, and only after the payer recorded the payment.
  Future<void> confirmPayReceived(String periodId) async {
    _authorize();
    await identity.request(
      'POST',
      '$_base/payroll/payslips/${Uri.encodeComponent(periodId)}/received',
      body: const <String, Object?>{},
    );
  }

  /// The account the salary is transferred to, from the employee's own profile.
  Future<PayAccount> payAccount() async {
    _authorize();
    final json = await identity.request('GET', '$_base/employees/me');
    String? text(String key) {
      final value = json is Map ? (json[key] as String?)?.trim() : null;
      return value == null || value.isEmpty ? null : value;
    }

    return PayAccount(
      bankName: text('bankName'),
      accountNumber: text('bankAccountNumber'),
      accountName: text('bankAccountName'),
    );
  }

  /// Saves (or, with all three empty, clears) the salary account. A period already finalized keeps the account it was finalized with.
  Future<void> setPayAccount(PayAccount account) async {
    _authorize();
    await identity.request(
      'PUT',
      '$_base/employees/me/bank-account',
      body: {
        'bankName': account.bankName,
        'accountNumber': account.accountNumber,
        'accountName': account.accountName,
      },
    );
  }

  /// The signed-in full-timer's day-off requests (the last 30 days and everything ahead).
  Future<List<LeaveRequestItem>> leaveRequests() async {
    _authorize();
    final rows = jsonObjects(
      await identity.request('GET', '$_base/leave-requests/mine'),
    );
    for (final row in rows) {
      _scope(row);
    }
    return [for (final row in rows) LeaveRequestItem.fromJson(row)];
  }

  /// Asks the branch manager for a whole day off; nothing changes until the manager approves it.
  Future<void> requestLeave(DateTime date, String reason) async {
    _authorize();
    await identity.request(
      'POST',
      '$_base/leave-requests',
      body: {'date': scheduleDateKey(date), 'reason': reason},
    );
  }

  /// Takes back a day-off request the manager has not answered yet.
  Future<void> withdrawLeave(String id) async {
    _authorize();
    await identity.request(
      'DELETE',
      '$_base/leave-requests/${Uri.encodeComponent(id)}',
    );
  }

  /// The shifts given to the signed-in employee from [from] to [to] (dates, both included).
  Future<List<ShiftAssignment>> mine(DateTime from, DateTime to) async {
    _authorize();
    final rows = jsonObjects(
      await identity.request(
        'GET',
        '$_base/shift-assignments/mine?from=${scheduleDateKey(from)}&to=${scheduleDateKey(to)}',
      ),
    );
    for (final row in rows) {
      _scope(row);
    }
    return [for (final row in rows) ShiftAssignment.fromJson(row)];
  }

  Future<List<ReplacementShift>> replacements(
    DateTime from,
    DateTime to,
  ) async {
    _authorize();
    final rows = jsonObjects(
      await identity.request(
        'GET',
        '$_base/replacement-shifts?$_branch&from=${scheduleDateKey(from)}&to=${scheduleDateKey(to)}',
      ),
    );
    for (final row in rows) {
      _scope(row);
    }
    return [for (final row in rows) ReplacementShift.fromJson(row)];
  }

  /// The employee signs up for a shift template of the branch on [date]. Nothing is scheduled until the Branch Manager approves it.
  Future<void> registerShift(String workShiftId, DateTime date) async {
    _authorize();
    await identity.request(
      'POST',
      '$_base/shift-assignments/register',
      body: {'workShiftId': workShiftId, 'workDate': scheduleDateKey(date)},
    );
  }

  /// Takes back a registration the manager has not decided yet.
  Future<void> withdrawRegistration(String assignmentId) async {
    _authorize();
    await identity.request(
      'DELETE',
      '$_base/shift-assignments/${Uri.encodeComponent(assignmentId)}/registration',
    );
  }

  Future<void> confirm(String assignmentId) async {
    _authorize();
    await identity.request(
      'POST',
      '$_base/shift-assignments/${Uri.encodeComponent(assignmentId)}/confirm',
    );
  }

  Future<void> decline(String assignmentId, String reason) async {
    _authorize();
    await identity.request(
      'POST',
      '$_base/shift-assignments/${Uri.encodeComponent(assignmentId)}/decline',
      body: {'reason': reason.trim()},
    );
  }

  /// Asks colleagues to take the employee's own shift.
  Future<void> askForReplacement(String assignmentId, String reason) async {
    _authorize();
    await identity.request(
      'POST',
      '$_base/replacement-shifts',
      body: {'assignmentId': assignmentId, 'reason': reason.trim()},
    );
  }

  Future<void> register(String replacementId, String note) async {
    _authorize();
    await identity.request(
      'POST',
      '$_base/replacement-shifts/${Uri.encodeComponent(replacementId)}/register',
      body: {'note': note.trim().isEmpty ? null : note.trim()},
    );
  }

  Future<void> withdraw(String replacementId) async {
    _authorize();
    await identity.request(
      'POST',
      '$_base/replacement-shifts/${Uri.encodeComponent(replacementId)}/withdraw',
    );
  }

  /// Takes back the employee's own request for a replacement (only while nobody was approved).
  Future<void> retract(String replacementId) async {
    _authorize();
    await identity.request(
      'POST',
      '$_base/replacement-shifts/${Uri.encodeComponent(replacementId)}/retract',
    );
  }
}
