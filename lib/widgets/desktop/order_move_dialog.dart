import 'package:flutter/material.dart';

import '../../desktop/desktop_cashier_controller.dart';
import '../../desktop/desktop_order_move_controller.dart';
import '../../models/main_operations.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import 'desktop_state_views.dart';

/// Opens "Chuyển đơn sang bàn khác": whole orders of [table] go to another table and get their own bill there.
Future<void> showOrderMoveDialog(
  BuildContext context,
  DesktopCashierController cashier,
  MainDiningTable table,
) async {
  final session = cashier.sessionOf(table);
  if (session == null) return;
  final controller = DesktopOrderMoveController(cashier);
  final messenger = ScaffoldMessenger.maybeOf(context);
  try {
    final moved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _OrderMoveDialog(
        controller: controller,
        table: table,
        session: session,
      ),
    );
    final result = controller.result;
    if (moved == true && result != null) {
      final where = result.openedTarget
          ? 'bàn ${result.tableCode} (đã mở phiên mới)'
          : 'bàn ${result.tableCode}';
      messenger?.showSnackBar(
        SnackBar(
          content: Text(
            result.pending
                ? 'Đã chuyển ${result.orders} đơn sang $where, bill riêng. Hệ thống đang báo sang màn hình pha chế (không ai phải bấm nhận).'
                : 'Đã chuyển ${result.orders} đơn sang $where, bill riêng.',
          ),
        ),
      );
    }
  } finally {
    controller.dispose();
  }
}

class _OrderMoveDialog extends StatefulWidget {
  const _OrderMoveDialog({
    required this.controller,
    required this.table,
    required this.session,
  });
  final DesktopOrderMoveController controller;
  final MainDiningTable table;
  final MainTableSession session;

  @override
  State<_OrderMoveDialog> createState() => _OrderMoveDialogState();
}

class _OrderMoveDialogState extends State<_OrderMoveDialog> {
  DesktopOrderMoveController get c => widget.controller;

  @override
  void initState() {
    super.initState();
    // Reading the tables tells the screens behind the dialog: not while the dialog is being built.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => c.load(widget.session.id),
    );
  }

  Future<void> _move() async {
    if (await c.move(widget.session) && mounted) Navigator.pop(context, true);
  }

  String _items(MainOrder o) => [
    for (final i in o.items)
      '${i['quantity'] ?? '?'}× ${i['productName'] ?? 'Món'}',
  ].join(', ');

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: c,
    builder: (context, _) {
      final code = widget.table.code;
      final orders = c.movable();
      final sessions = c.sessionTargets(widget.session.id);
      final free = c.freeTargets(widget.table);
      final target = c.targetSession?.tableCode ?? c.freeTarget?.code;
      return PopScope(
        canPop: !c.busy,
        child: AlertDialog(
          key: const Key('move-dialog'),
          title: Text('Chuyển đơn của $code sang bàn khác'),
          content: SizedBox(
            width: 560,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (c.busy) const LinearProgressIndicator(),
                  if (c.problem != null)
                    DesktopBanner(
                      key: const Key('move-problem'),
                      message: c.problem!,
                      isError: true,
                    ),
                  const Text(
                    'Chọn các đơn (mỗi lần gọi món là một đơn) cần tách. Đơn giữ nguyên món và giá, sang bàn mới có bill riêng. Phải còn lại ít nhất một đơn ở bàn này.',
                    key: Key('move-note'),
                    style: TextStyle(color: AppColors.onSurfaceVariant),
                  ),
                  const SizedBox(height: 10),
                  if (orders.isEmpty)
                    const Text(
                      'Bàn này chưa có đơn nào chuyển được.',
                      key: Key('move-no-orders'),
                    ),
                  for (final o in orders)
                    CheckboxListTile(
                      key: Key('move-order-${o.code}'),
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      value: c.selected.contains(o.id),
                      onChanged: c.busy ? null : (_) => c.toggle(o.id),
                      title: Text(
                        '${o.code} · ${formatVnd(o.amount)}',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      subtitle: Text(_items(o)),
                    ),
                  const SizedBox(height: 10),
                  if (sessions.isNotEmpty) ...[
                    const Text(
                      'Sang bàn đang có khách:',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final s in sessions)
                          ChoiceChip(
                            key: Key('move-target-${s.tableCode}'),
                            label: Text('${s.tableCode} · ${formatVnd(s.due)}'),
                            selected: c.targetSession?.id == s.id,
                            onSelected: c.busy ? null : (_) => c.pickSession(s),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                  ],
                  const Text(
                    'Hoặc sang bàn trống (mở phiên mới):',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  if (free.isEmpty)
                    const Text(
                      'Không còn bàn trống.',
                      key: Key('move-no-free'),
                    ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final t in free)
                        ChoiceChip(
                          key: Key('move-free-${t.code}'),
                          label: Text('${t.code} · ${t.capacity} chỗ'),
                          selected: c.freeTarget?.id == t.id,
                          onSelected: c.busy ? null : (_) => c.pickFree(t),
                        ),
                    ],
                  ),
                  if (c.selected.isNotEmpty && !c.leavesSomething) ...[
                    const SizedBox(height: 10),
                    const Text(
                      'Phải để lại ít nhất một đơn ở bàn này.',
                      key: Key('move-leave-one'),
                      style: TextStyle(
                        color: AppColors.error,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                  if (c.ready) ...[
                    const SizedBox(height: 10),
                    Text(
                      'Chuyển ${c.selected.length} đơn từ $code sang $target? Hai bàn sẽ có bill riêng.',
                      key: const Key('move-summary'),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              key: const Key('move-close'),
              onPressed: c.busy ? null : () => Navigator.pop(context, false),
              child: const Text('Đóng'),
            ),
            FilledButton(
              key: const Key('move-confirm'),
              onPressed: c.busy || !c.ready ? null : _move,
              child: Text(
                target == null ? 'Chuyển đơn' : 'Chuyển sang $target',
              ),
            ),
          ],
        ),
      );
    },
  );
}
