import 'package:flutter/material.dart';
import '../models/main_operations.dart';
import '../repositories/main_cashier_shift_repository.dart';
import '../widgets/billing/cashier_shift_money_form.dart';
import '../widgets/billing/cashier_shift_summary.dart';
import '../utils/display_formatters.dart';
import '../services/main_backend_client.dart';

class MainCashierShiftScreen extends StatefulWidget {
  const MainCashierShiftScreen({
    required this.repository,
    required this.branchName,
    super.key,
  });
  final MainCashierShiftRepository repository;
  final String branchName;
  @override
  State<MainCashierShiftScreen> createState() => _ShiftScreenState();
}

class _ShiftScreenState extends State<MainCashierShiftScreen> {
  List<JsonObject> _shifts = [];
  JsonObject? _selected;
  String? _error, _status;
  DateTime? _from;
  bool _busy = false;
  MainCashierShiftRepository get repo => widget.repository;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = repo.uncertain
              ? 'Chưa rõ kết quả. Không tạo yêu cầu mới; kiểm tra hoặc gửi lại đúng yêu cầu cũ.'
              : error is MainBackendException
              ? switch (error.statusCode) {
                  400 || 422 =>
                    'Kiểm tra số tiền và ghi chú chênh lệch rồi tải lại ca.',
                  403 => 'Tài khoản chưa có quyền thực hiện thao tác ca này.',
                  409 =>
                    'Ca đã thay đổi hoặc đã có ca đang mở. Tải lại trước khi tiếp tục.',
                  503 => 'Hệ thống chưa bật quản lý ca thu ngân.',
                  _ =>
                    'Chưa tải được ca thu ngân. Kiểm tra kết nối rồi thử lại.',
                }
              : 'Chưa tải được ca thu ngân. Kiểm tra kết nối rồi thử lại.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _read() async {
    final rows = await repo.shifts(status: _status, from: _from);
    if (mounted) {
      setState(() {
        _shifts = rows;
        _selected =
            rows.where((s) => s['id'] == _selected?['id']).firstOrNull ??
            rows
                .where(
                  (s) =>
                      s['cashierId'] == repo.identity.user?.id &&
                      s['status'] == 'OPEN',
                )
                .firstOrNull;
      });
    }
  }

  Future<void> _load() => _run(_read);
  Future<void> _money(bool closing) => _run(() async {
    final shift = closing
        ? await repo.detail(_selected!['id'] as String)
        : null;
    if (!mounted || closing && shift?['canClose'] != true) return;
    final input = await showModalBottomSheet<(int, String)>(
      context: context,
      isScrollControlled: true,
      builder: (_) => CashierShiftMoneyForm(
        closing: closing,
        expected: shift?['expectedCash'] == null
            ? null
            : wholeVnd(shift!['expectedCash']),
      ),
    );
    if (input == null) return;
    final row = closing
        ? await repo.close(shift!, input.$1, input.$2)
        : await repo.open(input.$1, input.$2);
    if (mounted) setState(() => _selected = row);
    await _read();
  });
  Future<void> _rows(bool branch) => _run(() async {
    final result = branch ? await repo.collections() : null;
    final rows = branch
        ? jsonObjects(result!['rows'])
        : await repo.transactions(_selected!['id'] as String);
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => FractionallySizedBox(
        heightFactor: .85,
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                branch
                    ? 'Khoản thu xác nhận · Chi nhánh'
                    : 'Giao dịch trong ca',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              if (result != null) ...[
                Text(
                  'Tiền mặt: ${formatVnd(wholeVnd(result['cashCollected']))}',
                ),
                Text(
                  'QR xác nhận: ${formatVnd(wholeVnd(result['qrCollected']))}',
                ),
                const Text(
                  'Khoản thu không phải doanh thu thuần. QR PENDING không được cộng. Refund chưa phân bổ vào ca.',
                ),
              ],
              for (final r in rows)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    '${r['billId'] == null ? 'Đơn hàng' : 'Bill phiên bàn'} · ${r['reference']}',
                  ),
                  subtitle: Text(
                    '${r['method'] == 'Cash' ? 'Tiền mặt' : 'Thanh toán trực tuyến'} · ${r['paidAtUtc']}\nThu ngân: ${r['cashierName'] ?? 'Chưa xác minh tên'}\n${r['recovered'] == true ? 'Phục hồi đối soát, không gán ca cũ' : 'Đã xác nhận'}',
                  ),
                  trailing: Text(formatVnd(wholeVnd(r['amount']))),
                ),
              if (rows.isEmpty) const Text('Chưa có giao dịch đã xác nhận.'),
              if (result?['hasMore'] == true || rows.length == 100)
                const Text(
                  'Hiển thị tối đa 100 giao dịch gần nhất trong phạm vi tra cứu.',
                ),
            ],
          ),
        ),
      ),
    );
  });
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Ca thu ngân'),
      actions: [
        IconButton(
          tooltip: 'Tải lại ca',
          onPressed: _busy ? null : _load,
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(widget.branchName, style: Theme.of(context).textTheme.titleLarge),
        Text(repo.identity.user?.fullName ?? 'Chưa đăng nhập'),
        if (_busy) const LinearProgressIndicator(),
        if (_error != null)
          Text(
            _error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        if (repo.uncertain)
          OutlinedButton(
            onPressed: _busy
                ? null
                : () => _run(() async {
                    final row = await repo.retry();
                    if (mounted) setState(() => _selected = row);
                    await _read();
                  }),
            child: const Text('Gửi lại yêu cầu cũ'),
          ),
        if (_selected case final shift?) ...[
          CashierShiftSummary(
            shift: shift,
            cashierName:
                shift['cashierName'] as String? ??
                (shift['cashierId'] == repo.identity.user?.id
                    ? repo.identity.user!.fullName
                    : 'Chưa xác minh tên'),
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton(
                onPressed: _busy ? null : () => _rows(false),
                child: const Text('Xem giao dịch'),
              ),
              if (shift['status'] == 'OPEN' &&
                  shift['cashierId'] == repo.identity.user?.id)
                FilledButton(
                  onPressed:
                      _busy ||
                          _error != null ||
                          repo.uncertain ||
                          shift['canClose'] != true
                      ? null
                      : () => _money(true),
                  child: const Text('Kết ca / Đối soát'),
                ),
            ],
          ),
        ] else
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Text('Chưa có ca thu ngân đang mở'),
          ),
        if (!_shifts.any(
          (s) =>
              s['cashierId'] == repo.identity.user?.id && s['status'] == 'OPEN',
        ))
          FilledButton(
            onPressed: _busy || _error != null || repo.uncertain
                ? null
                : () => _money(false),
            child: const Text('Mở ca'),
          ),
        OutlinedButton(
          onPressed: _busy ? null : () => _rows(true),
          child: const Text('Khoản thu Cash / QR chi nhánh'),
        ),
        const SizedBox(height: 16),
        Text('Lịch sử ca', style: Theme.of(context).textTheme.titleMedium),
        Wrap(
          spacing: 8,
          children: [
            for (final value in [null, 'OPEN', 'CLOSED'])
              ChoiceChip(
                label: Text(
                  value == null
                      ? 'Tất cả'
                      : value == 'OPEN'
                      ? 'Đang mở'
                      : 'Đã kết ca',
                ),
                selected: _status == value,
                onSelected: _busy
                    ? null
                    : (_) {
                        setState(() => _status = value);
                        _load();
                      },
              ),
            TextButton(
              onPressed: _busy
                  ? null
                  : () async {
                      final day = await showDatePicker(
                        context: context,
                        firstDate: DateTime(2020),
                        lastDate: DateTime.now(),
                        initialDate: _from ?? DateTime.now(),
                      );
                      if (day != null) {
                        setState(() => _from = day);
                        _load();
                      }
                    },
              child: const Text('Từ ngày'),
            ),
          ],
        ),
        for (final s in _shifts)
          Card(
            child: ListTile(
              title: Text(
                '${s['code']} · ${s['status'] == 'OPEN' ? 'Đang mở' : 'Đã kết ca'}',
              ),
              subtitle: Text(
                '${s['openedAtUtc']}\nThu ngân: ${s['cashierName'] ?? 'Chưa xác minh tên'}\nTiền mặt: ${formatVnd(wholeVnd(s['cashCollected']))} · QR: chưa phân bổ\nChênh lệch: ${s['difference'] is num ? formatVnd((s['difference'] as num).toInt()) : 'Chưa kiểm đếm'}',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: _busy
                  ? null
                  : () => _run(() async {
                      final row = await repo.detail(s['id'] as String);
                      if (mounted) setState(() => _selected = row);
                    }),
            ),
          ),
        if (_shifts.length == 100)
          const Text(
            'Hiển thị tối đa 100 ca gần nhất; chọn ngày/trạng thái để thu hẹp.',
          ),
      ],
    ),
  );
}
