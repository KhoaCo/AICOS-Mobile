import 'package:flutter/material.dart';

import '../models/authentication_models.dart';
import '../models/table_model.dart';
import '../repositories/table_detail_repository.dart';
import '../theme/app_theme.dart';
import '../widgets/serving/operational_refresh_scope.dart';
import '../widgets/table_detail/order_detail_sheet.dart';
import '../widgets/table_detail/order_round_card.dart';
import '../widgets/table_detail/table_information_card.dart';

/// A separate bill route; the caller owns the repository and payment contract.
class SessionBillDetailScreen extends StatefulWidget {
  const SessionBillDetailScreen({
    required this.repository,
    required this.summaryBuilder,
    this.paymentRequested = false,
    this.onDemoTools,
    this.canManageBill = false,
    super.key,
  });
  final TableDetailRepository repository;
  final Widget Function(TableModel table) summaryBuilder;
  final bool paymentRequested;
  final VoidCallback? onDemoTools;
  final bool canManageBill;

  @override
  State<SessionBillDetailScreen> createState() => _SessionBillDetailState();
}

class _SessionBillDetailState extends State<SessionBillDetailScreen> {
  late final _sessionId = widget.repository.table?.activeSessionId;
  Future<void> _refresh() async {
    try {
      await widget.repository.refresh();
    } on SessionExpiredException {
      if (mounted) {
        Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
      }
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _refresh();
    });
  }

  @override
  Widget build(BuildContext context) => OperationalRefreshScope(
    enabled: () => !widget.repository.isLoading,
    onRefresh: _refresh,
    child: AnimatedBuilder(
      animation: widget.repository,
      builder: (_, _) {
        final table = widget.repository.table;
        final changed = table?.activeSessionId != _sessionId;
        return Scaffold(
          appBar: AppBar(title: const Text('Hóa đơn phiên bàn')),
          body: RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                if (widget.repository.isLoading)
                  const LinearProgressIndicator(),
                if (table == null || changed)
                  const Text(
                    'Phiên bàn đã thay đổi hoặc không còn khả dụng. Quay lại để kiểm tra.',
                  ),
                if (widget.repository.loadError != null) ...[
                  const Text('Chưa tải được hóa đơn mới nhất.'),
                  TextButton(onPressed: _refresh, child: const Text('Thử lại')),
                ],
                if (table != null && !changed) ...[
                  TableInformationCard(
                    table: table,
                    unassignedLabel: 'Chưa có dữ liệu',
                  ),
                  const SizedBox(height: 16),
                  if (widget.onDemoTools != null)
                    const Text(
                      'Chế độ Demo — dữ liệu mô phỏng, chưa phải hóa đơn Backend.',
                      style: TextStyle(fontSize: 11, color: AppColors.outline),
                    ),
                  if (widget.paymentRequested)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 12),
                      child: Text(
                        'Kiểm tra hóa đơn mới nhất trước khi thu tiền. Không tạo giao dịch khi chưa xác minh được trạng thái.',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  for (var index = 0; index < table.orders.length; index++) ...[
                    OrderRoundCard(
                      index: index,
                      order: table.orders[index],
                      readOnly: true,
                      onAction: (_) => showModalBottomSheet<void>(
                        context: context,
                        isScrollControlled: true,
                        builder: (_) => OrderDetailSheet(
                          roundNumber: index + 1,
                          order: table.orders[index],
                          history: const [],
                          backendReadOnly: true,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  widget.summaryBuilder(table),
                  if (widget.canManageBill) ...[
                    const SizedBox(height: 16),
                    const Text(
                      'In hóa đơn',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Wrap(
                      spacing: 8,
                      children: [
                        OutlinedButton(
                          onPressed: null,
                          child: Text('In tạm tính'),
                        ),
                        OutlinedButton(
                          onPressed: null,
                          child: Text('In sau thanh toán'),
                        ),
                      ],
                    ),
                    const Text(
                      'Chưa có kết nối in hóa đơn phiên bàn.',
                      style: TextStyle(fontSize: 11, color: AppColors.outline),
                    ),
                  ],
                  if (widget.onDemoTools != null &&
                      widget.repository.loadError == null)
                    TextButton(
                      onPressed: widget.onDemoTools,
                      child: const Text('Công cụ bill Demo'),
                    ),
                ],
              ],
            ),
          ),
        );
      },
    ),
  );
}
