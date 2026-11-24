import 'package:flutter/material.dart';

import '../../models/main_operations.dart';
import '../../models/seating_link.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';

/// Choose a table to seat together with, or leave the current group.
/// Linking only groups tables: every table keeps its own orders, bill and payment.
class SeatingLinkSheet extends StatelessWidget {
  const SeatingLinkSheet({
    required this.tableCode,
    required this.current,
    required this.candidates,
    super.key,
  });

  final String tableCode;
  final SeatingLink current;
  final List<MainTableSession> candidates;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.outlineVariant,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Liên kết chỗ ngồi từ $tableCode',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            const Text(
              'Các bàn ngồi cùng nhau, mỗi bàn vẫn có hóa đơn riêng. Không gộp món hoặc tiền, không đổi số tiền cần thu.',
              style: TextStyle(color: AppColors.onSurfaceVariant, fontSize: 11),
            ),
            if (current.linked) ...[
              const SizedBox(height: 12),
              Text(
                'Đang liên kết với: ${current.others.map((m) => m.tableCode).join(', ')}',
                key: const ValueKey('seating-current'),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              OutlinedButton.icon(
                key: const ValueKey('seating-unlink'),
                onPressed: () =>
                    Navigator.pop(context, const SeatingLinkChoice.unlink()),
                icon: const Icon(Icons.link_off),
                label: Text('Gỡ liên kết bàn $tableCode'),
              ),
            ],
            const SizedBox(height: 12),
            if (candidates.isEmpty)
              const _NoCandidates()
            else
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: candidates.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final session = candidates[index];
                    return ListTile(
                      key: ValueKey('seating-target-${session.id}'),
                      onTap: () => Navigator.pop(
                        context,
                        SeatingLinkChoice.link(session.id),
                      ),
                      tileColor: AppColors.surfaceContainerLow,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: const BorderSide(color: AppColors.outlineVariant),
                      ),
                      title: Text(
                        'Bàn ${session.tableCode}',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: Text(
                        'Đang có khách · còn ${formatVnd(session.due)}',
                        style: const TextStyle(fontSize: 10),
                      ),
                      trailing: const Icon(Icons.link),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _NoCandidates extends StatelessWidget {
  const _NoCandidates();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Text(
        'Không có bàn nào khác đang có khách để liên kết.',
        textAlign: TextAlign.center,
        style: TextStyle(color: AppColors.onSurfaceVariant, fontSize: 12),
      ),
    );
  }
}
