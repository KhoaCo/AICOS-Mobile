import 'package:flutter/material.dart';

import '../../desktop/desktop_reports_controller.dart';
import '../../models/product_sales.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import 'desktop_state_views.dart';

/// "Món bán chạy": the drinks that sold most over the range of the report, with the cups sold, a bar against the best one and the money
/// of those lines. Worked out from the orders of the range (paid or completed ones), so it is read apart from the collections and can
/// fail or be slow without the report. Says so when the range had more orders than were read.
class ReportProducts extends StatelessWidget {
  const ReportProducts({required this.reports, super.key});
  final DesktopReportsController reports;

  /// How many products are listed.
  static const shown = 6;

  @override
  Widget build(BuildContext context) {
    final sales = reports.sales;
    final Widget body;
    if (sales == null && reports.salesLoading) {
      body = const _Note(
        'Đang tải món bán chạy…',
        key: Key('products-loading'),
      );
    } else if (sales == null && reports.salesError != null) {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            reports.salesError!,
            key: const Key('products-error'),
            style: const TextStyle(color: AppColors.error),
          ),
          TextButton(
            key: const Key('products-retry'),
            onPressed: reports.loadSales,
            child: const Text('Thử lại'),
          ),
        ],
      );
    } else if (sales == null) {
      body = const SizedBox.shrink();
    } else if (sales.products.isEmpty) {
      body = const _Note(
        'Chưa có món nào bán trong khoảng này.',
        key: Key('products-empty'),
      );
    } else {
      body = _List(sales: sales);
    }
    return DesktopPanel(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Món bán chạy',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            const Text(
              'Số ly bán ra trong khoảng ngày, theo đơn đã thanh toán',
              style: TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant),
            ),
            const SizedBox(height: 10),
            body,
          ],
        ),
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 20),
    child: Center(
      child: Text(
        text,
        style: const TextStyle(color: AppColors.onSurfaceVariant),
      ),
    ),
  );
}

class _List extends StatelessWidget {
  const _List({required this.sales});
  final ProductSales sales;

  @override
  Widget build(BuildContext context) {
    final top = sales.products.take(ReportProducts.shown).toList();
    final best = top.first.cups;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, p) in top.indexed)
          Padding(
            key: Key('product-row-$i'),
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                Container(
                  width: 24,
                  height: 24,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: i == 0
                        ? AppColors.primaryContainer
                        : AppColors.surfaceContainerHigh,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    '${i + 1}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: i == 0 ? Colors.white : AppColors.onSurface,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        p.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 4),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: best == 0 ? 0 : p.cups / best,
                          minHeight: 6,
                          backgroundColor: AppColors.surfaceContainerHigh,
                          color: AppColors.primaryContainer,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${p.cups} ly',
                      key: Key('product-cups-$i'),
                      style: const TextStyle(
                        fontFamily: 'SpaceGrotesk',
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      formatVnd(p.revenue),
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        const SizedBox(height: 6),
        Text(
          'Tổng ${sales.totalCups} ly · ${sales.products.length} món · ${sales.soldOrders} đơn',
          key: const Key('products-total'),
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: AppColors.onSurfaceVariant,
          ),
        ),
        const Text(
          'Số tiền là giá các dòng món, chưa trừ giảm giá cả đơn.',
          style: TextStyle(fontSize: 12, color: AppColors.outline),
        ),
        if (sales.partial)
          const Padding(
            padding: EdgeInsets.only(top: 4),
            child: Text(
              'Khoảng này có nhiều đơn hơn số đọc được: chỉ tính các đơn mới nhất. Chọn khoảng ngắn hơn để có số đủ.',
              key: Key('products-partial'),
              style: TextStyle(fontSize: 12, color: AppColors.error),
            ),
          ),
      ],
    );
  }
}
