import 'package:flutter/material.dart';
import '../../models/session_bill_view.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import '../table_detail/order_item_tile.dart';

/// Prices come from the Bill quote, never from the current menu.
class BillItemsCard extends StatelessWidget {
  const BillItemsCard({required this.lines, super.key});
  final List<SessionBillLine> lines;

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    color: AppColors.surfaceContainerLowest,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      child: Column(
        children: [
          for (var index = 0; index < lines.length; index++) ...[
            if (index > 0) const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  OrderItemImage(url: lines[index].item.imageUrl),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          lines[index].item.name,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                        if (lines[index].item.options.trim().isNotEmpty)
                          Text(
                            lines[index].item.options,
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.onSurfaceVariant,
                            ),
                          ),
                        if (lines[index].item.note?.trim().isNotEmpty == true)
                          Text(
                            'Ghi chú: ${lines[index].item.note}',
                            style: const TextStyle(fontSize: 11),
                          ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 10,
                          runSpacing: 4,
                          children: [
                            Text(
                              '×${lines[index].item.quantity}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              'Đơn giá ${formatVnd(lines[index].item.unitPrice)}',
                              style: const TextStyle(
                                fontSize: 10,
                                color: AppColors.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      formatVnd(lines[index].item.totalPrice),
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        fontFamily: 'SpaceGrotesk',
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    ),
  );
}
