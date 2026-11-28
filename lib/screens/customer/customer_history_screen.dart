import 'package:flutter/material.dart';

import '../../controllers/customer/customer_context_controller.dart';
import '../../controllers/customer/customer_hub.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import '../../widgets/customer/customer_state_views.dart';

/// Order history of the signed-in customer. A guest never sees it; after logout it is cleared.
class CustomerHistoryScreen extends StatefulWidget {
  const CustomerHistoryScreen({required this.hub, super.key});
  final CustomerHub hub;

  @override
  State<CustomerHistoryScreen> createState() => _CustomerHistoryScreenState();
}

class _CustomerHistoryScreenState extends State<CustomerHistoryScreen> {
  CustomerHub get hub => widget.hub;

  @override
  void initState() {
    super.initState();
    // Orders placed since sign-in must be here: read again every time the screen opens.
    Future.microtask(() => hub.account.load(silent: true));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([hub.account, hub.context]),
    builder: (context, _) {
      final account = hub.account;
      return Scaffold(
        appBar: AppBar(title: const Text('Lịch sử đơn hàng')),
        body: SafeArea(
          child: !hub.context.isCustomer
              ? const CustomerEmptyView(
                  icon: Icons.lock_outline,
                  title: 'Cần đăng nhập',
                  message: 'Đăng nhập để xem lịch sử đơn hàng.',
                )
              : account.status == LoadStatus.error
              ? CustomerErrorView(
                  message: account.error ?? 'Không tải được lịch sử.',
                  onRetry: account.load,
                )
              : account.status != LoadStatus.ready
              ? const CustomerLoadingView()
              : account.history.isEmpty
              ? const CustomerEmptyView(
                  icon: Icons.history,
                  title: 'Chưa có đơn nào',
                  message: 'Các đơn bạn đã đặt sẽ hiện ở đây.',
                )
              : CustomerContentBox(
                  maxWidth: 640,
                  child: RefreshIndicator(
                    onRefresh: () => account.load(silent: true),
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(16),
                      children: [
                        for (final order in account.history)
                          Card(
                            elevation: 0,
                            color: Colors.white,
                            child: ListTile(
                              minVerticalPadding: 10,
                              leading: const Icon(
                                Icons.receipt_long_outlined,
                                color: AppColors.primary,
                              ),
                              title: Text(
                                '${order.code} · ${order.branchName}',
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              subtitle: Text(
                                '${mainTime(order.date)}\n${order.summary}',
                              ),
                              isThreeLine: true,
                              trailing: Text(
                                formatVnd(order.total),
                                style: const TextStyle(
                                  fontFamily: 'SpaceGrotesk',
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
        ),
      );
    },
  );
}
