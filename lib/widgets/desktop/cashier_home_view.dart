import 'package:flutter/material.dart';

import '../../desktop/desktop_cashier_controller.dart';
import '../../desktop/desktop_layout.dart';
import '../../models/cashier_dashboard_data.dart';
import '../../models/main_operations.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import '../cashier/cashier_dashboard_card.dart';
import '../cashier/cashier_pending_bills.dart';
import '../cashier/cashier_recent_activity.dart';
import 'desktop_state_views.dart';
import 'home_order_row.dart';
import 'money_dialogs.dart';

/// The space between the cards of the home, and around them.
const _homeGap = 20.0;

/// Which of the orders still being worked on the home table shows.
enum HomeOrderFilter {
  all('Tất cả'),
  brewing('Đang pha chế'),
  ready('Chờ phục vụ'),
  unpaid('Chờ thanh toán');

  const HomeOrderFilter(this.label);
  final String label;

  bool matches(MainOrder o) => switch (this) {
    HomeOrderFilter.all => true,
    HomeOrderFilter.brewing => const {
      'Pending',
      'Confirmed',
      'Preparing',
    }.contains(o.status),
    HomeOrderFilter.ready => o.status == 'Ready' && o.deliveredAt == null,
    HomeOrderFilter.unpaid => o.paymentStatus == 'Unpaid',
  };
}

/// An order still being worked on: not cancelled, not completed, not (paid and handed over).
bool isOpenOrder(MainOrder o) =>
    !o.isVoid &&
    o.status != 'Completed' &&
    !(o.paymentStatus == 'Paid' && o.deliveredAt != null);

/// Cashier home on the Backend's numbers: the confirmed collections of the day as four figures, quick actions, the orders to deal with,
/// collections by hour, bills waiting and recent activity. Every figure and its error come from the dashboard controller of the phone
/// app; "collections" are confirmed money in, not net sales, and are named so.
class CashierHomeView extends StatelessWidget {
  const CashierHomeView({required this.controller, super.key});
  final DesktopCashierController controller;

  @override
  Widget build(BuildContext context) {
    final d = controller.dashboard;
    if (d.busy && d.collections == null && d.shifts.isEmpty) {
      return const DesktopMessageView(
        icon: Icons.hourglass_empty,
        title: 'Đang tải dữ liệu thu ngân…',
        busy: true,
      );
    }
    final size = DesktopSize.of(context);
    final wide = size == DesktopSize.wide;
    final shift = _ShiftPanel(
      controller: controller,
      shift: d.currentShift,
      lastClosed: d.lastClosed,
      error: d.shiftError,
      loading: d.busy,
    );
    final quick = _QuickActions(controller: controller, columns: wide ? 2 : 1);
    final orders = _PendingOrders(controller: controller);
    final chart = _HourlyChart(
      collections: d.collections,
      error: d.collectionsError,
    );
    final activity = CashierRecentActivity(
      activities: d.activities.take(8).toList(),
    );
    final bills = CashierPendingBills(
      bills: d.bills,
      checkedSessions: d.checkedSessions,
      error: d.billsError,
      loading: d.busy,
      onBill: (pending) {
        // Opens that table in the sales section: reading its bill is the only thing a tap does here.
        final table = controller.tables
            .where((t) => t.id == pending.bill.quote['tableId'])
            .firstOrNull;
        if (table != null) {
          controller.showSection(CashierSection.tables);
          controller.selectTable(table.id);
        }
      },
      onMore: d.hasMore && !d.loadingMore ? d.more : null,
    );
    Widget gap() => const SizedBox(height: _homeGap);
    // Side by side unless the window is narrow; cards of one row are as tall as the tallest of them, as in the design.
    final paired = size != DesktopSize.compact;
    Widget row(int leftFlex, Widget left, int rightFlex, Widget right) =>
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(flex: leftFlex, child: left),
              const SizedBox(width: _homeGap),
              Expanded(flex: rightFlex, child: right),
            ],
          ),
        );
    // One child: the whole home is built at once (it is light), so no part is missing until it is scrolled to.
    return Scrollbar(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _KpiRow(
                collections: d.collections,
                error: d.collectionsError,
                columns: wide ? 4 : 2,
              ),
              gap(),
              if (paired) row(4, shift, 5, quick) else ...[shift, gap(), quick],
              gap(),
              // The orders table has the whole width.
              orders,
              gap(),
              if (paired)
                row(3, chart, 2, activity)
              else ...[
                chart,
                gap(),
                activity,
              ],
              gap(),
              bills,
            ],
          ),
        ],
      ),
    );
  }
}

class _KpiRow extends StatelessWidget {
  const _KpiRow({
    required this.collections,
    required this.error,
    required this.columns,
  });
  final CashierCollections? collections;
  final String? error;
  final int columns;

  @override
  Widget build(BuildContext context) {
    final c = collections;
    if (error != null) {
      return CashierDashboardCard(
        child: Text(
          error!,
          key: const Key('home-kpi-error'),
          style: const TextStyle(color: AppColors.error),
        ),
      );
    }
    final cards = [
      _Kpi(
        key: const Key('kpi-cash'),
        icon: Icons.account_balance_wallet_outlined,
        label: 'Tiền mặt đã thu',
        value: c == null ? '…' : formatVnd(c.cash),
      ),
      _Kpi(
        key: const Key('kpi-qr'),
        icon: Icons.qr_code_2,
        label: 'Thanh toán QR',
        value: c == null ? '…' : formatVnd(c.qr),
        note: c != null && c.other > 0 ? 'Khác: ${formatVnd(c.other)}' : null,
      ),
      _Kpi(
        key: const Key('kpi-total'),
        icon: Icons.pie_chart_outline,
        label: 'Tổng thu đã xác nhận',
        value: c == null ? '…' : formatVnd(c.total),
        note: 'Không phải doanh thu thuần',
      ),
      _Kpi(
        key: const Key('kpi-count'),
        icon: Icons.receipt_long_outlined,
        label: 'Giao dịch hôm nay',
        value: c == null ? '…' : '${c.count}',
      ),
    ];
    // Rows of equal-height cards, `columns` per row.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < cards.length; i += columns)
          Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : _homeGap),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var j = 0; j < columns; j++) ...[
                    if (j > 0) const SizedBox(width: _homeGap),
                    Expanded(
                      child: i + j < cards.length
                          ? cards[i + j]
                          : const SizedBox.shrink(),
                    ),
                  ],
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _Kpi extends StatelessWidget {
  const _Kpi({
    required this.icon,
    required this.label,
    required this.value,
    this.note,
    super.key,
  });
  final IconData icon;
  final String label, value;
  final String? note;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: AppColors.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: AppColors.outlineVariant),
    ),
    child: Row(
      children: [
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            color: AppColors.primaryFixed,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: AppColors.primary),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.onSurfaceVariant,
                ),
              ),
              Text(
                value,
                style: const TextStyle(
                  fontFamily: 'SpaceGrotesk',
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (note != null)
                Text(
                  note!,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.outline,
                  ),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _QuickActions extends StatelessWidget {
  const _QuickActions({required this.controller, required this.columns});
  final DesktopCashierController controller;
  final int columns;

  @override
  Widget build(BuildContext context) {
    Widget item(String key, IconData icon, String label, VoidCallback onTap) =>
        Material(
          color: AppColors.surfaceContainerLow,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            key: Key(key),
            borderRadius: BorderRadius.circular(12),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              child: Row(
                children: [
                  Icon(icon, size: 22, color: AppColors.primary),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      label,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right,
                    size: 20,
                    color: AppColors.outline,
                  ),
                ],
              ),
            ),
          ),
        );
    final items = [
      item(
        'quick-new-order',
        Icons.shopping_cart_outlined,
        'Tạo đơn mới tại bàn',
        () => controller.showSection(CashierSection.tables),
      ),
      item(
        'quick-new-takeaway',
        Icons.shopping_bag_outlined,
        'Tạo đơn mang về',
        () {
          if (!controller.startTakeawayOrder()) {
            controller.showSection(CashierSection.takeaway);
          }
        },
      ),
      item(
        'quick-new-counter',
        Icons.storefront_outlined,
        'Tạo đơn tại quầy',
        () {
          if (!controller.startTakeawayOrder(atCounter: true)) {
            controller.showSection(CashierSection.takeaway);
          }
        },
      ),
      item(
        'quick-invoices',
        Icons.receipt_long_outlined,
        'Tra cứu hóa đơn',
        () => controller.showSection(CashierSection.orders),
      ),
      item(
        'quick-shifts',
        Icons.work_history_outlined,
        'Quản lý ca',
        () => controller.showSection(CashierSection.shifts),
      ),
    ];
    return CashierDashboardCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const CashierSectionTitle('Thao tác nhanh'),
          const SizedBox(height: 14),
          // Two buttons to a row in a wide window, one in a narrower one.
          for (var i = 0; i < items.length; i += columns)
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : 12),
              child: Row(
                children: [
                  for (var j = 0; j < columns; j++) ...[
                    if (j > 0) const SizedBox(width: 12),
                    Expanded(
                      child: i + j < items.length
                          ? items[i + j]
                          : const SizedBox.shrink(),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _PendingOrders extends StatelessWidget {
  const _PendingOrders({required this.controller});
  final DesktopCashierController controller;

  @override
  Widget build(BuildContext context) {
    final h = controller.history;
    final open = [
      for (final o in h.orders)
        if (isOpenOrder(o)) o,
    ];
    final filter = controller.homeFilter;
    final rows = [
      for (final o in open)
        if (filter.matches(o)) o,
    ];
    return CashierDashboardCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CashierSectionTitle(
            'Đơn hàng cần xử lý',
            action: TextButton(
              key: const Key('home-orders-all'),
              onPressed: () => controller.showSection(CashierSection.orders),
              child: const Text('Xem tất cả'),
            ),
          ),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final f in HomeOrderFilter.values)
                ChoiceChip(
                  key: Key('home-filter-${f.name}'),
                  selected: filter == f,
                  showCheckmark: false,
                  selectedColor: AppColors.primaryContainer,
                  backgroundColor: AppColors.surfaceContainerLowest,
                  labelStyle: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: filter == f ? Colors.white : AppColors.onSurface,
                  ),
                  onSelected: (_) => controller.setHomeFilter(f),
                  label: Text('${f.label} (${open.where(f.matches).length})'),
                ),
            ],
          ),
          const SizedBox(height: 14),
          const HomeOrdersHeader(),
          if (h.error != null && h.orders.isEmpty)
            Text(
              h.error!,
              key: const Key('home-orders-error'),
              style: const TextStyle(color: AppColors.error),
            )
          else if (h.loading && h.orders.isEmpty)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
            )
          else if (rows.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Center(
                child: Text(
                  'Không có đơn nào cần xử lý.',
                  key: Key('home-orders-empty'),
                  style: TextStyle(color: AppColors.onSurfaceVariant),
                ),
              ),
            ),
          for (final o in rows.take(8)) ...[
            Divider(
              height: 1,
              color: AppColors.outlineVariant.withValues(alpha: .5),
            ),
            HomeOrderRow(
              key: Key('home-order-${o.code}'),
              order: o,
              where: o.type == 'Takeaway'
                  ? (controller.history.isCounter(o) ? 'Tại quầy' : 'Mang về')
                  : o.tableCode == null
                  ? o.serviceLabel
                  : 'Bàn ${o.tableCode}',
              onTap: () {
                controller.history.select(o.id);
                controller.showSection(CashierSection.orders);
              },
            ),
          ],
        ],
      ),
    );
  }
}

/// Confirmed collections of the day by hour (cash and other), from the rows the Backend lists (at most the 100 newest).
class _HourlyChart extends StatelessWidget {
  const _HourlyChart({required this.collections, required this.error});
  final CashierCollections? collections;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final c = collections;
    final cash = <int, int>{};
    final other = <int, int>{};
    for (final row in c?.rows ?? const <JsonObject>[]) {
      final at = DateTime.tryParse('${row['paidAtUtc']}')?.toLocal();
      final amount = row['amount'];
      if (at == null || amount is! num) continue;
      final bucket = row['method'] == 'Cash' ? cash : other;
      bucket[at.hour] = (bucket[at.hour] ?? 0) + amount.toInt();
    }
    final hours = {...cash.keys, ...other.keys}.toList()..sort();
    final peak = hours.fold<int>(
      0,
      (m, h) => ((cash[h] ?? 0) + (other[h] ?? 0)) > m
          ? (cash[h] ?? 0) + (other[h] ?? 0)
          : m,
    );
    const height = 150.0;
    return CashierDashboardCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(
                child: CashierSectionTitle('Khoản thu theo giờ hôm nay'),
              ),
              _Legend(AppColors.primaryContainer, 'Tiền mặt'),
              const SizedBox(width: 12),
              _Legend(AppColors.secondaryContainer, 'QR / khác'),
            ],
          ),
          const SizedBox(height: 8),
          if (error != null)
            Text(error!, style: const TextStyle(color: AppColors.error))
          else if (hours.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 30),
              child: Center(
                child: Text(
                  'Chưa có khoản thu đã xác nhận trong hôm nay.',
                  key: Key('chart-empty'),
                  style: TextStyle(color: AppColors.onSurfaceVariant),
                ),
              ),
            )
          else ...[
            SizedBox(
              height: height + 44,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final h in hours)
                    Expanded(
                      child: Tooltip(
                        message:
                            '${h.toString().padLeft(2, '0')}:00\nTiền mặt: ${formatVnd(cash[h] ?? 0)}\nQR / khác: ${formatVnd(other[h] ?? 0)}\nTổng: ${formatVnd((cash[h] ?? 0) + (other[h] ?? 0))}',
                        child: Column(
                          key: Key('bar-$h'),
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Container(
                              width: 22,
                              height: height * (other[h] ?? 0) / peak,
                              color: AppColors.secondaryContainer,
                            ),
                            Container(
                              width: 22,
                              height: height * (cash[h] ?? 0) / peak,
                              color: AppColors.primaryContainer,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${h.toString().padLeft(2, '0')}:00',
                              style: const TextStyle(
                                fontSize: 10,
                                color: AppColors.outline,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (c != null && c.hasMore)
              const Text(
                'Biểu đồ theo 100 giao dịch gần nhất.',
                style: TextStyle(fontSize: 11, color: AppColors.outline),
              ),
          ],
        ],
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend(this.color, this.label);
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      const SizedBox(width: 4),
      Text(label, style: const TextStyle(fontSize: 12)),
    ],
  );
}

/// The shift of the signed-in cashier as the Backend reports it. Opening, closing and counting cash are not on this screen yet.
class _ShiftPanel extends StatelessWidget {
  const _ShiftPanel({
    required this.controller,
    required this.shift,
    required this.lastClosed,
    required this.error,
    required this.loading,
  });
  final DesktopCashierController controller;
  final JsonObject? shift, lastClosed;
  final String? error;
  final bool loading;

  Future<void> _open(BuildContext context) async {
    final input = await showOpenShiftDialog(context);
    if (input == null) return;
    await controller.payments.openShift(input.cash, input.note);
  }

  Future<void> _close(BuildContext context, JsonObject shift) async {
    final expected = shift['expectedCash'];
    final input = await showCloseShiftDialog(
      context,
      expected: expected is num ? expected.toInt() : 0,
    );
    if (input == null) return;
    await controller.payments.closeShift(shift, input.cash, input.note);
  }

  @override
  Widget build(BuildContext context) {
    final payments = controller.payments;
    final open = shift;
    final opened = DateTime.tryParse('${open?['openedAtUtc']}')?.toLocal();
    return CashierDashboardCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(child: CashierSectionTitle('Ca thu ngân của bạn')),
              DesktopChip(
                open != null ? 'ĐANG MỞ' : 'CHƯA MỞ CA',
                color: open != null
                    ? AppColors.tertiaryFixed
                    : AppColors.secondaryFixed,
                onColor: open != null
                    ? AppColors.tertiary
                    : AppColors.onSecondaryContainer,
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (error != null)
            Text(error!, style: const TextStyle(color: AppColors.error))
          else if (open != null) ...[
            Text(
              'Ca ${open['code'] ?? ''}${opened == null ? '' : ' · mở lúc ${mainTime(opened)}'}',
            ),
            const SizedBox(height: 4),
            _Money('Tiền đầu ca', open['openingCash']),
            _Money('Tiền mặt đã thu', open['cashCollected']),
            _Money('Tiền mặt dự kiến trong két', open['expectedCash']),
          ] else
            Text(
              loading
                  ? 'Đang tải…'
                  : lastClosed == null
                  ? 'Bạn chưa mở ca. Mở ca trên màn hình thu ngân trước khi nhận tiền mặt.'
                  : 'Ca gần nhất ${lastClosed!['code'] ?? ''} đã kết.',
              style: const TextStyle(color: AppColors.onSurfaceVariant),
            ),
          const SizedBox(height: 8),
          if (!payments.enabled)
            const Text(
              'Mở, kết ca và đếm tiền chưa được bật trên Windows cho bản này; dùng app điện thoại.',
              key: Key('shift-disabled'),
              style: TextStyle(fontSize: 12, color: AppColors.outline),
            )
          else ...[
            if (payments.shiftProblem != null)
              DesktopBanner(
                message: payments.shiftProblem!,
                isError: true,
                onClose: payments.dismissShift,
              ),
            if (payments.shiftNotice != null)
              DesktopBanner(
                message: payments.shiftNotice!,
                onClose: payments.dismissShift,
              ),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                if (payments.shiftUncertain)
                  FilledButton(
                    key: const Key('shift-retry'),
                    onPressed: payments.shiftBusy ? null : payments.retryShift,
                    child: const Text('Gửi lại đúng yêu cầu ca cũ'),
                  )
                else if (open == null && error == null && !loading)
                  FilledButton.icon(
                    key: const Key('shift-open'),
                    onPressed: payments.shiftBusy ? null : () => _open(context),
                    icon: const Icon(Icons.lock_open),
                    label: const Text('Mở ca'),
                  )
                else if (open != null && open['canClose'] == true)
                  OutlinedButton.icon(
                    key: const Key('shift-close'),
                    onPressed: payments.shiftBusy
                        ? null
                        : () => _close(context, open),
                    icon: const Icon(Icons.lock_outline),
                    label: const Text('Kết ca'),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Money extends StatelessWidget {
  const _Money(this.label, this.value);
  final String label;
  final Object? value;

  @override
  Widget build(BuildContext context) {
    final amount = value is num ? (value as num).toInt() : null;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          Text(
            formatVnd(amount),
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}
