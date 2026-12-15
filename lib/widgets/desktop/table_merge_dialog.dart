import 'package:flutter/material.dart';

import '../../desktop/desktop_cashier_controller.dart';
import '../../desktop/desktop_table_merge_controller.dart';
import '../../models/main_operations.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import 'desktop_state_views.dart';

/// Opens "Gộp bàn": another table's orders move to [table] and the two tables share one bill.
Future<void> showTableMergeDialog(
  BuildContext context,
  DesktopCashierController cashier,
  MainDiningTable table,
) async {
  final session = cashier.sessionOf(table);
  if (session == null) return;
  final controller = DesktopTableMergeController(cashier);
  final messenger = ScaffoldMessenger.maybeOf(context);
  try {
    final merged = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _TableMergeDialog(
        controller: controller,
        table: table,
        session: session,
      ),
    );
    final result = controller.result;
    if (merged == true && result != null) {
      messenger?.showSnackBar(
        SnackBar(
          content: Text(
            result.pending
                ? 'Đã gộp ${result.sourceTableCode} vào ${table.code}: một bill. Hệ thống đang báo sang màn hình pha chế (không ai phải bấm nhận).'
                : 'Đã gộp ${result.sourceTableCode} vào ${table.code}: một bill, bàn ${result.sourceTableCode} đã trống.',
          ),
        ),
      );
    }
  } finally {
    controller.dispose();
  }
}

class _TableMergeDialog extends StatefulWidget {
  const _TableMergeDialog({
    required this.controller,
    required this.table,
    required this.session,
  });
  final DesktopTableMergeController controller;
  final MainDiningTable table;
  final MainTableSession session;

  @override
  State<_TableMergeDialog> createState() => _TableMergeDialogState();
}

class _TableMergeDialogState extends State<_TableMergeDialog> {
  DesktopTableMergeController get c => widget.controller;

  @override
  void initState() {
    super.initState();
    // Reading the tables tells the screens behind the dialog: not while the dialog is being built.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => c.load(widget.session.id),
    );
  }

  Future<void> _merge() async {
    if (await c.merge(widget.session) && mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: c,
    builder: (context, _) {
      final candidates = c.candidates(widget.session.id);
      final source = c.source;
      final check = c.check;
      final code = widget.table.code;
      return PopScope(
        canPop: !c.busy,
        child: AlertDialog(
          key: const Key('merge-dialog'),
          title: Text('Gộp bàn vào $code'),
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
                      key: const Key('merge-problem'),
                      message: c.problem!,
                      isError: true,
                    ),
                  Text(
                    'Mọi món chưa thanh toán của bàn được chọn chuyển sang bàn $code. Hai bàn chung một bill, bàn kia đóng phiên và trống lại. Không hoàn tác được.',
                    key: const Key('merge-note'),
                    style: const TextStyle(color: AppColors.onSurfaceVariant),
                  ),
                  const SizedBox(height: 12),
                  if (c.unavailable)
                    const Text(
                      'Hệ thống chưa bật gộp bàn.',
                      key: Key('merge-off'),
                      style: TextStyle(fontWeight: FontWeight.w800),
                    )
                  else ...[
                    const Text(
                      'Chọn bàn cần gộp vào:',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 6),
                    if (candidates.isEmpty)
                      const Text(
                        'Chưa có bàn nào khác đang có khách để gộp.',
                        key: Key('merge-no-source'),
                      ),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final s in candidates)
                          ChoiceChip(
                            key: Key('merge-source-${s.tableCode}'),
                            label: Text('${s.tableCode} · ${formatVnd(s.due)}'),
                            selected: source?.id == s.id,
                            onSelected: c.busy
                                ? null
                                : (_) => c.choose(widget.session, s),
                          ),
                      ],
                    ),
                    if (source != null && check != null) ...[
                      const SizedBox(height: 12),
                      if (check.eligible)
                        Text(
                          'Gộp ${source.tableCode} (${check.sourceOrders} đơn · ${formatVnd(check.sourceAmount)}) vào $code? Bill của $code sẽ gồm cả hai bàn.',
                          key: const Key('merge-summary'),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        )
                      else
                        Column(
                          key: const Key('merge-reasons'),
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (final r in check.reasons)
                              Text(
                                '• ${DesktopTableMergeController.reasonText(r)}',
                                style: const TextStyle(
                                  color: AppColors.error,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                          ],
                        ),
                    ],
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              key: const Key('merge-close'),
              onPressed: c.busy ? null : () => Navigator.pop(context, false),
              child: const Text('Đóng'),
            ),
            if (!c.unavailable)
              FilledButton(
                key: const Key('merge-confirm'),
                onPressed: c.busy || check?.eligible != true ? null : _merge,
                child: Text(
                  source == null
                      ? 'Gộp bàn'
                      : 'Gộp ${source.tableCode} vào $code',
                ),
              ),
          ],
        ),
      );
    },
  );
}
