import 'package:flutter/material.dart';

import '../../models/main_operations.dart';
import '../../utils/display_formatters.dart';

/// Reuses Kitchen's preparation note, which already contains the chosen options.
class MainKitchenTicketCard extends StatelessWidget {
  const MainKitchenTicketCard({
    required this.ticket,
    required this.canPrepare,
    required this.onStatus,
    this.onStickers,
    super.key,
  });

  final MainKitchenTicket ticket;
  final bool canPrepare;
  final ValueChanged<String> onStatus;
  final VoidCallback? onStickers;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            ticket.code,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          Text(
            '${ticket.tableCode == null ? (ticket.orderType == 'Takeaway' ? 'Mang về' : 'Loại phục vụ khác') : 'Bàn ${ticket.tableCode}'} · ${ticket.cups} món',
          ),
          Text(ticket.statusLabel),
          if (canPrepare && onStickers != null)
            TextButton.icon(
              onPressed: onStickers,
              icon: const Icon(Icons.label_outline),
              label: const Text('Xem tem từng ly'),
            ),
          Text(
            'Người gọi món: ${ticket.cashierName ?? 'Chưa xác minh được tên'}',
          ),
          if (ticket.orderedAt case final orderedAt?)
            Text('Gọi lúc: ${mainTime(orderedAt)}'),
          if (ticket.createdAt != null)
            Text('Nhận phiếu: ${mainTime(ticket.createdAt!)}'),
          for (final item in ticket.items) ...[
            Text('${item['quantity']} × ${item['productName']}'),
            if (item['note'] case final String note when note.trim().isNotEmpty)
              Text('Tùy chỉnh / ghi chú: $note'),
          ],
          if (canPrepare && {'Pending', 'Brewing'}.contains(ticket.status))
            FilledButton(
              onPressed: () => onStatus(
                ticket.status == 'Pending' ? 'Brewing' : 'ReadyForPickup',
              ),
              child: Text(
                ticket.status == 'Pending' ? 'Bắt đầu pha chế' : 'Pha chế xong',
              ),
            ),
        ],
      ),
    ),
  );
}
