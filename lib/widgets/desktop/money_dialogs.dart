import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import 'package:qr_flutter/qr_flutter.dart';

/// Largest cash amount the Backend accepts in one command.
const maxCashVnd = 100000000;

int? _vnd(String text) => text.isEmpty ? null : int.tryParse(text);

/// Asks how much cash the customer handed over for a bill of [total]. Returns the amount, or null when the cashier backs out. The amount
/// must cover the bill, and the cashier must tick that the money was received; neither Enter nor Escape confirms anything.
Future<int?> showCashCollectDialog(
  BuildContext context, {
  required int total,
}) => showDialog<int>(
  context: context,
  builder: (_) => _CashCollectDialog(total: total),
);

class _CashCollectDialog extends StatefulWidget {
  const _CashCollectDialog({required this.total});
  final int total;

  @override
  State<_CashCollectDialog> createState() => _CashCollectDialogState();
}

class _CashCollectDialogState extends State<_CashCollectDialog> {
  late final TextEditingController _tendered = TextEditingController(
    text: '${widget.total}',
  );
  bool _received = false;

  @override
  void dispose() {
    _tendered.dispose();
    super.dispose();
  }

  int? get _amount => _vnd(_tendered.text);
  bool get _valid =>
      _received &&
      _amount != null &&
      _amount! >= widget.total &&
      _amount! <= maxCashVnd;

  @override
  Widget build(BuildContext context) {
    final amount = _amount;
    final change = amount == null ? null : amount - widget.total;
    return AlertDialog(
      title: const Text('Thu tiền mặt'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(child: Text('Số tiền cần thu')),
                Text(
                  formatVnd(widget.total),
                  key: const Key('cash-total'),
                  style: const TextStyle(
                    fontFamily: 'SpaceGrotesk',
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('cash-tendered'),
              controller: _tendered,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'Khách đưa (đồng)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              amount == null
                  ? 'Nhập số tiền khách đưa.'
                  : amount < widget.total
                  ? 'Chưa đủ: còn thiếu ${formatVnd(widget.total - amount)}.'
                  : amount > maxCashVnd
                  ? 'Tối đa ${formatVnd(maxCashVnd)} mỗi lần.'
                  : 'Tiền thối: ${formatVnd(change)}',
              key: const Key('cash-change'),
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: _valid || (amount != null && amount >= widget.total)
                    ? AppColors.tertiary
                    : AppColors.error,
              ),
            ),
            const SizedBox(height: 8),
            CheckboxListTile(
              key: const Key('cash-received'),
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _received,
              onChanged: (v) => setState(() => _received = v == true),
              title: const Text('Tôi đã nhận đủ tiền mặt từ khách'),
            ),
            const Text(
              'Bấm xác nhận sẽ ghi nhận thanh toán trên hệ thống. Không thể hoàn tác trong ứng dụng này.',
              style: TextStyle(fontSize: 12, color: AppColors.outline),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Quay lại'),
        ),
        FilledButton(
          key: const Key('cash-confirm'),
          onPressed: _valid ? () => Navigator.pop(context, _amount) : null,
          child: const Text('Xác nhận đã thu'),
        ),
      ],
    );
  }
}

/// Opening cash and an optional note for a new shift.
Future<({int cash, String note})?> showOpenShiftDialog(BuildContext context) =>
    showDialog<({int cash, String note})>(
      context: context,
      builder: (_) => const _ShiftDialog(
        title: 'Mở ca thu ngân',
        cashLabel: 'Tiền đầu ca trong két (đồng)',
        action: 'Mở ca',
      ),
    );

/// The counted cash and an optional note to close [expected] cash in the drawer.
Future<({int cash, String note})?> showCloseShiftDialog(
  BuildContext context, {
  required int expected,
}) => showDialog<({int cash, String note})>(
  context: context,
  builder: (_) => _ShiftDialog(
    title: 'Kết ca thu ngân',
    cashLabel: 'Tiền mặt kiểm đếm trong két (đồng)',
    action: 'Kết ca',
    expected: expected,
  ),
);

class _ShiftDialog extends StatefulWidget {
  const _ShiftDialog({
    required this.title,
    required this.cashLabel,
    required this.action,
    this.expected,
  });
  final String title, cashLabel, action;

  /// Set when closing: the Backend's expected cash, shown next to the counted amount.
  final int? expected;

  @override
  State<_ShiftDialog> createState() => _ShiftDialogState();
}

class _ShiftDialogState extends State<_ShiftDialog> {
  final _cash = TextEditingController();
  final _note = TextEditingController();

  @override
  void dispose() {
    _cash.dispose();
    _note.dispose();
    super.dispose();
  }

  int? get _amount => _vnd(_cash.text);
  bool get _valid => _amount != null && _amount! <= maxCashVnd;

  @override
  Widget build(BuildContext context) {
    final expected = widget.expected;
    final amount = _amount;
    return AlertDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (expected != null) ...[
              Row(
                children: [
                  const Expanded(child: Text('Tiền mặt dự kiến')),
                  Text(
                    formatVnd(expected),
                    key: const Key('shift-expected'),
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ],
              ),
              const SizedBox(height: 12),
            ],
            TextField(
              key: const Key('shift-cash'),
              controller: _cash,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: widget.cashLabel,
                border: const OutlineInputBorder(),
              ),
            ),
            if (expected != null && amount != null) ...[
              const SizedBox(height: 8),
              Text(
                amount == expected
                    ? 'Khớp với số dự kiến.'
                    : 'Chênh lệch ${amount > expected ? '+' : '-'}${formatVnd((amount - expected).abs())} so với dự kiến. Hệ thống ghi nhận chênh lệch này.',
                key: const Key('shift-difference'),
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: amount == expected
                      ? AppColors.tertiary
                      : AppColors.error,
                ),
              ),
            ],
            const SizedBox(height: 12),
            TextField(
              key: const Key('shift-note'),
              controller: _note,
              maxLength: 200,
              decoration: const InputDecoration(
                labelText: 'Ghi chú (không bắt buộc)',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Quay lại'),
        ),
        FilledButton(
          key: const Key('shift-confirm'),
          onPressed: _valid
              ? () => Navigator.pop(context, (cash: _amount!, note: _note.text))
              : null,
          child: Text(widget.action),
        ),
      ],
    );
  }
}

/// Confirms that a bank transfer arrived. The cashier must have seen the money in the bank app: the dialog shows the amount to look for,
/// the branch's fixed bank QR with the transfer content when the Backend offers one (the customer types the amount), asks for the amount
/// received and an explicit tick. Returns the amount, or null when the cashier backs out; neither Enter nor Escape confirms.
Future<int?> showTransferConfirmDialog(
  BuildContext context, {
  required int total,
  String? qr,
  String? content,
}) => showDialog<int>(
  context: context,
  builder: (_) => _TransferDialog(total: total, qr: qr, content: content),
);

class _TransferDialog extends StatefulWidget {
  const _TransferDialog({required this.total, this.qr, this.content});
  final int total;
  final String? qr, content;

  @override
  State<_TransferDialog> createState() => _TransferDialogState();
}

class _TransferDialogState extends State<_TransferDialog> {
  late final TextEditingController _received = TextEditingController(
    text: '${widget.total}',
  );
  bool _seen = false;

  @override
  void dispose() {
    _received.dispose();
    super.dispose();
  }

  int? get _amount => _vnd(_received.text);
  bool get _valid =>
      _seen &&
      _amount != null &&
      _amount! >= widget.total &&
      _amount! <= maxCashVnd;

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Xác nhận chuyển khoản'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(child: Text('Số tiền cần nhận')),
              Text(
                formatVnd(widget.total),
                key: const Key('transfer-total'),
                style: const TextStyle(
                  fontFamily: 'SpaceGrotesk',
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          if (widget.qr != null) ...[
            const SizedBox(height: 12),
            Center(
              // A fixed box with the QR drawn directly: a dialog measures its content, and a layout-dependent child cannot be measured.
              child: SizedBox(
                width: 200,
                height: 200,
                child: QrImageView(
                  data: widget.qr!,
                  size: 200,
                  backgroundColor: Colors.white,
                  semanticsLabel: 'QR tài khoản nhận tiền của chi nhánh',
                ),
              ),
            ),
            if (widget.content != null)
              Center(
                child: Text(
                  'Nội dung: ${widget.content}',
                  key: const Key('transfer-content'),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            const Text(
              'QR cố định không có số tiền: khách tự nhập số tiền và nội dung.',
              style: TextStyle(fontSize: 12, color: AppColors.outline),
            ),
          ] else
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                'Chưa có QR tài khoản của chi nhánh. Khách chuyển theo thông tin đã đưa.',
                style: TextStyle(fontSize: 12, color: AppColors.outline),
              ),
            ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('transfer-received'),
            controller: _received,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              labelText: 'Số tiền đã vào tài khoản (đồng)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _amount == null
                ? 'Nhập số tiền đã nhận.'
                : _amount! < widget.total
                ? 'Chưa đủ: còn thiếu ${formatVnd(widget.total - _amount!)}.'
                : 'Đủ số tiền.',
            key: const Key('transfer-check'),
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: _amount != null && _amount! >= widget.total
                  ? AppColors.tertiary
                  : AppColors.error,
            ),
          ),
          CheckboxListTile(
            key: const Key('transfer-seen'),
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: _seen,
            onChanged: (v) => setState(() => _seen = v == true),
            title: const Text(
              'Tôi đã thấy đủ tiền vào tài khoản trong app ngân hàng',
            ),
          ),
          const Text(
            'Chỉ xác nhận khi tiền đã về. Bấm xác nhận sẽ ghi nhận thanh toán trên hệ thống.',
            style: TextStyle(fontSize: 12, color: AppColors.outline),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Quay lại'),
      ),
      FilledButton(
        key: const Key('transfer-confirm'),
        onPressed: _valid ? () => Navigator.pop(context, _amount) : null,
        child: const Text('Xác nhận đã nhận'),
      ),
    ],
  );
}
