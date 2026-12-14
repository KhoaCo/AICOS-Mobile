import 'dart:convert';
import 'package:flutter/material.dart';
import '../models/main_operations.dart';
import '../repositories/main_split_bill_repository.dart';
import '../services/main_backend_client.dart';
import '../utils/display_formatters.dart';
import '../widgets/billing/split_group_card.dart';
import '../widgets/billing/split_group_items_sheet.dart';
import '../widgets/billing/split_plan_leave_dialog.dart';
import '../models/authentication_models.dart';

class MainSplitBillScreen extends StatefulWidget {
  const MainSplitBillScreen({required this.repository, super.key});
  final MainSplitBillRepository repository;
  @override
  State<MainSplitBillScreen> createState() => _SplitState();
}

class _SplitState extends State<MainSplitBillScreen> {
  MainSplitBillRepository get repo => widget.repository;
  List<JsonObject> _groups = [];
  JsonObject? _plan;
  bool _busy = false, _dirty = false;
  bool _allowPop = false, _leaving = false;
  String? _error;
  List<JsonObject> get _lines => jsonObjects(_plan?['lines'] ?? []);
  bool get _canEdit =>
      !_busy &&
      !repo.uncertain &&
      _error == null &&
      _plan?['editable'] == true &&
      _plan?['stale'] != true;
  @override
  void initState() {
    super.initState();
    _run(() async => _accept(await repo.refresh()));
  }

  void _accept(JsonObject plan) {
    if (mounted) {
      setState(() {
        _plan = plan;
        _groups = [
          for (final g in jsonObjects(plan['groups']))
            {
              'id': g['id'],
              'name': g['name'],
              'items': jsonDecode(jsonEncode(g['items'])),
            },
        ];
        _dirty = false;
      });
    }
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } on SessionExpiredException {
      if (mounted) {
        Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
      }
    } catch (e) {
      if (mounted) {
        setState(
          () => _error = repo.uncertain
              ? 'Chưa rõ kết quả lưu. Kiểm tra hoặc gửi lại đúng yêu cầu cũ.'
              : e is MainBackendException && e.statusCode == 503
              ? 'Hệ thống chưa bật quản lý nhóm thanh toán.'
              : 'Phân bổ đã thay đổi hoặc không hợp lệ. Tải lại để đối chiếu.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _leave() async {
    if (_busy || _leaving) return;
    _leaving = true;
    try {
      final leave = await showDialog<bool>(
        context: context,
        builder: (_) => SplitPlanLeaveDialog(uncertain: repo.uncertain),
      );
      if (leave != true || !mounted) return;
      setState(() => _allowPop = true);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.pop(context);
      });
    } finally {
      _leaving = false;
    }
  }

  Future<void> _reload() async {
    if (_busy || repo.uncertain) return;
    if (_dirty) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (_) =>
            const SplitPlanLeaveDialog(uncertain: false, reloading: true),
      );
      if (confirmed != true || !mounted) return;
    }
    await _run(() async => _accept(await repo.refresh()));
  }

  Future<String?> _name(String initial) async {
    var name = initial;
    return showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Tên nhóm'),
        content: TextFormField(
          initialValue: initial,
          maxLength: 60,
          onChanged: (value) => name = value,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Quay lại'),
          ),
          FilledButton(
            onPressed: () {
              if (name.trim().isNotEmpty) Navigator.pop(c, name.trim());
            },
            child: const Text('Xác nhận'),
          ),
        ],
      ),
    );
  }

  Future<void> _items(int index) async {
    final result = await showModalBottomSheet<List<JsonObject>>(
      context: context,
      isScrollControlled: true,
      builder: (_) => FractionallySizedBox(
        heightFactor: .85,
        child: SplitGroupItemsSheet(
          lines: _lines,
          groups: _groups,
          groupIndex: index,
        ),
      ),
    );
    if (result != null && mounted) {
      setState(() {
        _groups[index]['items'] = result;
        _dirty = true;
      });
    }
  }

  Future<void> _merge() async {
    final selected = <String>{};
    final ids = await showDialog<Set<String>>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, update) => AlertDialog(
          title: const Text('Gộp nhóm chưa thanh toán'),
          content: SizedBox(
            width: 350,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final g in _groups)
                    CheckboxListTile(
                      title: Text(g['name'] as String),
                      value: selected.contains(g['id']),
                      onChanged: (v) => update(() {
                        v == true
                            ? selected.add(g['id'] as String)
                            : selected.remove(g['id']);
                      }),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c),
              child: const Text('Quay lại'),
            ),
            FilledButton(
              onPressed: selected.length < 2
                  ? null
                  : () => Navigator.pop(c, selected),
              child: const Text('Gộp vào bản nháp'),
            ),
          ],
        ),
      ),
    );
    if (ids == null || !mounted) return;
    final name = await _name('Nhóm gộp');
    if (name == null || !mounted) return;
    final quantities = <String, int>{};
    for (final g in _groups.where((g) => ids.contains(g['id']))) {
      for (final slot in jsonObjects(g['items'])) {
        final id = slot['orderItemId'] as String;
        quantities[id] = (quantities[id] ?? 0) + (slot['quantity'] as int);
      }
    }
    setState(() {
      _groups.removeWhere((g) => ids.contains(g['id']));
      _groups.add({
        'id': MainSplitBillRepository.newId(),
        'name': name,
        'items': [
          for (final e in quantities.entries)
            {'orderItemId': e.key, 'quantity': e.value},
        ],
      });
      _dirty = true;
    });
  }

  Future<void> _history() => _run(() async {
    final rows = await repo.history();
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => FractionallySizedBox(
        heightFactor: .7,
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                'Lịch sử phân bổ',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              for (final r in rows)
                ListTile(
                  title: const Text('Cập nhật nhóm / số lượng'),
                  subtitle: Text(
                    '${r['createdAtUtc']}\nNhân viên: ${r['actorId']}',
                  ),
                ),
              if (rows.isEmpty) const Text('Chưa có thay đổi đã lưu.'),
            ],
          ),
        ),
      ),
    );
  });
  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _allowPop || !_busy && !_dirty && !repo.uncertain,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _leave();
    },
    child: Scaffold(
      appBar: AppBar(
        title: const Text('Nhóm thanh toán'),
        actions: [
          IconButton(
            tooltip: 'Lịch sử phân bổ',
            onPressed: _busy ? null : _history,
            icon: const Icon(Icons.history),
          ),
          IconButton(
            tooltip: 'Tải lại phân bổ',
            onPressed: _busy || repo.uncertain ? null : _reload,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_busy) const LinearProgressIndicator(),
          if (_error != null)
            Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          if (_dirty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'Có thay đổi chưa lưu. Nhấn Lưu phân bổ để cập nhật hệ thống.',
              ),
            ),
          if (_plan != null) ...[
            if (_plan!['tableCode'] case final String code when code.isNotEmpty)
              Text('Bàn $code', style: Theme.of(context).textTheme.titleMedium),
            SelectableText('Bill: ${shortId(repo.billId)}'),
            SelectableText('Phiên: ${shortId(repo.sessionId)}'),
            Text(
              'Tổng Bill gốc: ${formatVnd(wholeVnd(_plan!['rootTotal']))}',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const Text(
              'Giữ một Bill gốc. Tạm tính món của nhóm chưa bao gồm phân bổ giảm giá, thuế, phí.',
            ),
            if (_plan!['stale'] == true) ...[
              const Text(
                'Bill đã đổi. Phân bổ cũ chỉ để đối chiếu, không dùng để thu tiền.',
              ),
              OutlinedButton(
                onPressed: _busy || repo.uncertain || _plan!['editable'] != true
                    ? null
                    : () async {
                        final confirmed = await showDialog<bool>(
                          context: context,
                          builder: (c) => AlertDialog(
                            title: const Text('Lập lại phân bổ?'),
                            content: const Text(
                              'Đưa số lượng của các nhóm nháp về phần chưa phân bổ để chọn lại theo Bill mới. Lịch sử cũ được giữ, không thay đổi món hoặc tiền đã thu.',
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(c, false),
                                child: const Text('Quay lại'),
                              ),
                              FilledButton(
                                onPressed: () => Navigator.pop(c, true),
                                child: const Text('Xác nhận'),
                              ),
                            ],
                          ),
                        );
                        if (confirmed == true && mounted) {
                          await _run(
                            () async => _accept(
                              await repo.save([
                                for (final g in _groups)
                                  {
                                    'id': g['id'],
                                    'name': g['name'],
                                    'items': <JsonObject>[],
                                  },
                              ]),
                            ),
                          );
                        }
                      },
                child: const Text('Lập lại phân bổ theo Bill mới'),
              ),
            ],
            if (!_dirty) ...[
              Text(
                'Tạm tính món đã phân bổ: ${formatVnd(wholeVnd(_plan!['allocatedSubtotal']))}',
              ),
              Text(
                'Tạm tính món chưa phân bổ: ${formatVnd(wholeVnd(_plan!['unallocatedSubtotal']))}',
              ),
            ],
            for (var i = 0; i < _groups.length; i++)
              SplitGroupCard(
                group: _groups[i],
                lines: _lines,
                dirty: _dirty,
                onItems: _canEdit ? () => _items(i) : null,
                onRename: _canEdit
                    ? () async {
                        final name = await _name(_groups[i]['name'] as String);
                        if (name != null && mounted) {
                          setState(() {
                            _groups[i]['name'] = name;
                            _dirty = true;
                          });
                        }
                      }
                    : null,
                onDelete: _canEdit && jsonObjects(_groups[i]['items']).isEmpty
                    ? () => setState(() {
                        _groups.removeAt(i);
                        _dirty = true;
                      })
                    : null,
              ),
            if (_groups.isEmpty) const Text('Chưa có nhóm thanh toán.'),
            const Text(
              'Thanh toán nhóm đang khóa: cần duyệt hợp đồng thu tiền và phân bổ giảm giá/thuế/phí. Không sử dụng Cash theo từng Order để thay thế.',
            ),
          ],
          if (repo.uncertain)
            OutlinedButton(
              onPressed: _busy
                  ? null
                  : () => _run(() async => _accept(await repo.retry())),
              child: const Text('Gửi lại yêu cầu cũ'),
            ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton(
                onPressed: _canEdit && _groups.length < 20
                    ? () async {
                        final name = await _name('Nhóm ${_groups.length + 1}');
                        if (name != null && mounted) {
                          setState(() {
                            _groups.add({
                              'id': MainSplitBillRepository.newId(),
                              'name': name,
                              'items': <JsonObject>[],
                            });
                            _dirty = true;
                          });
                        }
                      }
                    : null,
                child: const Text('Thêm nhóm'),
              ),
              OutlinedButton(
                onPressed: _canEdit && _groups.length > 1 ? _merge : null,
                child: const Text('Gộp nhóm'),
              ),
              FilledButton(
                onPressed: _canEdit && _dirty
                    ? () => _run(() async => _accept(await repo.save(_groups)))
                    : null,
                child: const Text('Lưu phân bổ'),
              ),
              const OutlinedButton(
                onPressed: null,
                child: Text('Thanh toán nhóm · Chờ duyệt'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
