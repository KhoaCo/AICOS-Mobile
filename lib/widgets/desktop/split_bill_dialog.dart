import 'package:flutter/material.dart';

import '../../desktop/desktop_cashier_controller.dart';
import '../../desktop/desktop_split_bill_controller.dart';
import '../../models/main_operations.dart';
import '../../repositories/main_split_bill_repository.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import 'desktop_state_views.dart';

/// Opens "Tách bill" for the table's session: payment groups with the items of each. The Backend keeps one root bill; the plan only says
/// who has what, so nothing is collected here.
Future<void> showSplitBillDialog(
  BuildContext context,
  DesktopCashierController cashier,
  MainDiningTable table,
) async {
  final bill = cashier.bill;
  final session = cashier.sessionOf(table);
  if (bill == null || session == null) return;
  final controller = DesktopSplitBillController(
    repository: MainSplitBillRepository(
      cashier.operations.identity,
      bill.id,
      session.id,
      table.branchId,
    ),
    names: cashier.operations.actors.names,
    onExpired: cashier.onExpired,
  );
  try {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _SplitDialog(controller: controller, table: table),
    );
  } finally {
    controller.dispose();
  }
}

class _SplitDialog extends StatefulWidget {
  const _SplitDialog({required this.controller, required this.table});
  final DesktopSplitBillController controller;
  final MainDiningTable table;

  @override
  State<_SplitDialog> createState() => _SplitDialogState();
}

class _SplitDialogState extends State<_SplitDialog> {
  DesktopSplitBillController get c => widget.controller;

  @override
  void initState() {
    super.initState();
    c.load();
  }

  Future<bool> _confirm(String title, String body, String yes) async =>
      await showDialog<bool>(
        context: context,
        builder: (d) => AlertDialog(
          title: Text(title),
          content: Text(body),
          actions: [
            TextButton(
              key: const Key('split-confirm-no'),
              onPressed: () => Navigator.pop(d, false),
              child: const Text('Quay lại'),
            ),
            FilledButton(
              key: const Key('split-confirm-yes'),
              onPressed: () => Navigator.pop(d, true),
              child: Text(yes),
            ),
          ],
        ),
      ) ??
      false;

  Future<String?> _name(String initial) => showDialog<String>(
    context: context,
    builder: (_) => _NameDialog(initial: initial),
  );

  Future<void> _close() async {
    if (c.dirty || c.uncertain) {
      final leave = await _confirm(
        c.uncertain
            ? 'Còn một lần lưu chưa rõ kết quả'
            : 'Bỏ thay đổi chưa lưu?',
        c.uncertain
            ? 'Lần lưu trước chưa biết đã vào hệ thống hay chưa. Đóng bây giờ thì chưa kiểm tra được; mở lại Tách bill để đối chiếu.'
            : 'Các nhóm vừa chỉnh sẽ mất nếu chưa bấm Lưu phân bổ.',
        'Đóng',
      );
      if (!leave) return;
    }
    if (mounted) Navigator.pop(context);
  }

  Future<void> _reload() async {
    if (c.dirty &&
        !await _confirm(
          'Tải lại phân bổ?',
          'Các thay đổi chưa lưu sẽ mất.',
          'Tải lại',
        )) {
      return;
    }
    await c.reload();
  }

  Future<void> _addGroup() async {
    final name = await _name('Nhóm ${c.groups.length + 1}');
    if (name != null) c.addGroup(name);
  }

  Future<void> _items(int index) async {
    final items = await showDialog<List<JsonObject>>(
      context: context,
      builder: (_) => _ItemsDialog(controller: c, index: index),
    );
    if (items != null) c.setItems(index, items);
  }

  Future<void> _restart() async {
    if (await _confirm(
      'Lập lại phân bổ?',
      'Đưa số lượng của các nhóm về phần chưa chia để chọn lại theo bill mới. Món và tiền không đổi.',
      'Lập lại',
    )) {
      await c.restart();
    }
  }

  Future<void> _history() => showDialog<void>(
    context: context,
    builder: (_) => _SplitHistoryDialog(controller: c),
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: c,
    builder: (context, _) => PopScope(
      canPop: false,
      child: AlertDialog(
        key: const Key('split-dialog'),
        title: Text('Tách bill · Bàn ${widget.table.code}'),
        content: SizedBox(
          width: 640,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (c.busy) const LinearProgressIndicator(),
                if (c.error != null)
                  DesktopBanner(
                    key: const Key('split-problem'),
                    message: c.error!,
                    isError: true,
                  ),
                if (c.plan == null && !c.busy && c.error == null)
                  const Text('Đang đọc phân bổ…'),
                if (c.plan != null) ..._body(),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            key: const Key('split-history'),
            onPressed: c.busy ? null : _history,
            child: const Text('Lịch sử'),
          ),
          TextButton(
            key: const Key('split-reload'),
            onPressed: c.busy || c.uncertain ? null : _reload,
            child: const Text('Tải lại'),
          ),
          OutlinedButton(
            key: const Key('split-add-group'),
            onPressed: c.canEdit && c.groups.length < 20 ? _addGroup : null,
            child: const Text('Thêm nhóm'),
          ),
          if (c.uncertain)
            FilledButton(
              key: const Key('split-retry'),
              onPressed: c.busy ? null : c.retry,
              child: const Text('Gửi lại yêu cầu cũ'),
            )
          else
            FilledButton(
              key: const Key('split-save'),
              onPressed: c.canEdit && c.dirty ? c.save : null,
              child: const Text('Lưu phân bổ'),
            ),
          TextButton(
            key: const Key('split-close'),
            onPressed: c.busy ? null : _close,
            child: const Text('Đóng'),
          ),
        ],
      ),
    ),
  );

  List<Widget> _body() => [
    Text(
      'Tổng bill gốc: ${formatVnd(c.rootTotal)}',
      key: const Key('split-root-total'),
      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
    ),
    const SizedBox(height: 4),
    const Text(
      'Chia món vào từng nhóm để biết ai dùng gì. Bill vẫn là một và thu một lần: thu tiền theo nhóm chưa mở trên hệ thống. Tạm tính của nhóm chưa gồm giảm giá, thuế, phí.',
      key: Key('split-note'),
      style: TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant),
    ),
    const SizedBox(height: 8),
    if (c.stale) ...[
      const Text(
        'Bill đã đổi sau khi chia. Phân bổ cũ chỉ để đối chiếu, không dùng để thu tiền.',
        key: Key('split-stale'),
        style: TextStyle(color: AppColors.error, fontWeight: FontWeight.w700),
      ),
      OutlinedButton(
        key: const Key('split-restart'),
        onPressed: c.busy || c.plan!['editable'] != true ? null : _restart,
        child: const Text('Lập lại phân bổ theo bill mới'),
      ),
    ],
    if (c.plan!['editable'] != true && !c.stale)
      const Text(
        'Bill đang thu tiền hoặc đã thanh toán nên không đổi phân bổ được.',
        key: Key('split-readonly'),
        style: TextStyle(fontWeight: FontWeight.w700),
      ),
    if (c.dirty)
      const Text(
        'Có thay đổi chưa lưu. Bấm Lưu phân bổ để cập nhật.',
        key: Key('split-dirty'),
        style: TextStyle(fontWeight: FontWeight.w700),
      ),
    Wrap(
      spacing: 16,
      children: [
        Text(
          '${c.dirty ? 'Dự kiến đã chia' : 'Đã chia'}: ${formatVnd(c.allocatedShown)}',
          key: const Key('split-allocated'),
        ),
        Text(
          '${c.dirty ? 'Dự kiến chưa chia' : 'Chưa chia'}: ${formatVnd(c.unallocatedShown)}',
          key: const Key('split-unallocated'),
        ),
      ],
    ),
    const SizedBox(height: 8),
    if (c.groups.isEmpty)
      const Text('Chưa có nhóm thanh toán.', key: Key('split-empty')),
    for (final (i, g) in c.groups.indexed)
      Card(
        key: Key('split-group-$i'),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                g['name'] as String,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                ),
              ),
              if (jsonObjects(g['items']).isEmpty)
                const Text(
                  'Chưa chọn món.',
                  style: TextStyle(color: AppColors.onSurfaceVariant),
                ),
              for (final slot in jsonObjects(g['items']))
                Text(
                  '${c.lines.firstWhere((l) => l['orderItemId'] == slot['orderItemId'])['name']} × ${slot['quantity']}',
                ),
              Text(
                '${c.dirty ? 'Dự kiến' : 'Tạm tính'}: ${formatVnd(c.subtotal(g))}',
                key: Key('split-group-$i-subtotal'),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              Wrap(
                spacing: 8,
                children: [
                  TextButton(
                    key: Key('split-group-$i-items'),
                    onPressed: c.canEdit ? () => _items(i) : null,
                    child: const Text('Chọn món'),
                  ),
                  TextButton(
                    key: Key('split-group-$i-rename'),
                    onPressed: c.canEdit
                        ? () async {
                            final name = await _name(g['name'] as String);
                            if (name != null) c.rename(i, name);
                          }
                        : null,
                    child: const Text('Đổi tên'),
                  ),
                  TextButton(
                    key: Key('split-group-$i-delete'),
                    onPressed: c.canEdit && jsonObjects(g['items']).isEmpty
                        ? () => c.remove(i)
                        : null,
                    child: const Text('Xóa nhóm'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
  ];
}

class _NameDialog extends StatefulWidget {
  const _NameDialog({required this.initial});
  final String initial;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _text = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Tên nhóm'),
    content: TextField(
      key: const Key('split-name'),
      controller: _text,
      maxLength: 60,
      autofocus: true,
      onChanged: (_) => setState(() {}),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Quay lại'),
      ),
      FilledButton(
        key: const Key('split-name-ok'),
        onPressed: _text.text.trim().isEmpty
            ? null
            : () => Navigator.pop(context, _text.text.trim()),
        child: const Text('Xác nhận'),
      ),
    ],
  );
}

/// How many of each item go to one group: no more than nobody else has taken.
class _ItemsDialog extends StatefulWidget {
  const _ItemsDialog({required this.controller, required this.index});
  final DesktopSplitBillController controller;
  final int index;

  @override
  State<_ItemsDialog> createState() => _ItemsDialogState();
}

class _ItemsDialogState extends State<_ItemsDialog> {
  DesktopSplitBillController get c => widget.controller;
  late final _picked = <String, int>{
    for (final slot in jsonObjects(c.groups[widget.index]['items']))
      slot['orderItemId'] as String: slot['quantity'] as int,
  };

  @override
  Widget build(BuildContext context) => AlertDialog(
    key: const Key('split-items-dialog'),
    title: Text('Chọn món · ${c.groups[widget.index]['name']}'),
    content: SizedBox(
      width: 560,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Chọn số lượng cho nhóm này. Đây là phân bổ nháp, chưa thu tiền.',
                style: TextStyle(color: AppColors.onSurfaceVariant),
              ),
            ),
            for (final line in c.lines)
              Builder(
                builder: (_) {
                  final id = line['orderItemId'] as String;
                  final max = c.remaining(line, except: widget.index);
                  final n = _picked[id] ?? 0;
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('${line['name']} · ${line['orderCode']}'),
                    subtitle: Text(
                      '${(line['options'] ?? '').toString().isEmpty ? '' : '${line['options']} · '}${formatVnd(wholeVnd(line['unitPrice']))} · còn $max',
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          key: Key('split-minus-$id'),
                          onPressed: n > 0
                              ? () => setState(() => _picked[id] = n - 1)
                              : null,
                          icon: const Icon(Icons.remove_circle_outline),
                        ),
                        SizedBox(
                          width: 28,
                          child: Text(
                            '$n',
                            key: Key('split-count-$id'),
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                        IconButton(
                          key: Key('split-plus-$id'),
                          onPressed: n < max
                              ? () => setState(() => _picked[id] = n + 1)
                              : null,
                          icon: const Icon(Icons.add_circle_outline),
                        ),
                      ],
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Quay lại'),
      ),
      FilledButton(
        key: const Key('split-items-ok'),
        onPressed: () => Navigator.pop(context, <JsonObject>[
          for (final e in _picked.entries.where((e) => e.value > 0))
            {'orderItemId': e.key, 'quantity': e.value},
        ]),
        child: const Text('Áp dụng vào bản nháp'),
      ),
    ],
  );
}

class _SplitHistoryDialog extends StatefulWidget {
  const _SplitHistoryDialog({required this.controller});
  final DesktopSplitBillController controller;

  @override
  State<_SplitHistoryDialog> createState() => _SplitHistoryDialogState();
}

class _SplitHistoryDialogState extends State<_SplitHistoryDialog> {
  late final Future<List<SplitChange>> _rows = widget.controller.history();

  @override
  Widget build(BuildContext context) => AlertDialog(
    key: const Key('split-history-dialog'),
    title: const Text('Lịch sử phân bổ'),
    content: SizedBox(
      width: 480,
      child: FutureBuilder<List<SplitChange>>(
        future: _rows,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return const Text(
              'Chưa đọc được lịch sử. Đóng rồi mở lại.',
              key: Key('split-history-error'),
            );
          }
          final rows = snapshot.data!;
          if (rows.isEmpty) {
            return const Text(
              'Chưa có thay đổi đã lưu.',
              key: Key('split-history-empty'),
            );
          }
          return SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final r in rows)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Cập nhật nhóm / số lượng'),
                    subtitle: Text(
                      '${r.when == null ? 'Chưa rõ giờ' : mainTime(r.when!)} · ${r.actor}',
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
        key: const Key('split-history-close'),
        onPressed: () => Navigator.pop(context),
        child: const Text('Đóng'),
      ),
    ],
  );
}
