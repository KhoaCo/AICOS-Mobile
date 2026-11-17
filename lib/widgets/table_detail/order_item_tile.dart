import 'package:flutter/material.dart';

import '../../models/table_model.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';

/// One framed order line, shared by the bill and expanded table orders.
class OrderItemTile extends StatelessWidget {
  const OrderItemTile({
    required this.item,
    this.showStatus = true,
    this.orderCode,
    this.lineNumber,
    this.nameMaxLines,
    super.key,
  });

  final OrderItem item;
  final bool showStatus;
  final String? orderCode;
  final int? lineNumber, nameMaxLines;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: AppColors.surfaceContainerLowest,
      border: Border.all(color: AppColors.outlineVariant),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            OrderItemImage(url: item.imageUrl),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (lineNumber != null || orderCode != null) ...[
                    Text(
                      [
                        if (lineNumber != null) 'Món $lineNumber',
                        ?orderCode,
                      ].join(' · '),
                      style: const TextStyle(
                        fontSize: 10,
                        color: AppColors.outline,
                      ),
                    ),
                    const SizedBox(height: 4),
                  ],
                  Text(
                    item.name,
                    maxLines: nameMaxLines,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (item.options.trim().isNotEmpty) ...[
          const SizedBox(height: 9),
          Text(
            item.options,
            style: const TextStyle(
              fontSize: 11,
              height: 1.5,
              color: AppColors.onSurfaceVariant,
            ),
          ),
        ],
        if (item.note?.trim().isNotEmpty == true) ...[
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              'Ghi chú: ${item.note}',
              style: const TextStyle(fontSize: 11, color: AppColors.secondary),
            ),
          ),
        ],
        const Divider(height: 22, color: AppColors.outlineVariant),
        Table(
          border: const TableBorder(
            verticalInside: BorderSide(color: AppColors.outlineVariant),
          ),
          children: [
            const TableRow(
              children: [
                _ItemValue('Số lượng', isLabel: true),
                _ItemValue('Đơn giá', isLabel: true),
                _ItemValue('Thành tiền', isLabel: true),
              ],
            ),
            TableRow(
              children: [
                _ItemValue('×${item.quantity}'),
                _ItemValue(formatVnd(item.unitPrice)),
                _ItemValue(formatVnd(item.totalPrice), emphasized: true),
              ],
            ),
          ],
        ),
        if (showStatus) ...[
          const SizedBox(height: 10),
          Text(
            item.displayStatus,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: !item.statusKnown
                  ? AppColors.onSurfaceVariant
                  : item.status == OrderItemStatus.cancelled
                  ? AppColors.error
                  : item.status == OrderItemStatus.served
                  ? AppColors.tertiary
                  : AppColors.secondary,
            ),
          ),
        ],
      ],
    ),
  );
}

class _ItemValue extends StatelessWidget {
  const _ItemValue(this.value, {this.emphasized = false, this.isLabel = false});
  final String value;
  final bool emphasized, isLabel;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
    child: Text(
      value,
      style: TextStyle(
        fontFamily: isLabel ? 'BeVietnamPro' : 'SpaceGrotesk',
        fontSize: isLabel ? 10 : 12,
        fontWeight: isLabel ? FontWeight.w500 : FontWeight.w700,
        color: isLabel
            ? AppColors.onSurfaceVariant
            : emphasized
            ? AppColors.primary
            : AppColors.onSurface,
      ),
    ),
  );
}

class OrderItemImage extends StatelessWidget {
  const OrderItemImage({this.url, super.key});
  final String? url;
  @override
  Widget build(BuildContext context) => Container(
    width: 46,
    height: 46,
    decoration: BoxDecoration(
      color: AppColors.primaryFixed.withValues(alpha: .55),
      borderRadius: BorderRadius.circular(10),
    ),
    clipBehavior: Clip.antiAlias,
    child: url != null && {'http', 'https'}.contains(Uri.tryParse(url!)?.scheme)
        ? Image.network(
            url!,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => _fallback,
          )
        : _fallback,
  );
  static const _fallback = Icon(
    Icons.local_cafe_outlined,
    color: AppColors.primary,
    size: 24,
  );
}
