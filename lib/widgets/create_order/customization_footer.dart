import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import 'customization_options.dart';

class ProductCustomizationFooter extends StatelessWidget {
  const ProductCustomizationFooter({
    required this.quantity,
    required this.total,
    required this.editing,
    required this.onDecrease,
    required this.onIncrease,
    required this.onSave,
    this.enabled = true,
    super.key,
  });
  final int quantity;
  final int total;
  final bool editing;
  final VoidCallback? onDecrease;
  final VoidCallback onIncrease;
  final VoidCallback onSave;
  final bool enabled;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
    decoration: const BoxDecoration(
      color: Colors.white,
      border: Border(top: BorderSide(color: AppColors.surfaceContainerHighest)),
      boxShadow: [
        BoxShadow(
          color: Color(0x14000000),
          blurRadius: 8,
          offset: Offset(0, -2),
        ),
      ],
    ),
    child: LayoutBuilder(
      builder: (context, constraints) {
        final quantityControl = _QuantityControl(
          value: quantity,
          onDecrease: onDecrease,
          onIncrease: onIncrease,
        );
        final save = ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: FilledButton(
            onPressed: enabled ? onSave : null,
            child: OverflowBar(
              alignment: MainAxisAlignment.spaceBetween,
              overflowAlignment: OverflowBarAlignment.end,
              overflowSpacing: 6,
              children: [
                Text(
                  editing ? 'Lưu thay đổi' : 'Thêm vào giỏ',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  formatOrderMoney(total),
                  style: const TextStyle(
                    fontFamily: 'SpaceGrotesk',
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        );
        if (constraints.maxWidth <
            MediaQuery.textScalerOf(context).scale(260)) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(alignment: Alignment.centerLeft, child: quantityControl),
              const SizedBox(height: 8),
              save,
            ],
          );
        }
        return Row(
          children: [
            quantityControl,
            const SizedBox(width: 11),
            Expanded(child: save),
          ],
        );
      },
    ),
  );
}

class _QuantityControl extends StatelessWidget {
  const _QuantityControl({
    required this.value,
    required this.onDecrease,
    required this.onIncrease,
  });
  final int value;
  final VoidCallback? onDecrease;
  final VoidCallback onIncrease;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
      color: AppColors.surfaceContainer,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: AppColors.surfaceContainerHighest),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _QuantityButton(icon: Icons.remove, onPressed: onDecrease),
        SizedBox(
          width: 30,
          child: Text(
            '$value',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.primary,
              fontFamily: 'SpaceGrotesk',
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        _QuantityButton(icon: Icons.add, onPressed: onIncrease),
      ],
    ),
  );
}

class _QuantityButton extends StatelessWidget {
  const _QuantityButton({required this.icon, required this.onPressed});
  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 34,
    height: 34,
    child: IconButton(
      onPressed: onPressed,
      padding: EdgeInsets.zero,
      style: IconButton.styleFrom(
        backgroundColor: Colors.white,
        disabledBackgroundColor: AppColors.surfaceContainerHigh,
      ),
      icon: Icon(icon, size: 15),
    ),
  );
}
