import 'package:flutter/material.dart';

import '../../desktop/desktop_cashier_controller.dart';
import '../../desktop/desktop_item_move_controller.dart';
import '../../models/main_operations.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import 'desktop_state_views.dart';

/// Opens "Tách món sang bàn khác": served items of [table] go to another table and get their own bill there.
Future<void> showItemMoveDialog(
  BuildContext context,
  DesktopCashierController cashier,
  MainDiningTable table,
) async {
  final session = cashier.sessionOf(table);
  if (session == null) return;
  final controller = DesktopItemMoveController(cashier);
  final messenger = ScaffoldMessenger.maybeOf(context);
  try {
    final moved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _ItemMoveDialog(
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
            'Đã tách ${result.units} ly sang $where, bill riêng.'
            '${result.pending ? ' Phiếu pha chế của món tách đang được tạo (không ai phải bấm nhận).' : ''}',
          ),
        ),
      );
    }
  } finally {
    controller.dispose();
  }
}

class _ItemMoveDialog extends StatefulWidget {
  const _ItemMoveDialog({
    required this.controller,
    required this.table,
    required this.session,
  });
  final DesktopItemMoveController controller;
  final MainDiningTable table;
  final MainTableSession session;

  @override
  State<_ItemMoveDialog> createState() => _ItemMoveDialogState();
}

class _ItemMoveDialogState extends State<_ItemMoveDialog> {
  DesktopItemMoveController get c => widget.controller;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => c.load(widget.session.id),
    );
  }

  Future<void> _move() async {
    if (await c.move(widget.session) && mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: c,
    builder: (context, _) {
      final code = widget.table.code;
      final items = c.movable();
      final sessions = c.sessionTargets(widget.session.id);
      final free = c.freeTargets(widget.table);
      final target = c.targetSession?.tableCode ?? c.freeTarget?.code;
      return PopScope(
        canPop: !c.busy,
        child: AlertDialog(
          key: const Key('items-dialog'),
          title: Text('Tách món của $code sang bàn khác'),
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
                      key: const Key('items-problem'),
                      message: c.problem!,
                      isError: true,
                    ),
                  const Text(
                    'Chọn món đã giao và số ly cần tách. Món giữ nguyên giá và tuỳ chọn, sang bàn mới có bill riêng. Chỉ tách được đơn đã giao, chưa thanh toán, không giảm giá; phải còn lại ít nhất một ly ở bàn này.',
                    key: Key('items-note'),
                    style: TextStyle(color: AppColors.onSurfaceVariant),
                  ),
                  const SizedBox(height: 10),
                  if (items.isEmpty)
                    const Text(
                      'Bàn này chưa có món đã giao nào tách được.',
                      key: Key('items-none'),
                    ),
                  for (final item in items)
                    Padding(
                      key: Key('items-row-${item.id}'),
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${item.name} · ${formatVnd(item.unitPrice)}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  'Đơn ${item.orderCode} · còn ${item.quantity} ly',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            key: Key('items-minus-${item.id}'),
                            onPressed: c.busy || (c.chosen[item.id] ?? 0) == 0
                                ? null
                                : () => c.setCups(
                                    item,
                                    (c.chosen[item.id] ?? 0) - 1,
                                  ),
                            icon: const Icon(Icons.remove_circle_outline),
                          ),
                          SizedBox(
                            width: 28,
                            child: Text(
                              '${c.chosen[item.id] ?? 0}',
                              key: Key('items-count-${item.id}'),
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          IconButton(
                            key: Key('items-plus-${item.id}'),
                            onPressed:
                                c.busy ||
                                    (c.chosen[item.id] ?? 0) >= item.quantity
                                ? null
                                : () => c.setCups(
                                    item,
                                    (c.chosen[item.id] ?? 0) + 1,
                                  ),
                            icon: const Icon(Icons.add_circle_outline),
                          ),
                        ],
                      ),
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
                            key: Key('items-target-${s.tableCode}'),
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
                      key: Key('items-no-free'),
                    ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final t in free)
                        ChoiceChip(
                          key: Key('items-free-${t.code}'),
                          label: Text('${t.code} · ${t.capacity} chỗ'),
                          selected: c.freeTarget?.id == t.id,
                          onSelected: c.busy ? null : (_) => c.pickFree(t),
                        ),
                    ],
                  ),
                  if (c.chosen.isNotEmpty && !c.leavesSomething) ...[
                    const SizedBox(height: 10),
                    const Text(
                      'Phải để lại ít nhất một ly ở bàn này.',
                      key: Key('items-leave-one'),
                      style: TextStyle(
                        color: AppColors.error,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                  if (c.ready) ...[
                    const SizedBox(height: 10),
                    Text(
                      'Tách ${c.chosenCups} ly (${formatVnd(c.chosenAmount)}) từ $code sang $target? Hai bàn sẽ có bill riêng.',
                      key: const Key('items-summary'),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              key: const Key('items-close'),
              onPressed: c.busy ? null : () => Navigator.pop(context, false),
              child: const Text('Đóng'),
            ),
            FilledButton(
              key: const Key('items-confirm'),
              onPressed: c.busy || !c.ready ? null : _move,
              child: Text(target == null ? 'Tách món' : 'Tách sang $target'),
            ),
          ],
        ),
      );
    },
  );
}
