import 'package:flutter/material.dart';

import '../../models/main_operations.dart';

class BaristaLabelsSheet extends StatefulWidget {
  const BaristaLabelsSheet({required this.items, super.key});
  final List<JsonObject> items;
  @override
  State<BaristaLabelsSheet> createState() => _LabelsState();
}

class _LabelsState extends State<BaristaLabelsSheet> {
  late final Map<String, int> _copies = {
    for (final item in widget.items)
      item['id'] as String: item['quantity'] as int,
  };
  final Set<String> _excluded = {};
  int get total => _copies.entries
      .where((e) => !_excluded.contains(e.key))
      .fold(0, (n, e) => n + e.value);
  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('In tem dán ly', style: Theme.of(context).textTheme.titleLarge),
          const Text(
            'Chỉ gửi lệnh in sau khi xác nhận. Mỗi bản là một tem, không đánh số ly.',
          ),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final item in widget.items)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          CheckboxListTile(
                            contentPadding: EdgeInsets.zero,
                            value: !_excluded.contains(item['id']),
                            title: Text(item['productName'] as String),
                            subtitle: Text(
                              '${item['quantity']} ly · ${item['note'] ?? 'Không ghi chú'}',
                            ),
                            onChanged: (value) => setState(
                              () => value == true
                                  ? _excluded.remove(item['id'])
                                  : _excluded.add(item['id'] as String),
                            ),
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              IconButton(
                                tooltip: 'Giảm số tem',
                                onPressed: _copies[item['id']]! > 1
                                    ? () => setState(
                                        () => _copies[item['id'] as String] =
                                            _copies[item['id']]! - 1,
                                      )
                                    : null,
                                icon: const Icon(Icons.remove),
                              ),
                              Text('${_copies[item['id']]} tem'),
                              IconButton(
                                tooltip: 'Tăng số tem',
                                onPressed: _copies[item['id']]! < 99
                                    ? () => setState(
                                        () => _copies[item['id'] as String] =
                                            _copies[item['id']]! + 1,
                                      )
                                    : null,
                                icon: const Icon(Icons.add),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (total > 200) const Text('Mỗi yêu cầu tối đa 200 tem.'),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Hủy'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: total > 0 && total <= 200
                      ? () => Navigator.pop(context, [
                          for (final entry in _copies.entries)
                            if (!_excluded.contains(entry.key))
                              {'itemId': entry.key, 'copies': entry.value},
                        ])
                      : null,
                  child: Text('In tem ($total)'),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
