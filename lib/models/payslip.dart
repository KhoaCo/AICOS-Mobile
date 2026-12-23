import 'main_operations.dart';

/// One finalized payroll period of the signed-in employee (`GET /api/v1/workforce/payroll/payslips/mine`): what was earned, what was
/// deducted, what is paid, and whether the money was sent and received. The figures are frozen by the manager; nothing here is computed
/// beyond splitting them into the lines of a payslip, as the website does.
class Payslip {
  const Payslip({
    required this.periodId,
    required this.branchId,
    required this.managers,
    required this.from,
    required this.to,
    required this.periodStatus,
    required this.workedDays,
    required this.regularHours,
    required this.replacementHours,
    required this.basePay,
    required this.replacementPay,
    required this.adjustments,
    required this.grossPay,
    required this.netPay,
    required this.isPaid,
    this.bankName,
    this.bankAccountHint,
    this.paidAt,
    this.payoutMethod,
    this.payoutReference,
    this.paidDays,
    this.paidLeaveDays = 0,
    this.allowance,
    this.bonus,
    this.attendanceBonus,
    this.advance,
    this.paidByName,
    this.contractType,
    this.receivedAt,
    this.branchName,
  });

  factory Payslip.fromJson(JsonObject json) {
    int money(String key) => (json[key] as num? ?? 0).round();
    int? optionalMoney(String key) => (json[key] as num?)?.round();
    DateTime? time(String key) {
      final value = json[key] as String?;
      if (value == null || value.isEmpty) return null;
      final parsed = DateTime.parse(value);
      return (parsed.isUtc ? parsed : DateTime.parse('${value}Z')).toLocal();
    }

    String? text(String key) {
      final value = (json[key] as String?)?.trim();
      return value == null || value.isEmpty ? null : value;
    }

    final periodId = json['periodId'];
    if (periodId is! String || periodId.isEmpty) {
      throw const FormatException('Phiếu lương thiếu kỳ lương.');
    }
    return Payslip(
      periodId: periodId,
      branchId: json['branchId'] as String? ?? '',
      managers: json['kind'] == 'Managers',
      from: DateTime.parse(json['from'] as String),
      to: DateTime.parse(json['to'] as String),
      periodStatus: json['periodStatus'] as String? ?? 'Finalized',
      workedDays: (json['workedDays'] as num? ?? 0).toInt(),
      regularHours: (json['regularHours'] as num? ?? 0).toDouble(),
      replacementHours: (json['replacementHours'] as num? ?? 0).toDouble(),
      basePay: money('basePay'),
      replacementPay: money('replacementPay'),
      adjustments: money('adjustments'),
      grossPay: money('grossPay'),
      netPay: money('netPay'),
      isPaid: json['isPaid'] == true,
      bankName: text('bankName'),
      bankAccountHint: text('bankAccountHint'),
      paidAt: time('paidAtUtc'),
      payoutMethod: text('payoutMethod'),
      payoutReference: text('payoutReference'),
      paidDays: (json['paidDays'] as num?)?.toInt(),
      paidLeaveDays: (json['paidLeaveDays'] as num? ?? 0).toInt(),
      allowance: optionalMoney('allowance'),
      bonus: optionalMoney('bonus'),
      attendanceBonus: optionalMoney('attendanceBonus'),
      advance: optionalMoney('advance'),
      paidByName: text('paidByName'),
      contractType: text('contractType'),
      receivedAt: time('receivedAtUtc'),
      branchName: text('branchName'),
    );
  }

  final String periodId, branchId, periodStatus;

  /// A Branch Manager's monthly salary (paid by the brand owner) rather than a staff period.
  final bool managers;
  final DateTime from, to;
  final int workedDays, paidLeaveDays;
  final int? paidDays;
  final double regularHours, replacementHours;
  final int basePay, replacementPay, adjustments, grossPay, netPay;
  final int? allowance, bonus, attendanceBonus, advance;
  final bool isPaid;
  final String? bankName, bankAccountHint, payoutMethod, payoutReference;
  final String? paidByName, contractType, branchName;
  final DateTime? paidAt, receivedAt;

  /// Working days paid: attendance plus paid leave, as the Backend counted them.
  int get days => paidDays ?? workedDays;

  /// The money was sent and the employee has not said it arrived yet.
  bool get waitingForMe => isPaid && receivedAt == null;

  /// Older periods have no breakdown: their adjustment becomes a bonus when positive and an advance when negative (as on the website).
  bool get _hasBreakdown =>
      allowance != null ||
      bonus != null ||
      attendanceBonus != null ||
      advance != null;

  /// Every line of the payslip that is not zero, income first; the base pay is always listed.
  List<PayPart> get parts {
    final known = _hasBreakdown;
    final all = [
      PayPart(
        'base',
        managers ? 'Lương tháng' : 'Lương theo công',
        basePay,
        income: true,
      ),
      PayPart('replacement', 'Ca thay thế', replacementPay, income: true),
      PayPart('allowance', 'Phụ cấp', allowance ?? 0, income: true),
      PayPart(
        'bonus',
        'Thưởng',
        known ? bonus ?? 0 : (adjustments > 0 ? adjustments : 0),
        income: true,
      ),
      PayPart(
        'attendanceBonus',
        'Thưởng chuyên cần',
        attendanceBonus ?? 0,
        income: true,
      ),
      PayPart(
        'advance',
        'Tạm ứng',
        known ? advance ?? 0 : (adjustments < 0 ? -adjustments : 0),
        income: false,
      ),
    ];
    return [
      for (final p in all)
        if (p.key == 'base' || p.amount != 0) p,
    ];
  }

  List<PayPart> get income => [
    for (final p in parts)
      if (p.income) p,
  ];
  List<PayPart> get deductions => [
    for (final p in parts)
      if (!p.income) p,
  ];
  int get totalIncome => income.fold(0, (sum, p) => sum + p.amount);
  int get totalDeductions => deductions.fold(0, (sum, p) => sum + p.amount);

  /// Where the money stands, in the words of the website.
  String get statusText => isPaid
      ? (receivedAt != null ? 'Đã nhận' : 'Đã chuyển, chờ bạn xác nhận')
      : netPay > 0
      ? 'Chưa chuyển'
      : 'Không có khoản trả';

  String get periodStatusText => switch (periodStatus) {
    'Paid' => 'Đã trả',
    'Reopened' => 'Đã mở lại',
    _ => 'Đã chốt',
  };

  String get payoutMethodText => switch (payoutMethod) {
    'BankTransfer' => 'Chuyển khoản',
    'Cash' => 'Tiền mặt',
    _ => '-',
  };

  String? get contractText => switch (contractType) {
    'FullTime' => 'Toàn thời gian',
    'PartTime' => 'Bán thời gian',
    _ => null,
  };

  /// Who recorded the payment: the name when the Backend has it, else the role that pays this kind of period.
  String get payer =>
      paidByName ?? (managers ? 'Chủ thương hiệu' : 'Quản lý chi nhánh');
}

/// One line of a payslip. [amount] is always positive; a deduction is subtracted.
class PayPart {
  const PayPart(this.key, this.label, this.amount, {required this.income});
  final String key, label;
  final int amount;
  final bool income;
}

/// The account the salary is transferred to (`GET /api/v1/workforce/employees/me`).
class PayAccount {
  const PayAccount({this.bankName, this.accountNumber, this.accountName});
  final String? bankName, accountNumber, accountName;

  bool get isSet => accountNumber?.trim().isNotEmpty == true;

  /// "••••1234": the end of the number, for a screen others may see.
  String get masked {
    final n = accountNumber?.trim() ?? '';
    return n.length >= 4 ? '••••${n.substring(n.length - 4)}' : n;
  }
}

/// Mirrors the Workforce service: the bank, the number and the name together (or none, to clear it); 6-30 letters or digits.
String? payAccountProblem(PayAccount a) {
  final parts = [
    a.bankName,
    a.accountNumber,
    a.accountName,
  ].where((p) => p?.trim().isNotEmpty == true).length;
  if (parts != 0 && parts != 3) {
    return 'Nhập đủ ngân hàng, số tài khoản và tên chủ tài khoản (hoặc để trống cả ba để xóa).';
  }
  if ((a.bankName ?? '').trim().length > 50) {
    return 'Tên ngân hàng tối đa 50 ký tự.';
  }
  if ((a.accountName ?? '').trim().length > 100) {
    return 'Tên chủ tài khoản tối đa 100 ký tự.';
  }
  final n = (a.accountNumber ?? '').trim();
  if (n.isNotEmpty && !RegExp(r'^[A-Za-z0-9]{6,30}$').hasMatch(n)) {
    return 'Số tài khoản gồm 6-30 chữ hoặc số, không có khoảng trắng.';
  }
  return null;
}

/// "1/12/2026": the day of a period, as the website writes it.
String payDate(DateTime d) => '${d.day}/${d.month}/${d.year}';

/// "8" or "7,5": hours without a needless decimal.
String payHours(double h) => h == h.roundToDouble()
    ? '${h.round()}'
    : h.toStringAsFixed(1).replaceAll('.', ',');
