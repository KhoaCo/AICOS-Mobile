import 'package:flutter/material.dart';

import '../../controllers/customer/customer_hub.dart';
import '../../models/customer/customer_models.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import '../../widgets/customer/customer_scope.dart';
import '../../widgets/customer/customer_state_views.dart';

/// "Đặt món thành công!" page after a submit. There is no payment in the app: it says the guest tells staff when they
/// want to pay, and offers to follow the order or go home.
Future<void> openOrderSuccess(
  NavigatorState navigator,
  CustomerHub hub,
  CustomerScope scope,
) {
  final order = hub.orders.lastSubmitted;
  if (order == null) return Future.value();
  return navigator.push(
    MaterialPageRoute<void>(
      builder: (_) => CustomerOrderSuccessScreen(
        hub: hub,
        order: order,
        onTrack: () => scope.goToTab(CustomerTab.orders),
        onHome: () => scope.goToTab(CustomerTab.home),
      ),
    ),
  );
}

class CustomerOrderSuccessScreen extends StatelessWidget {
  const CustomerOrderSuccessScreen({
    required this.hub,
    required this.order,
    required this.onTrack,
    required this.onHome,
    super.key,
  });
  final CustomerHub hub;
  final GuestOrder order;
  final VoidCallback onTrack, onHome;

  void _leave(BuildContext context, VoidCallback then) {
    Navigator.of(context).pop();
    then();
  }

  @override
  Widget build(BuildContext context) {
    final table = hub.context.session?.tableCode ?? '';
    final billTotal = hub.orders.bill?.total ?? order.total;
    return Scaffold(
      body: SafeArea(
        child: CustomerContentBox(
          maxWidth: 520,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 32, 20, 24),
            children: [
              const Icon(
                Icons.check_circle,
                size: 84,
                color: AppColors.tertiary,
              ),
              const SizedBox(height: 14),
              const Text(
                'Đặt món thành công!',
                key: ValueKey('order-success-title'),
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.primary,
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Đơn ${order.code} đã được tiếp nhận và đang chờ pha chế.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.onSurfaceVariant,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: _Tile(label: 'Bàn', value: table),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _Tile(
                      label: 'Tạm tính',
                      value: formatVnd(billTotal),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.secondaryFixed.withValues(alpha: .6),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.info_outline, color: AppColors.secondary),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Khi bạn muốn thanh toán, vui lòng báo nhân viên tại quán để được hỗ trợ.',
                        style: TextStyle(fontSize: 13, height: 1.4),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              FilledButton(
                key: const ValueKey('order-success-track'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                ),
                onPressed: () => _leave(context, onTrack),
                child: const Text('Theo dõi đơn hàng'),
              ),
              const SizedBox(height: 10),
              OutlinedButton(
                key: const ValueKey('order-success-home'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                ),
                onPressed: () => _leave(context, onHome),
                child: const Text('Về trang chủ'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.label, required this.value});
  final String label, value;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: AppColors.outlineVariant),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(color: AppColors.outline, fontSize: 12),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(
            color: AppColors.primary,
            fontFamily: 'SpaceGrotesk',
            fontSize: 20,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    ),
  );
}
