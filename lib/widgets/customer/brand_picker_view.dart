import 'package:flutter/material.dart';

import '../../models/customer_models.dart';
import '../../repositories/customer_repository.dart';
import '../../theme/app_theme.dart';

/// "Bạn muốn ghé quán nào?": the brands on AICOS. Points, vouchers and orders are kept per brand.
class BrandPickerView extends StatefulWidget {
  const BrandPickerView({
    required this.repository,
    required this.onPicked,
    super.key,
  });

  final CustomerRepository repository;
  final ValueChanged<CustomerBrand> onPicked;

  @override
  State<BrandPickerView> createState() => _BrandPickerViewState();
}

class _BrandPickerViewState extends State<BrandPickerView> {
  late final Future<List<CustomerBrand>> _brands = widget.repository.brands();
  var _query = '';

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<CustomerBrand>>(
      future: _brands,
      builder: (context, snap) {
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final q = _query.trim().toLowerCase();
        final brands = snap.data!
            .where((b) => q.isEmpty || b.name.toLowerCase().contains(q))
            .toList();
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'Bạn muốn ghé quán nào?',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Chọn quán để xem thực đơn, đặt mang đi và tích điểm. Bạn có thể đổi quán bất cứ lúc nào.',
              style: TextStyle(color: AppColors.onSurfaceVariant),
            ),
            const SizedBox(height: 12),
            TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: 'Tìm quán',
                prefixIcon: const Icon(Icons.search),
                isDense: true,
                filled: true,
                fillColor: AppColors.surfaceContainerLow,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 12),
            for (final brand in brands)
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainerLowest,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.surfaceContainerHighest),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 24,
                      backgroundColor: AppColors.primaryFixed,
                      child: Text(
                        brand.name.characters.first,
                        style: const TextStyle(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w700,
                          fontSize: 20,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            brand.name,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 16,
                            ),
                          ),
                          Text(
                            '${brand.branchCount} chi nhánh · ${brand.description}',
                            style: const TextStyle(
                              color: AppColors.onSurfaceVariant,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    FilledButton(
                      key: Key('brand-${brand.code}'),
                      onPressed: () => widget.onPicked(brand),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primaryContainer,
                      ),
                      child: const Text('Chọn quán'),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}
