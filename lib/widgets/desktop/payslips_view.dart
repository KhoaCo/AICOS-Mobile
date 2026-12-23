import 'package:flutter/material.dart';

import '../../desktop/desktop_payslips_controller.dart';
import '../../models/payslip.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import 'desktop_state_views.dart';

/// Bảng lương: the employee's payslips on the left (with what was last paid, what is not received yet and the salary account), the
/// payslip picked on the right, laid out as on the website: the net pay, the sum, how it was paid, then every income and deduction.
class PayslipsView extends StatelessWidget {
  const PayslipsView({required this.controller, super.key});
  final DesktopPayslipsController controller;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final c = controller;
      if (!c.loaded) {
        return DesktopMessageView(
          icon: Icons.payments_outlined,
          title: c.error == null
              ? 'Đang tải bảng lương…'
              : 'Chưa tải được bảng lương',
          message: c.error,
          busy: c.loading,
          actionLabel: c.error == null ? null : 'Thử lại',
          onAction: c.load,
        );
      }
      final banner = c.notice == null
          ? null
          : DesktopBanner(
              key: const Key('payslip-notice'),
              message: c.notice!,
              isError: c.noticeIsError,
              onClose: c.clearNotice,
            );
      return LayoutBuilder(
        builder: (context, box) {
          final wide = box.maxWidth >= 940;
          final list = _SlipList(controller: c);
          final slip = c.selected;
          final detail = slip == null
              ? const _NoSlip()
              : _SlipDetail(slip: slip, controller: c);
          if (wide) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ?banner,
                  Expanded(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 380,
                          child: SingleChildScrollView(child: list),
                        ),
                        const SizedBox(width: 16),
                        Expanded(child: SingleChildScrollView(child: detail)),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [?banner, list, const SizedBox(height: 16), detail],
            ),
          );
        },
      );
    },
  );
}

class _NoSlip extends StatelessWidget {
  const _NoSlip();

  @override
  Widget build(BuildContext context) => const SizedBox(
    height: 320,
    child: DesktopMessageView(
      key: Key('payslip-empty'),
      icon: Icons.receipt_long_outlined,
      title: 'Chưa có phiếu lương',
      message:
          'Phiếu lương có sau khi Quản lý chốt kỳ lương. Khi đó số ngày công, các khoản thu nhập, khấu trừ và số tiền thực lĩnh hiện ở đây.',
    ),
  );
}

/// The figures of the employee's pay, the salary account and one row per period.
class _SlipList extends StatelessWidget {
  const _SlipList({required this.controller});
  final DesktopPayslipsController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final last = c.latest;
    final selected = c.selected;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: _Figure(
                key: const Key('payslip-latest'),
                label: 'Kỳ gần nhất',
                value: last == null ? '-' : formatVnd(last.netPay),
                hint: last == null
                    ? 'Chưa có kỳ lương nào được chốt'
                    : '${payDate(last.from)} - ${payDate(last.to)}',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _Figure(
                key: const Key('payslip-not-received'),
                label: 'Chưa nhận',
                value: formatVnd(c.notReceivedTotal),
                hint: c.notReceived.isEmpty
                    ? 'Không còn kỳ nào'
                    : '${c.notReceived.length} kỳ',
                warn: c.notReceived.isNotEmpty,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _AccountCard(controller: c),
        const SizedBox(height: 14),
        const Text(
          'Các kỳ lương',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
        ),
        const SizedBox(height: 8),
        if (c.slips.isEmpty)
          const Text(
            'Chưa có kỳ lương nào được chốt.',
            style: TextStyle(color: AppColors.onSurfaceVariant),
          ),
        for (final s in c.slips)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _SlipRow(
              slip: s,
              selected: s.periodId == selected?.periodId,
              onTap: () => c.select(s.periodId),
            ),
          ),
      ],
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({
    required this.label,
    required this.value,
    required this.hint,
    this.warn = false,
    super.key,
  });
  final String label, value, hint;
  final bool warn;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: warn
          ? AppColors.secondaryContainer
          : AppColors.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: AppColors.outlineVariant),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            color: AppColors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          hint,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 12,
            color: AppColors.onSurfaceVariant,
          ),
        ),
      ],
    ),
  );
}

/// The account the salary is sent to, with the button that adds or changes it.
class _AccountCard extends StatelessWidget {
  const _AccountCard({required this.controller});
  final DesktopPayslipsController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final a = c.account;
    return Container(
      key: const Key('payslip-account'),
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.outlineVariant),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Tài khoản nhận lương',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 4),
                if (a?.isSet == true) ...[
                  Text(
                    '${a!.bankName ?? ''} · ${a.masked}',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  if (a.accountName != null)
                    Text(
                      a.accountName!,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                ] else
                  Text(
                    c.accountError ??
                        'Chưa có. Quản lý sẽ phải trả bạn bằng tiền mặt.',
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.error,
                    ),
                  ),
              ],
            ),
          ),
          TextButton(
            key: const Key('payslip-account-edit'),
            onPressed: c.busy || (c.account == null && c.accountError != null)
                ? null
                : () => showDialog<void>(
                    context: context,
                    builder: (_) => _AccountDialog(controller: c),
                  ),
            child: Text(a?.isSet == true ? 'Sửa' : 'Thêm'),
          ),
        ],
      ),
    );
  }
}

/// One period in the list: the dates, the net pay and where the money stands.
class _SlipRow extends StatelessWidget {
  const _SlipRow({
    required this.slip,
    required this.selected,
    required this.onTap,
  });
  final Payslip slip;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: selected ? AppColors.primaryFixed : AppColors.surfaceContainerLowest,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: BorderSide(
        color: selected ? AppColors.primary : AppColors.outlineVariant,
        width: selected ? 1.5 : 1,
      ),
    ),
    child: InkWell(
      key: Key('payslip-row-${slip.periodId}'),
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${payDate(slip.from)} - ${payDate(slip.to)}',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    slip.managers
                        ? 'Lương tháng'
                        : '${slip.days} ngày công · ${payHours(slip.regularHours + slip.replacementHours)} giờ',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  formatVnd(slip.netPay),
                  style: const TextStyle(fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 4),
                _StatusChip(slip: slip),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.slip});
  final Payslip slip;

  @override
  Widget build(BuildContext context) {
    final (text, color, onColor) = slip.isPaid
        ? slip.waitingForMe
              ? (
                  'Chờ bạn xác nhận',
                  AppColors.secondaryContainer,
                  AppColors.onSecondaryContainer,
                )
              : ('Đã nhận', AppColors.tertiaryFixed, AppColors.tertiary)
        : slip.netPay > 0
        ? (
            'Chưa chuyển',
            AppColors.secondaryContainer,
            AppColors.onSecondaryContainer,
          )
        : (
            'Không có khoản trả',
            AppColors.surfaceContainerHigh,
            AppColors.onSurfaceVariant,
          );
    return DesktopChip(text, color: color, onColor: onColor);
  }
}

/// One payslip, as on the website.
class _SlipDetail extends StatelessWidget {
  const _SlipDetail({required this.slip, required this.controller});
  final Payslip slip;
  final DesktopPayslipsController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final advance = slip.deductions
        .where((p) => p.key == 'advance')
        .fold(0, (sum, p) => sum + p.amount);
    final otherDeductions = slip.totalDeductions - advance;
    final paid = slip.isPaid ? slip.netPay : 0;
    final owed = slip.netPay - paid < 0 ? 0 : slip.netPay - paid;
    String? hint(PayPart p) {
      if (slip.managers) return null;
      if (p.key == 'base') {
        return slip.contractType == 'FullTime'
            ? '${slip.days} ngày công'
            : '${slip.days} ngày công · ${payHours(slip.regularHours)} giờ';
      }
      if (p.key == 'replacement') {
        return '${payHours(slip.replacementHours)} giờ ca thay';
      }
      return null;
    }

    return Column(
      key: Key('payslip-detail-${slip.periodId}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
          decoration: BoxDecoration(
            color: const Color(0xFF3A2418),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Phiếu lương ${payDate(slip.from)} - ${payDate(slip.to)}',
                          style: const TextStyle(
                            color: Color(0xFFF6EBDF),
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          [
                            slip.managers ? 'Quản lý' : 'Nhân viên',
                            ?slip.contractText,
                            ?slip.branchName,
                          ].join(' · '),
                          style: const TextStyle(
                            color: Color(0xFFCDB8A8),
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                  _StatusChip(slip: slip),
                ],
              ),
              const SizedBox(height: 14),
              const Text(
                'Lương thực lĩnh',
                style: TextStyle(color: Color(0xFFCDB8A8), fontSize: 12),
              ),
              Text(
                formatVnd(slip.netPay),
                key: const Key('payslip-net'),
                style: const TextStyle(
                  color: Color(0xFFF6EBDF),
                  fontSize: 32,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _Sum(label: 'Thu nhập', amount: slip.totalIncome),
            _Sum(
              sign: '−',
              label: 'Khấu trừ',
              amount: otherDeductions,
              red: otherDeductions > 0,
            ),
            _Sum(
              sign: '−',
              label: 'Tạm ứng',
              amount: advance,
              red: advance > 0,
            ),
            _Sum(
              sign: '=',
              label: 'Thực lĩnh',
              amount: slip.netPay,
              green: true,
            ),
          ],
        ),
        if (slip.grossPay < 0) ...[
          const SizedBox(height: 6),
          const Text(
            'Khoản trừ lớn hơn lương kỳ này nên không có khoản trả.',
            style: TextStyle(fontSize: 12, color: AppColors.error),
          ),
        ],
        if (slip.waitingForMe) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
            decoration: BoxDecoration(
              color: AppColors.secondaryContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Quản lý đã ghi nhận chuyển lương kỳ này. Khi tiền đã về, bấm xác nhận.',
                    style: TextStyle(color: AppColors.onSecondaryContainer),
                  ),
                ),
                const SizedBox(width: 10),
                FilledButton.icon(
                  key: const Key('payslip-confirm'),
                  onPressed: c.busy ? null : () => c.confirmReceived(slip),
                  icon: c.busy
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.check, size: 18),
                  label: const Text('Xác nhận đã nhận tiền'),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        _Panel(
          title: 'Thanh toán',
          children: [
            _Line(
              'Trạng thái',
              slip.statusText,
              strong: true,
              green: slip.isPaid,
            ),
            _Line('Đã chuyển', formatVnd(paid)),
            _Line('Còn lại chưa chuyển', formatVnd(owed), red: owed > 0),
            if (slip.isPaid) ...[
              _Line(
                'Người trả lương',
                slip.payer,
                hint: slip.paidByName == null
                    ? null
                    : slip.managers
                    ? 'Chủ thương hiệu'
                    : 'Quản lý chi nhánh',
              ),
              _Line(
                'Hình thức',
                slip.payoutMethodText,
                hint:
                    slip.payoutMethod == 'BankTransfer' && slip.bankName != null
                    ? '${slip.bankName} ${slip.bankAccountHint ?? ''}'.trim()
                    : null,
              ),
              if (slip.paidAt != null)
                _Line('Thời điểm chuyển', mainTime(slip.paidAt!)),
              _Line(
                'Bạn xác nhận đã nhận',
                slip.receivedAt == null
                    ? 'Chưa xác nhận'
                    : mainTime(slip.receivedAt!),
                green: slip.receivedAt != null,
              ),
              if (slip.payoutReference != null)
                _Line('Mã giao dịch', slip.payoutReference!),
            ],
          ],
        ),
        const SizedBox(height: 10),
        _Panel(
          title: 'Khoản thu nhập',
          count: slip.income.length,
          children: [
            for (final p in slip.income)
              _Line(p.label, formatVnd(p.amount), hint: hint(p)),
          ],
        ),
        if (slip.deductions.isNotEmpty) ...[
          const SizedBox(height: 10),
          _Panel(
            title: 'Khoản khấu trừ',
            count: slip.deductions.length,
            children: [
              for (final p in slip.deductions)
                _Line(p.label, '−${formatVnd(p.amount)}', red: true),
            ],
          ),
        ],
        if (!slip.managers) ...[
          const SizedBox(height: 10),
          _Panel(
            title: 'Thông tin lương',
            children: [
              _Line('Kỳ lương', slip.periodStatusText),
              _Line(
                'Ngày công hưởng lương',
                '${slip.days}',
                hint: slip.paidLeaveDays > 0
                    ? 'Gồm ${slip.paidLeaveDays} ngày phép có lương'
                    : null,
              ),
              _Line(
                'Giờ làm · ca thay',
                '${payHours(slip.regularHours)} · ${payHours(slip.replacementHours)}',
              ),
            ],
          ),
        ],
      ],
    );
  }
}

/// One cell of the "income − deductions − advance = net" strip.
class _Sum extends StatelessWidget {
  const _Sum({
    required this.label,
    required this.amount,
    this.sign = '',
    this.red = false,
    this.green = false,
  });
  final String label, sign;
  final int amount;
  final bool red, green;

  @override
  Widget build(BuildContext context) => Container(
    width: 168,
    padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
    decoration: BoxDecoration(
      color: AppColors.surfaceContainer,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          sign.isEmpty ? label : '$sign $label',
          style: const TextStyle(
            fontSize: 12,
            color: AppColors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            formatVnd(amount),
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: red
                  ? AppColors.error
                  : green
                  ? AppColors.tertiary
                  : AppColors.onSurface,
            ),
          ),
        ),
      ],
    ),
  );
}

class _Panel extends StatelessWidget {
  const _Panel({required this.title, required this.children, this.count});
  final String title;
  final int? count;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
    decoration: BoxDecoration(
      color: AppColors.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: AppColors.outlineVariant),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
            ),
            if (count != null) ...[
              const SizedBox(width: 8),
              DesktopChip('$count'),
            ],
          ],
        ),
        const SizedBox(height: 4),
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) const Divider(height: 1, color: AppColors.outlineVariant),
          children[i],
        ],
      ],
    ),
  );
}

class _Line extends StatelessWidget {
  const _Line(
    this.label,
    this.value, {
    this.hint,
    this.strong = false,
    this.red = false,
    this.green = false,
  });
  final String label, value;
  final String? hint;
  final bool strong, red, green;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontWeight: strong ? FontWeight.w700 : FontWeight.w400,
                  color: strong
                      ? AppColors.onSurface
                      : AppColors.onSurfaceVariant,
                ),
              ),
              if (hint != null)
                Text(
                  hint!,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Text(
          value,
          textAlign: TextAlign.right,
          style: TextStyle(
            fontWeight: strong ? FontWeight.w800 : FontWeight.w600,
            color: red
                ? AppColors.error
                : green
                ? AppColors.tertiary
                : AppColors.onSurface,
          ),
        ),
      ],
    ),
  );
}

/// Adds, changes or clears the salary account. The employee types it; the app only checks it as the Backend will.
class _AccountDialog extends StatefulWidget {
  const _AccountDialog({required this.controller});
  final DesktopPayslipsController controller;

  @override
  State<_AccountDialog> createState() => _AccountDialogState();
}

class _AccountDialogState extends State<_AccountDialog> {
  late final _bank = TextEditingController(
    text: widget.controller.account?.bankName ?? '',
  );
  late final _number = TextEditingController(
    text: widget.controller.account?.accountNumber ?? '',
  );
  late final _name = TextEditingController(
    text: widget.controller.account?.accountName ?? '',
  );
  String? _problem;
  bool _saving = false;

  @override
  void dispose() {
    _bank.dispose();
    _number.dispose();
    _name.dispose();
    super.dispose();
  }

  String? _clean(String s) => s.trim().isEmpty ? null : s.trim();

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _problem = null;
    });
    final problem = await widget.controller.saveAccount(
      PayAccount(
        bankName: _clean(_bank.text),
        accountNumber: _clean(_number.text),
        accountName: _clean(_name.text)?.toUpperCase(),
      ),
    );
    if (!mounted) return;
    if (problem == null) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _saving = false;
      _problem = problem;
    });
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Tài khoản nhận lương'),
    content: SizedBox(
      width: 420,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Tài khoản được lấy khi Quản lý chốt kỳ lương; kỳ đã chốt giữ thông tin cũ. Để trống cả ba ô để xóa.',
            style: TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant),
          ),
          if (_problem != null) ...[
            const SizedBox(height: 10),
            DesktopBanner(
              key: const Key('pay-account-problem'),
              message: _problem!,
              isError: true,
            ),
          ],
          const SizedBox(height: 12),
          TextField(
            key: const Key('pay-bank'),
            controller: _bank,
            maxLength: 50,
            decoration: const InputDecoration(
              labelText: 'Ngân hàng',
              hintText: 'VD: VCB, MB, Techcombank',
              counterText: '',
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            key: const Key('pay-number'),
            controller: _number,
            maxLength: 30,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Số tài khoản',
              counterText: '',
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            key: const Key('pay-name'),
            controller: _name,
            maxLength: 100,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(
              labelText: 'Tên chủ tài khoản',
              helperText: 'Viết đúng như trên thẻ, không dấu.',
              counterText: '',
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: _saving ? null : () => Navigator.of(context).pop(),
        child: const Text('Hủy'),
      ),
      FilledButton(
        key: const Key('pay-save'),
        onPressed: _saving ? null : _save,
        child: const Text('Lưu tài khoản'),
      ),
    ],
  );
}
