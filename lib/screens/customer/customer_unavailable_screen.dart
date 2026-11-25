import 'package:flutter/material.dart';

import '../../repositories/customer/customer_repository.dart';
import '../../widgets/aicos_logo.dart';
import '../../widgets/customer/customer_state_views.dart';

/// Main-API mode: the Guest/Customer contract is not connected, so nothing is faked — the screen says so.
class CustomerUnavailableScreen extends StatelessWidget {
  const CustomerUnavailableScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Khách hàng')),
    body: SafeArea(
      child: Column(
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 24),
            child: AicosLogo(width: 110),
          ),
          Expanded(
            child: CustomerEmptyView(
              icon: Icons.cloud_off_outlined,
              title: 'Chưa khả dụng',
              message: UnavailableCustomerRepository.message,
              actionLabel: 'Quay lại đăng nhập',
              onAction: () => Navigator.maybePop(context),
            ),
          ),
        ],
      ),
    ),
  );
}
