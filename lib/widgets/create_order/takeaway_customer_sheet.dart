import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

class TakeawayCustomerSheet extends StatefulWidget {
  const TakeawayCustomerSheet({this.initialName = '', super.key});

  final String initialName;

  @override
  State<TakeawayCustomerSheet> createState() => _TakeawayCustomerSheetState();
}

class _TakeawayCustomerSheetState extends State<TakeawayCustomerSheet> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialName,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          14,
          16,
          16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Thông tin nhận món',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            const Text(
              'Đơn chỉ nhận trực tiếp tại quầy, không có địa chỉ giao hàng.',
              style: TextStyle(color: AppColors.onSurfaceVariant, fontSize: 11),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _controller,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Tên khách (không bắt buộc)',
                hintText: 'Để trống sẽ dùng “Khách lẻ”',
                prefixIcon: Icon(Icons.person_outline),
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.secondaryFixed.withValues(alpha: .4),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Row(
                children: [
                  Icon(
                    Icons.storefront_outlined,
                    color: AppColors.secondary,
                    size: 19,
                  ),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Hệ thống sẽ tạo mã nhận món sau khi gửi order đến Bar.',
                      style: TextStyle(fontSize: 10),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () =>
                    Navigator.pop(context, _controller.text.trim()),
                child: const Text('Tiếp tục xác nhận đơn'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
