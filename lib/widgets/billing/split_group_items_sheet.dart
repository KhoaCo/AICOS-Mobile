import 'package:flutter/material.dart';
import '../../models/main_operations.dart';
import '../../utils/display_formatters.dart';

class SplitGroupItemsSheet extends StatefulWidget {
  const SplitGroupItemsSheet({
    required this.lines,
    required this.groups,
    required this.groupIndex,
    super.key,
  });
  final List<JsonObject> lines, groups;
  final int groupIndex;
  @override
  State<SplitGroupItemsSheet> createState() => _ItemsState();
}

class _ItemsState extends State<SplitGroupItemsSheet> {
  late final _selected = <String, int>{
    for (final slot in jsonObjects(widget.groups[widget.groupIndex]['items']))
      slot['orderItemId'] as String: slot['quantity'] as int,
  };
  @override
  Widget build(BuildContext context) => SafeArea(
    child: Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            'Chọn món · ${widget.groups[widget.groupIndex]['name']}',
            style: Theme.of(context).textTheme.titleLarge,
          ),
        ),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            'Chọn số lượng cho nhóm này. Đây là phân bổ nháp, chưa thu tiền.',
          ),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: widget.lines.length,
            itemBuilder: (_, i) {
              final line = widget.lines[i],
                  id = widget.lines[i]['orderItemId'] as String;
              var other = 0;
              for (var g = 0; g < widget.groups.length; g++) {
                if (g == widget.groupIndex) continue;
                for (final slot in jsonObjects(widget.groups[g]['items'])) {
                  if (slot['orderItemId'] == id) {
                    other += slot['quantity'] as int;
                  }
                }
              }
              final max = (line['quantity'] as int) - other;
              return ListTile(
                title: Text('${line['name']} · ${line['orderCode']}'),
                subtitle: Text(
                  '${line['options']}\nĐơn giá: ${formatVnd(wholeVnd(line['unitPrice']))}',
                ),
                trailing: DropdownButton<int>(
                  value: _selected[id] ?? 0,
                  items: [
                    for (var n = 0; n <= max; n++)
                      DropdownMenuItem(value: n, child: Text('$n')),
                  ],
                  onChanged: (v) => setState(() => _selected[id] = v!),
                ),
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: FilledButton(
            onPressed: () => Navigator.pop(context, <JsonObject>[
              for (final e in _selected.entries.where((e) => e.value > 0))
                {'orderItemId': e.key, 'quantity': e.value},
            ]),
            child: const Text('Áp dụng vào bản nháp'),
          ),
        ),
      ],
    ),
  );
}
