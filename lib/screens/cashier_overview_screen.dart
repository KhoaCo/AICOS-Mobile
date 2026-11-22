import 'package:flutter/material.dart';
import '../controllers/cashier_dashboard_controller.dart';
import '../models/cashier_dashboard_data.dart';
import '../widgets/cashier/cashier_payment_summary.dart';
import '../widgets/cashier/cashier_payment_chart.dart';
import '../widgets/cashier/cashier_recent_activity.dart';

class CashierOverviewScreen extends StatefulWidget {
  const CashierOverviewScreen({
    required this.controller,
    required this.branch,
    super.key,
  });
  final CashierDashboardController controller;
  final String branch;
  @override
  State<CashierOverviewScreen> createState() => _CashierOverviewState();
}

class _CashierOverviewState extends State<CashierOverviewScreen> {
  String _method = 'all';
  Future<void> _range() async {
    if (widget.controller.busy) return;
    final now = DateTime.now().toUtc().add(const Duration(hours: 7));
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year, now.month, now.day),
      initialDateRange: DateTimeRange(
        start: widget.controller.period.first,
        end: widget.controller.period.last,
      ),
      helpText: 'Khoản thu chi nhánh · Tối đa 93 ngày',
      cancelText: 'Quay lại',
      saveText: 'Áp dụng',
      confirmText: 'Xác nhận',
      fieldStartLabelText: 'Từ ngày',
      fieldEndLabelText: 'Đến ngày',
      errorFormatText: 'Ngày chưa đúng định dạng',
      errorInvalidRangeText: 'Ngày kết thúc phải từ ngày bắt đầu trở đi',
    );
    if (range == null || !mounted) return;
    if (range.end.difference(range.start).inDays >= 93) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Chọn khoảng ngày không quá 93 ngày.')),
      );
      return;
    }
    await widget.controller.load(range: CashierPeriod(range.start, range.end));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Tổng quan thu ngân'),
      actions: [
        IconButton(
          onPressed: widget.controller.busy ? null : _range,
          tooltip: 'Chọn khoảng ngày',
          icon: const Icon(Icons.calendar_month_outlined),
        ),
      ],
    ),
    body: AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final c = widget.controller;
        final activities = c.activities
            .where(
              (a) =>
                  _method == 'all' ||
                  a.financial &&
                      (_method == 'Cash'
                          ? a.title == 'Thanh toán tiền mặt'
                          : a.title.contains('QR')),
            )
            .take(100)
            .toList();
        return RefreshIndicator(
          onRefresh: c.load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                widget.branch,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 12),
              if (c.busy) const LinearProgressIndicator(),
              CashierPaymentSummary(
                data: c.collections,
                period: c.period,
                error: c.collectionsError,
              ),
              const SizedBox(height: 16),
              CashierPaymentChart(data: c.collections),
              const SizedBox(height: 16),
              Text(
                '${c.bills.length} Bill chờ đã tải; không phải tổng toàn chi nhánh.',
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                initialValue: _method,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Lọc hoạt động (không đổi tổng thu)',
                ),
                items: const [
                  DropdownMenuItem(
                    value: 'all',
                    child: Text('Tất cả hoạt động'),
                  ),
                  DropdownMenuItem(value: 'Cash', child: Text('Tiền mặt')),
                  DropdownMenuItem(value: 'QR', child: Text('QR đã xác nhận')),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _method = value);
                },
              ),
              const SizedBox(height: 12),
              CashierRecentActivity(activities: activities),
              if (c.collections?.hasMore == true)
                const Text(
                  'Hiển thị tối đa 100 giao dịch gần nhất trong phạm vi đã chọn.',
                ),
              TextButton(
                onPressed: c.busy ? null : c.load,
                child: const Text('Thử tải lại'),
              ),
            ],
          ),
        );
      },
    ),
  );
}
