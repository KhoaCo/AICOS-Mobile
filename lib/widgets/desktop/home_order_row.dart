import 'package:flutter/material.dart';

import '../../models/main_operations.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import 'desktop_state_views.dart';

/// Widths of the columns of the "Đơn hàng cần xử lý" table, shared by the titles and the rows so they stay lined up:
/// order · table or kind · state · time · total, then the eye.
const _flexes = [3, 3, 4, 3, 3];
const _eye = 24.0;

/// The column titles of the orders table.
class HomeOrdersHeader extends StatelessWidget {
  const HomeOrdersHeader({super.key});

  @override
  Widget build(BuildContext context) {
    Widget cell(int column, String text, {TextAlign align = TextAlign.start}) =>
        Expanded(
          flex: _flexes[column],
          child: Text(
            text,
            textAlign: align,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppColors.onSurfaceVariant,
            ),
          ),
        );
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 8),
      child: Row(
        key: const Key('home-orders-header'),
        children: [
          cell(0, 'Đơn hàng'),
          cell(1, 'Bàn / Phiên'),
          cell(2, 'Trạng thái'),
          cell(3, 'Thời gian'),
          cell(4, 'Tổng tiền', align: TextAlign.end),
          const SizedBox(width: _eye),
        ],
      ),
    );
  }
}

/// One order of the table: code, where it was taken ([where]), state chip, time (hour over date) and total. Every row has the same height.
class HomeOrderRow extends StatelessWidget {
  const HomeOrderRow({
    required this.order,
    required this.where,
    required this.onTap,
    super.key,
  });
  final MainOrder order;
  final String where;
  final VoidCallback onTap;

  /// Colours of an order's state chip: amber while it is being made, blue when it waits to be served, lilac when handed over but still
  /// unpaid, green when it is done.
  static (Color, Color) statusColors(MainOrder o) {
    if (o.status == 'Ready' && o.deliveredAt == null) {
      return (const Color(0xFFDCEBFA), const Color(0xFF1F4E8C));
    }
    if (o.status == 'Ready' || o.status == 'Completed') {
      return o.paymentStatus == 'Unpaid'
          ? (const Color(0xFFE9E3FA), const Color(0xFF4B3A93))
          : (AppColors.tertiaryFixed, AppColors.tertiary);
    }
    return (const Color(0xFFFCE8C8), const Color(0xFF7A4A12));
  }

  @override
  Widget build(BuildContext context) {
    final o = order;
    final (background, foreground) = statusColors(o);
    final time = mainTime(o.createdAt).split(' ');
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Row(
          children: [
            Expanded(
              flex: _flexes[0],
              child: Text(
                o.code,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
            Expanded(
              flex: _flexes[1],
              child: Text(where, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
            Expanded(
              flex: _flexes[2],
              child: Align(
                alignment: Alignment.centerLeft,
                child: DesktopChip(
                  o.status == 'Ready' && o.deliveredAt != null
                      ? 'Đã giao món'
                      : o.statusLabel,
                  color: background,
                  onColor: foreground,
                ),
              ),
            ),
            Expanded(
              flex: _flexes[3],
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    time.last,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    time.first,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.outline,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              flex: _flexes[4],
              child: Text(
                formatVnd(o.amount),
                textAlign: TextAlign.end,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(
              width: _eye,
              child: Align(
                alignment: Alignment.centerRight,
                child: Icon(
                  Icons.visibility_outlined,
                  size: 18,
                  color: AppColors.outline,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
