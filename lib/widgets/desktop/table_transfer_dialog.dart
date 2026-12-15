import 'package:flutter/material.dart';

import '../../desktop/desktop_cashier_controller.dart';
import '../../desktop/desktop_table_transfer_controller.dart';
import '../../models/main_operations.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import 'desktop_state_views.dart';

/// Opens "Chuyển bàn" for the table: the free tables to move the session to, then a check of the move when no answer came. The table
/// the session went to is selected afterwards.
Future<void> showTableTransferDialog(
  BuildContext context,
  DesktopCashierController cashier,
  MainDiningTable table,
) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  final moved = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _TransferDialog(controller: cashier.transfer, table: table),
  );
  if (moved == true) {
    messenger?.showSnackBar(
      SnackBar(content: Text(cashier.transfer.notice ?? 'Đã chuyển bàn.')),
    );
  }
}

class _TransferDialog extends StatefulWidget {
  const _TransferDialog({required this.controller, required this.table});
  final DesktopTableTransferController controller;
  final MainDiningTable table;

  @override
  State<_TransferDialog> createState() => _TransferDialogState();
}

class _TransferDialogState extends State<_TransferDialog> {
  MainDiningTable? _target;

  /// Null while choosing; [TransferStep.verify] or [TransferStep.syncing] once only a check of the same move is possible.
  late TransferStep? _step = widget.controller.pendingFor(widget.table) == null
      ? null
      : TransferStep.verify;

  DesktopTableTransferController get c => widget.controller;

  @override
  void initState() {
    super.initState();
    c.forgetMessages();
  }

  Future<void> _move() async {
    final target = _target;
    if (target == null) return;
    await _finish(await c.start(widget.table, target));
  }

  Future<void> _check() async => _finish(await c.verify(widget.table));

  Future<void> _finish(TransferStep step) async {
    if (!mounted) return;
    if (step == TransferStep.done) {
      Navigator.pop(context, true);
      return;
    }
    setState(() {
      _step = step == TransferStep.failed
          ? (c.pendingFor(widget.table) == null ? null : TransferStep.verify)
          : step;
      // A table somebody has just taken is no longer offered.
      if (_target != null && !c.targetsFor(widget.table).contains(_target)) {
        _target = null;
      }
    });
  }

  Future<void> _history() => showDialog<void>(
    context: context,
    builder: (_) => _HistoryDialog(controller: c, table: widget.table),
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: c,
    builder: (context, _) {
      final checking = _step != null;
      final targets = c.targetsFor(widget.table);
      final byArea = [
        for (final area in c.cashier.areas)
          (
            name: area.name,
            tables: [
              for (final t in area.tables)
                if (targets.any((x) => x.id == t.id)) t,
            ],
          ),
      ].where((a) => a.tables.isNotEmpty).toList();
      return PopScope(
        canPop: !c.busy,
        child: AlertDialog(
          key: const Key('transfer-dialog'),
          title: Text(
            checking
                ? (_step == TransferStep.syncing
                      ? 'Đang báo sang màn hình pha chế'
                      : 'Chưa xác minh chuyển bàn')
                : 'Chuyển bàn ${widget.table.code}',
          ),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (c.problem != null)
                    DesktopBanner(
                      key: const Key('transfer-problem'),
                      message: c.problem!,
                      isError: _step != TransferStep.syncing,
                    ),
                  if (checking)
                    Text(
                      _step == TransferStep.syncing
                          ? 'Phiên đã nằm ở bàn mới. Món và tiền không đổi, hệ thống đang báo đổi bàn sang màn hình pha chế, không ai phải bấm nhận. Bấm kiểm tra lại sau ít giây; không cần chuyển lại.'
                          : 'Mất phản hồi nên chưa biết phiên đã chuyển hay chưa. Bấm kiểm tra để xem đúng yêu cầu vừa gửi; không tạo đơn hay chuyển sang bàn khác.',
                      key: const Key('transfer-check-note'),
                    )
                  else ...[
                    const Text(
                      'Chuyển nguyên phiên sang một bàn trống cùng chi nhánh. Món, giá tiền và phiếu pha chế đi cùng, không tạo lại đơn.',
                      style: TextStyle(color: AppColors.onSurfaceVariant),
                    ),
                    const SizedBox(height: 12),
                    if (byArea.isEmpty)
                      const Text(
                        'Hiện không có bàn trống để chuyển.',
                        key: Key('transfer-no-target'),
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    for (final area in byArea) ...[
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text(
                          area.name,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final t in area.tables)
                            ChoiceChip(
                              key: Key('transfer-target-${t.code}'),
                              label: Text('${t.code} · ${t.capacity} chỗ'),
                              selected: _target?.id == t.id,
                              onSelected: c.busy
                                  ? null
                                  : (_) => setState(() => _target = t),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (_target != null)
                      Container(
                        key: const Key('transfer-summary'),
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.primaryFixed.withValues(alpha: .5),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          'Chuyển phiên của bàn ${widget.table.code} sang bàn ${_target!.code}. Các lượt chưa thanh toán đi cùng phiên.',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                  ],
                  if (c.busy)
                    const Padding(
                      padding: EdgeInsets.only(top: 10),
                      child: LinearProgressIndicator(),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              key: const Key('transfer-history'),
              onPressed: c.busy ? null : _history,
              child: const Text('Lịch sử chuyển bàn'),
            ),
            TextButton(
              key: const Key('transfer-close'),
              onPressed: c.busy ? null : () => Navigator.pop(context, false),
              child: Text(checking ? 'Đóng' : 'Quay lại'),
            ),
            if (checking)
              FilledButton(
                key: const Key('transfer-verify'),
                onPressed: c.busy ? null : _check,
                child: Text(
                  _step == TransferStep.syncing
                      ? 'Kiểm tra lại'
                      : 'Kiểm tra yêu cầu vừa gửi',
                ),
              )
            else
              FilledButton(
                key: const Key('transfer-confirm'),
                onPressed: c.busy || _target == null ? null : _move,
                child: Text(
                  _target == null
                      ? 'Chuyển bàn'
                      : 'Chuyển sang bàn ${_target!.code}',
                ),
              ),
          ],
        ),
      );
    },
  );
}

/// The moves of the table, with who made them and whether the Bar confirmed each; a move still waiting can be checked here.
class _HistoryDialog extends StatefulWidget {
  const _HistoryDialog({required this.controller, required this.table});
  final DesktopTableTransferController controller;
  final MainDiningTable table;

  @override
  State<_HistoryDialog> createState() => _HistoryDialogState();
}

class _HistoryDialogState extends State<_HistoryDialog> {
  late final Future<List<TransferRecord>> _rows = widget.controller.history(
    widget.table,
  );
  final Set<String> _confirmed = {};
  final Set<String> _checking = {};
  String? _message;

  Future<void> _check(TransferRecord row) async {
    setState(() {
      _checking.add(row.id);
      _message = null;
    });
    try {
      final synced = await widget.controller.isSynced(row.id);
      if (!mounted) return;
      setState(() {
        if (synced) _confirmed.add(row.id);
        _message = synced
            ? null
            : 'Lượt chuyển ${row.from} → ${row.to} vẫn đang báo sang màn hình pha chế.';
      });
    } catch (_) {
      if (mounted) {
        setState(() => _message = 'Chưa kiểm tra được. Thử lại sau ít giây.');
      }
    } finally {
      if (mounted) setState(() => _checking.remove(row.id));
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    key: const Key('transfer-history-dialog'),
    title: Text('Lịch sử chuyển bàn ${widget.table.code}'),
    content: SizedBox(
      width: 520,
      child: FutureBuilder<List<TransferRecord>>(
        future: _rows,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          if (snapshot.hasError) {
            return const Text(
              'Chưa đọc được lịch sử chuyển bàn. Đóng rồi mở lại.',
              key: Key('transfer-history-error'),
            );
          }
          final rows = snapshot.data!;
          if (rows.isEmpty) {
            return const Text(
              'Chưa có lượt chuyển bàn nào.',
              key: Key('transfer-history-empty'),
            );
          }
          return SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_message != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      _message!,
                      style: const TextStyle(color: AppColors.error),
                    ),
                  ),
                for (final row in rows)
                  ListTile(
                    key: Key('transfer-row-${row.id}'),
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(switch (row.kind) {
                      'MERGE' => 'Gộp ${row.from} vào ${row.to}',
                      'MOVE_ORDERS' => 'Chuyển đơn ${row.from} → ${row.to}',
                      'MOVE_ITEMS' => 'Tách món ${row.from} → ${row.to}',
                      _ => '${row.from} → ${row.to}',
                    }, style: const TextStyle(fontWeight: FontWeight.w800)),
                    subtitle: Text(
                      '${row.when == null ? 'Chưa rõ giờ' : mainTime(row.when!)} · ${row.actor}',
                    ),
                    trailing: row.synced || _confirmed.contains(row.id)
                        ? const DesktopChip(
                            'Đã báo xong',
                            color: AppColors.tertiaryFixed,
                            onColor: AppColors.tertiary,
                          )
                        : TextButton(
                            key: Key('transfer-check-${row.id}'),
                            onPressed: _checking.contains(row.id)
                                ? null
                                : () => _check(row),
                            child: Text(
                              _checking.contains(row.id)
                                  ? 'Đang kiểm tra…'
                                  : 'Đang báo pha chế · Kiểm tra',
                            ),
                          ),
                  ),
              ],
            ),
          );
        },
      ),
    ),
    actions: [
      TextButton(
        key: const Key('transfer-history-close'),
        onPressed: () => Navigator.pop(context),
        child: const Text('Đóng'),
      ),
    ],
  );
}
