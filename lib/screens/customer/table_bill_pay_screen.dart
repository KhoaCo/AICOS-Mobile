import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../controllers/customer/customer_hub.dart';
import '../../models/customer/customer_models.dart';
import '../../models/customer/pickup_models.dart';
import '../../repositories/customer/main_table_bill_repository.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import '../../widgets/customer/customer_state_views.dart';

/// The payment card under the table bill: call staff (cash or transfer) or pay the whole bill online, as on the website's table menu.
class TableBillPayCard extends StatefulWidget {
  const TableBillPayCard({required this.hub, super.key});
  final CustomerHub hub;

  @override
  State<TableBillPayCard> createState() => _TableBillPayCardState();
}

class _TableBillPayCardState extends State<TableBillPayCard> {
  var _busy = false;

  Future<void> _callCash() async {
    final session = widget.hub.context.session;
    if (session == null || _busy) return;
    setState(() => _busy = true);
    try {
      await widget.hub.tableBill!.requestBill(session.id, transfer: false);
      if (mounted) {
        showCustomerMessage(
          context,
          'Đã gọi thanh toán. Nhân viên sẽ đến bàn ${session.tableCode} thu tiền.',
        );
      }
    } on CustomerApiException catch (e) {
      if (mounted) showCustomerMessage(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Container(
    key: const ValueKey('table-pay-card'),
    margin: const EdgeInsets.only(top: 10),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: AppColors.outlineVariant),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Thanh toán',
          style: TextStyle(
            color: AppColors.primary,
            fontSize: 16,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Chuyển khoản cả bill bằng mã QR ngay trên điện thoại, hoặc gọi nhân viên đến bàn thu tiền mặt.',
          style: TextStyle(color: AppColors.onSurfaceVariant, fontSize: 12),
        ),
        const SizedBox(height: 10),
        FilledButton.icon(
          key: const ValueKey('table-pay-online'),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
          onPressed: _busy
              ? null
              : () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => TableBillPayScreen(hub: widget.hub),
                  ),
                ),
          icon: const Icon(Icons.qr_code_2),
          label: const Text('Thanh toán online cả bill'),
        ),
        const SizedBox(height: 8),
        // A bank transfer is the online pay above (payOS QR); only cash needs a staff member at the table.
        OutlinedButton(
          key: const ValueKey('table-call-cash'),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(48),
          ),
          onPressed: _busy ? null : _callCash,
          child: const Text('Gọi trả tiền mặt'),
        ),
      ],
    ),
  );
}

/// Pays every unpaid order of the table online: one QR per order (the server keeps payments per order), each with "Kiểm tra".
class TableBillPayScreen extends StatefulWidget {
  const TableBillPayScreen({required this.hub, super.key});
  final CustomerHub hub;

  @override
  State<TableBillPayScreen> createState() => _TableBillPayScreenState();
}

class _TableBillPayScreenState extends State<TableBillPayScreen> {
  List<TablePayMethod>? _methods;
  String? _provider;
  List<TableCharge>? _charges;
  String? _error;
  var _busy = false;
  final _checking = <String>{};

  MainTableBillRepository get _repo => widget.hub.tableBill!;
  String? get _sessionId => widget.hub.context.session?.id;

  @override
  void initState() {
    super.initState();
    _loadMethods();
  }

  Future<void> _loadMethods() async {
    final id = _sessionId;
    if (id == null) return;
    setState(() {
      _error = null;
      _methods = null;
    });
    try {
      final list = await _repo.methods(id);
      if (!mounted) return;
      setState(() => _methods = list);
      if (list.length == 1) await _start(list.first.code);
    } on CustomerApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _start(String provider) async {
    final id = _sessionId;
    if (id == null || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
      _provider = provider;
    });
    try {
      final charges = await _repo.payAll(id, provider);
      if (mounted) setState(() => _charges = charges);
    } on CustomerApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _check(int index) async {
    final id = _sessionId, provider = _provider, charges = _charges;
    if (id == null || provider == null || charges == null) return;
    final key = charges[index].attempt.paymentId ?? '$index';
    setState(() => _checking.add(key));
    try {
      final next = await _repo.check(id, charges[index], provider);
      if (!mounted) return;
      setState(() => _charges = [...charges]..[index] = next);
      if (_charges!.every(
        (c) => c.attempt.state == PickupAttemptState.confirmed,
      )) {
        await widget.hub.orders.refresh();
        if (mounted) showCustomerMessage(context, 'Bàn đã thanh toán xong.');
      }
    } on CustomerApiException catch (e) {
      if (mounted) showCustomerMessage(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _checking.remove(key));
    }
  }

  Future<void> _cancel(int index) async {
    final id = _sessionId, provider = _provider, charges = _charges;
    if (id == null || provider == null || charges == null) return;
    final key = charges[index].attempt.paymentId ?? '$index';
    setState(() => _checking.add(key));
    try {
      final next = await _repo.cancel(id, charges[index], provider);
      if (!mounted) return;
      setState(() => _charges = [...charges]..[index] = next);
      showCustomerMessage(context, 'Đã hủy thanh toán.');
    } on CustomerApiException catch (e) {
      if (mounted) showCustomerMessage(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _checking.remove(key));
    }
  }

  @override
  Widget build(BuildContext context) {
    final methods = _methods, charges = _charges;
    final session = widget.hub.context.session;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          session == null
              ? 'Thanh toán'
              : 'Thanh toán bàn ${session.tableCode}',
        ),
      ),
      body: SafeArea(
        child: session == null
            ? const CustomerEmptyView(
                icon: Icons.table_restaurant,
                title: 'Chưa ở bàn nào',
                message: 'Quét QR trên bàn để thanh toán bill của bàn.',
              )
            : _error != null && charges == null
            ? CustomerErrorView(
                message: _error!,
                onRetry: methods == null || _provider == null
                    ? _loadMethods
                    : () => _start(_provider!),
              )
            : methods == null || _busy
            ? const CustomerLoadingView(label: 'Đang chuẩn bị thanh toán…')
            : charges == null
            ? _methodList(methods)
            : _chargeList(charges),
      ),
    );
  }

  Widget _methodList(List<TablePayMethod> methods) => methods.isEmpty
      ? const CustomerEmptyView(
          icon: Icons.credit_card_off_outlined,
          title: 'Chưa có thanh toán online',
          message:
              'Chi nhánh chưa bật thanh toán online. Hãy gọi nhân viên để trả tiền mặt hoặc chuyển khoản.',
        )
      : ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'Chọn cách thanh toán',
              style: TextStyle(
                color: AppColors.primary,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            for (final m in methods)
              Card(
                elevation: 0,
                color: Colors.white,
                child: ListTile(
                  key: ValueKey('table-pay-method-${m.code}'),
                  leading: const Icon(Icons.account_balance_outlined),
                  title: Text(m.name),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _start(m.code),
                ),
              ),
          ],
        );

  Widget _chargeList(List<TableCharge> charges) {
    if (charges.isEmpty) {
      return const CustomerEmptyView(
        icon: Icons.check_circle_outline,
        title: 'Không còn gì cần trả',
        message: 'Mọi đơn của bàn đã được thanh toán.',
      );
    }
    final total = charges.fold(0, (sum, c) => sum + c.attempt.amount);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Tổng cần trả ${formatVnd(total)} · ${charges.length} đơn',
          key: const ValueKey('table-pay-total'),
          style: const TextStyle(
            color: AppColors.primary,
            fontSize: 16,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Mỗi đơn có một mã QR riêng. Quét bằng ứng dụng ngân hàng, rồi bấm Kiểm tra thanh toán.',
          style: TextStyle(color: AppColors.onSurfaceVariant, fontSize: 12),
        ),
        const SizedBox(height: 10),
        for (var i = 0; i < charges.length; i++) _chargeCard(i, charges[i]),
      ],
    );
  }

  Widget _chargeCard(int index, TableCharge charge) {
    final a = charge.attempt;
    final done = a.state == PickupAttemptState.confirmed;
    final failed =
        a.state == PickupAttemptState.failed ||
        a.state == PickupAttemptState.cancelled;
    final checking = _checking.contains(a.paymentId ?? '$index');
    return Card(
      key: ValueKey('table-charge-$index'),
      elevation: 0,
      color: Colors.white,
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Đơn ${charge.orderCode}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                Text(
                  formatVnd(a.amount),
                  style: const TextStyle(
                    fontFamily: 'SpaceGrotesk',
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (done)
              const Text(
                'Đã thanh toán',
                style: TextStyle(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w800,
                ),
              )
            else if (failed)
              const Text(
                'Giao dịch không thành công hoặc đã hết hạn. Mở lại màn này để tạo mã mới.',
                style: TextStyle(color: AppColors.error, fontSize: 12),
              )
            else ...[
              if (a.qrContent != null)
                Center(
                  child: QrImageView(
                    data: a.qrContent!,
                    size: 220,
                    backgroundColor: Colors.white,
                  ),
                ),
              if (a.qrContent == null && a.paymentUrl != null)
                TextButton.icon(
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: a.paymentUrl!));
                    if (mounted) {
                      showCustomerMessage(
                        context,
                        'Đã sao chép liên kết thanh toán.',
                      );
                    }
                  },
                  icon: const Icon(Icons.link),
                  label: const Text('Sao chép liên kết thanh toán'),
                ),
              if (a.testOnly)
                const Text(
                  'Mã thử nghiệm, không phải thanh toán thật.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.outline, fontSize: 11),
                ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                key: ValueKey('table-charge-check-$index'),
                onPressed: checking ? null : () => _check(index),
                icon: const Icon(Icons.refresh),
                label: Text(
                  checking ? 'Đang kiểm tra…' : 'Kiểm tra thanh toán',
                ),
              ),
              TextButton.icon(
                key: ValueKey('table-charge-cancel-$index'),
                onPressed: checking ? null : () => _cancel(index),
                icon: const Icon(Icons.close),
                label: const Text('Hủy thanh toán'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
