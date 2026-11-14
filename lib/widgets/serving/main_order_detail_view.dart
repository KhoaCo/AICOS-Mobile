import 'package:flutter/material.dart';
import '../../models/main_operations.dart';
import '../../models/main_settlement.dart';
import '../../models/main_cash_payment.dart';
import '../billing/main_payment_history.dart';
import '../create_order/customization_options.dart';
import 'main_order_information_card.dart';
import 'main_order_item_card.dart';
import '../../theme/app_theme.dart';

class MainOrderDetailView extends StatelessWidget {
  const MainOrderDetailView({
    required this.order,
    required this.payments,
    required this.busy,
    required this.error,
    required this.onDeliver,
    this.settlement,
    this.settlementError,
    this.paymentHistoryError,
    this.onCash,
    this.cashPending = false,
    this.cashReceipt,
    this.cupServing,
    this.onRefresh,
    this.billStatusLabel,
    this.billMessage,
    super.key,
  });
  final MainOrder? order;
  final List<JsonObject> payments;
  final MainSettlement? settlement;
  final String? settlementError;
  final String? paymentHistoryError;
  final bool busy;
  final String? error;
  final VoidCallback? onDeliver;
  final VoidCallback? onCash;
  final bool cashPending;
  final MainCashReceipt? cashReceipt;
  final Widget? cupServing;
  final Future<void> Function()? onRefresh;
  final String? billStatusLabel, billMessage;
  @override
  Widget build(BuildContext context) {
    final content = ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        16,
        8,
        16,
        24 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        if (busy) const LinearProgressIndicator(),
        if (error != null)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.errorContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  error!,
                  style: const TextStyle(color: AppColors.onErrorContainer),
                ),
                if (onRefresh != null)
                  TextButton(
                    onPressed: busy ? null : onRefresh,
                    child: const Text('Thử tải lại'),
                  ),
              ],
            ),
          ),
        if (busy && order == null)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Đang tải chi tiết đơn hàng...',
              textAlign: TextAlign.center,
            ),
          ),
        if (!busy && order == null && error == null)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Chưa có dữ liệu đơn hàng. Kéo xuống để cập nhật.',
              textAlign: TextAlign.center,
            ),
          ),
        if (order case final current?) ...[
          MainOrderInformationCard(
            order: current,
            billStatusLabel: billStatusLabel,
          ),
          if (billMessage != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(billMessage!),
            ),
          const SizedBox(height: 16),
          ?cupServing,
          _SectionTitle(
            title: 'Danh sách món',
            subtitle: '${current.items.length} dòng món',
          ),
          if (current.items.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text('Chưa có chi tiết món từ hệ thống.'),
            ),
          for (final item in current.items) MainOrderItemCard(item: item),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 16,
              runSpacing: 8,
              children: [
                Text(
                  current.type == 'DineIn'
                      ? 'Giá trị lượt gọi món (tham khảo)'
                      : 'Tổng tiền đơn hàng',
                  style: const TextStyle(color: Colors.white),
                ),
                Text(
                  formatOrderMoney(current.amount),
                  style: const TextStyle(
                    color: Colors.white,
                    fontFamily: 'SpaceGrotesk',
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (onDeliver != null) ...[
            FilledButton.icon(
              onPressed: busy ? null : onDeliver,
              icon: const Icon(Icons.room_service_outlined),
              label: const Text('Xác nhận đã giao món'),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'Chỉ xác nhận sau khi khách nhận đủ món. Thao tác này không xác nhận thanh toán.',
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.onSurfaceVariant,
                ),
              ),
            ),
          ],
          const SizedBox(height: 8),
          if (current.type != 'DineIn') ...[
            const _SectionTitle(
              title: 'Thông tin thanh toán',
              subtitle: 'Theo dữ liệu hệ thống',
            ),
            if (paymentHistoryError case final message?)
              Text(
                message,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              )
            else
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: MainPaymentHistory(
                    showActions: false,
                    payments: payments,
                    settlement: settlement,
                    settlementError: settlementError,
                    onCash: busy ? null : onCash,
                    cashPending: cashPending,
                    cashReceipt: cashReceipt,
                  ),
                ),
              ),
          ],
        ],
      ],
    );
    return onRefresh == null
        ? content
        : RefreshIndicator(onRefresh: onRefresh!, child: content);
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, required this.subtitle});
  final String title, subtitle;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: AppColors.primary,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
        Text(
          subtitle,
          style: const TextStyle(
            color: AppColors.onSurfaceVariant,
            fontSize: 12,
          ),
        ),
      ],
    ),
  );
}
