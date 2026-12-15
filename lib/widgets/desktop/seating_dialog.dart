import 'package:flutter/material.dart';

import '../../desktop/desktop_cashier_controller.dart';
import '../../desktop/desktop_seating_controller.dart';
import '../../models/main_operations.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import 'desktop_state_views.dart';

/// Opens "Ghép bàn": tables that sit together keep a shared label; each keeps its own orders and pays its own bill.
Future<void> showSeatingDialog(
  BuildContext context,
  DesktopCashierController cashier,
  MainDiningTable table,
) async {
  final session = cashier.sessionOf(table);
  if (session == null) return;
  final controller = DesktopSeatingController(cashier);
  final messenger = ScaffoldMessenger.maybeOf(context);
  try {
    final changed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _SeatingDialog(
        controller: controller,
        table: table,
        sessionId: session.id,
      ),
    );
    if (changed == true && controller.notice != null) {
      messenger?.showSnackBar(SnackBar(content: Text(controller.notice!)));
    }
  } finally {
    controller.dispose();
  }
}

class _SeatingDialog extends StatefulWidget {
  const _SeatingDialog({
    required this.controller,
    required this.table,
    required this.sessionId,
  });
  final DesktopSeatingController controller;
  final MainDiningTable table;
  final String sessionId;

  @override
  State<_SeatingDialog> createState() => _SeatingDialogState();
}

class _SeatingDialogState extends State<_SeatingDialog> {
  DesktopSeatingController get c => widget.controller;
  MainTableSession? _target;
  bool _changed = false;

  @override
  void initState() {
    super.initState();
    // The tables are read again, which tells the screens behind the dialog: not while the dialog is being built.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => c.load(widget.sessionId),
    );
  }

  Future<void> _join() async {
    final target = _target;
    if (target == null) return;
    if (await c.join(widget.sessionId, target)) {
      _changed = true;
      if (mounted) Navigator.pop(context, true);
    } else if (mounted && !c.candidates(widget.sessionId).contains(target)) {
      setState(() => _target = null);
    }
  }

  Future<void> _leave() async {
    if (await c.leave(widget.sessionId, widget.table.code)) {
      _changed = true;
      if (mounted) Navigator.pop(context, true);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: c,
    builder: (context, _) {
      final link = c.link;
      final candidates = c.candidates(widget.sessionId);
      return PopScope(
        canPop: !c.busy,
        child: AlertDialog(
          key: const Key('seating-dialog'),
          title: Text('Ghép bàn ${widget.table.code}'),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (c.busy) const LinearProgressIndicator(),
                  if (c.problem != null)
                    DesktopBanner(
                      key: const Key('seating-problem'),
                      message: c.problem!,
                      isError: true,
                    ),
                  const Text(
                    'Ghép bàn chỉ cho các bàn ngồi chung một nhóm khách. Món, bill và tiền của mỗi bàn vẫn riêng. Muốn chung một bill, dùng Gộp bàn.',
                    key: Key('seating-note'),
                    style: TextStyle(color: AppColors.onSurfaceVariant),
                  ),
                  const SizedBox(height: 12),
                  if (c.unavailable)
                    const Text(
                      'Hệ thống chưa bật ghép bàn.',
                      key: Key('seating-off'),
                      style: TextStyle(fontWeight: FontWeight.w800),
                    )
                  else if (link != null) ...[
                    if (link.linked) ...[
                      Text(
                        'Đang ghép: ${link.members.map((m) => m.tableCode).join(' + ')}',
                        key: const Key('seating-current'),
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    Text(
                      link.linked
                          ? 'Ghép thêm bàn khác:'
                          : 'Chọn bàn đang có khách để ghép cùng:',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 6),
                    if (candidates.isEmpty)
                      const Text(
                        'Chưa có bàn nào khác đang có khách để ghép.',
                        key: Key('seating-no-target'),
                      ),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final s in candidates)
                          ChoiceChip(
                            key: Key('seating-target-${s.tableCode}'),
                            label: Text('${s.tableCode} · ${formatVnd(s.due)}'),
                            selected: _target?.id == s.id,
                            onSelected: c.busy
                                ? null
                                : (_) => setState(() => _target = s),
                          ),
                      ],
                    ),
                    if (_target != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        'Ghép ${widget.table.code} với ${_target!.tableCode}? Hai bàn ngồi cùng nhau nhưng vẫn thanh toán riêng.',
                        key: const Key('seating-summary'),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ),
          actions: [
            if (c.link?.linked == true)
              TextButton(
                key: const Key('seating-leave'),
                onPressed: c.busy ? null : _leave,
                child: Text('Gỡ bàn ${widget.table.code} khỏi nhóm'),
              ),
            TextButton(
              key: const Key('seating-close'),
              onPressed: c.busy ? null : () => Navigator.pop(context, _changed),
              child: const Text('Đóng'),
            ),
            if (!c.unavailable && c.link != null)
              FilledButton(
                key: const Key('seating-confirm'),
                onPressed: c.busy || _target == null ? null : _join,
                child: Text(
                  _target == null
                      ? 'Ghép bàn'
                      : 'Ghép với ${_target!.tableCode}',
                ),
              ),
          ],
        ),
      );
    },
  );
}
