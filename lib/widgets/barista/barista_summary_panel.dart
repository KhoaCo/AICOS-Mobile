import 'package:flutter/material.dart';

import '../../models/main_operations.dart';

class BaristaSummaryPanel extends StatelessWidget {
  const BaristaSummaryPanel({required this.summary, super.key});
  final JsonObject summary;
  @override
  Widget build(BuildContext context) {
    final seconds = summary['averageSeconds'] as num?;
    final data = {
      'Chờ tiếp nhận': summary['waiting']?.toString() ?? '—',
      'Đang pha chế': summary['brewing']?.toString() ?? '—',
      'Món hoàn thành hôm nay': summary['completedCups']?.toString() ?? '—',
      'Xử lý trung bình': seconds == null
          ? 'Chưa có dữ liệu'
          : '${(seconds / 60).toStringAsFixed(1)} phút',
    };
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth < 280
            ? constraints.maxWidth
            : (constraints.maxWidth - 8) / 2;
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final entry in data.entries)
              SizedBox(
                width: width,
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(entry.key),
                        const SizedBox(height: 6),
                        Text(
                          entry.value,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
