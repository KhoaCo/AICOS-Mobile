import 'package:flutter/material.dart';

import '../../models/order_creation_models.dart';
import '../../theme/app_theme.dart';
import 'customization_footer.dart';
import 'customization_header.dart';
import 'customization_options.dart';
import 'topping_selector.dart';
import 'main_product_options_sheet.dart';

class ProductCustomizationSheet extends StatefulWidget {
  const ProductCustomizationSheet({
    required this.product,
    required this.allowedToppings,
    required this.onSave,
    this.initialItem,
    super.key,
  });

  final Product product;
  final List<Topping> allowedToppings;
  final CartItem? initialItem;
  final ValueChanged<CartItem> onSave;

  @override
  State<ProductCustomizationSheet> createState() =>
      _ProductCustomizationSheetState();
}

class _ProductCustomizationSheetState extends State<ProductCustomizationSheet> {
  static const _sugarOptions = {
    '100%': '100% (Tiêu chuẩn)',
    '70%': '70% Đường',
    '50%': '50% Đường (Ít ngọt)',
    '30%': '30% Đường (Rất ít ngọt)',
    '0%': '0% Không đường',
  };
  static const _iceOptions = {
    'Bình thường': 'Bình thường (Chuẩn)',
    'Ít đá': 'Ít đá (50%)',
    'Không đá': 'Không đá',
    'Đá để riêng': 'Đá để ly riêng',
  };

  late ProductSize _size;
  late String? _sugar;
  late String? _ice;
  late int _quantity;
  late Map<String, int> _toppingQuantities;
  late final TextEditingController _noteController;
  late final TextEditingController _toppingSearchController;
  var _toppingQuery = '';
  var _sugarExpanded = false;
  var _iceExpanded = false;
  var _toppingExpanded = false;

  Map<String, String> get _availableSugarOptions =>
      widget.product.sugarOptions.isEmpty
      ? _sugarOptions
      : {
          for (final option in widget.product.sugarOptions)
            option.name: option.name,
        };

  Map<String, String> get _availableIceOptions =>
      widget.product.iceOptions.isEmpty
      ? _iceOptions
      : {
          for (final option in widget.product.iceOptions)
            option.name: option.name,
        };

  @override
  void initState() {
    super.initState();
    final initial = widget.initialItem;
    _size = initial?.size ?? widget.product.sizes.first;
    _sugar = widget.product.supportsSugar
        ? initial?.sugar ?? _availableSugarOptions.keys.first
        : null;
    _ice = widget.product.supportsIce
        ? initial?.ice ?? _availableIceOptions.keys.first
        : null;
    _quantity = initial?.quantity ?? 1;
    _toppingQuantities = {
      for (final item in initial?.toppings ?? const <CartTopping>[])
        item.topping.id: item.quantity,
    };
    _noteController = TextEditingController(text: initial?.note ?? '');
    _toppingSearchController = TextEditingController();
  }

  @override
  void dispose() {
    _noteController.dispose();
    _toppingSearchController.dispose();
    super.dispose();
  }

  int get _toppingQuantity =>
      _toppingQuantities.values.fold(0, (a, b) => a + b);
  int get _toppingPrice => widget.allowedToppings.fold(
    0,
    (sum, topping) =>
        sum + topping.price * (_toppingQuantities[topping.id] ?? 0),
  );
  int get _unitPrice => widget.product.price + _size.extraPrice + _toppingPrice;

  List<Topping> get _filteredToppings {
    final query = normalizeVietnamese(_toppingQuery.trim());
    return widget.allowedToppings
        .where((topping) => normalizeVietnamese(topping.name).contains(query))
        .toList();
  }

  void _changeTopping(Topping topping, int quantity) {
    setState(() {
      if (quantity <= 0) {
        _toppingQuantities.remove(topping.id);
      } else {
        _toppingQuantities[topping.id] = quantity.clamp(1, topping.maxQuantity);
      }
    });
  }

  void _save() {
    widget.onSave(
      CartItem(
        id: widget.initialItem?.id ?? '',
        product: widget.product,
        size: _size,
        sugar: _sugar,
        ice: _ice,
        toppings: [
          for (final topping in widget.allowedToppings)
            if ((_toppingQuantities[topping.id] ?? 0) > 0)
              CartTopping(
                topping: topping,
                quantity: _toppingQuantities[topping.id]!,
              ),
        ],
        note: _noteController.text,
        quantity: _quantity,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.product.backendOptions) {
      return MainProductOptionsSheet(
        product: widget.product,
        initial: widget.initialItem,
        onSave: widget.onSave,
      );
    }
    final recommended = _filteredToppings
        .where(
          (topping) => widget.product.suggestedToppingIds.contains(topping.id),
        )
        .toList();
    final others = _filteredToppings
        .where(
          (topping) => !widget.product.suggestedToppingIds.contains(topping.id),
        )
        .toList();
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: FractionallySizedBox(
          heightFactor: .88,
          child: Column(
            children: [
              ProductCustomizationHeader(product: widget.product),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
                  children: [
                    ProductSizeSelector(
                      product: widget.product,
                      selected: _size,
                      onSelected: (value) => setState(() => _size = value),
                    ),
                    if (widget.product.supportsSugar) ...[
                      const SizedBox(height: 12),
                      CustomizationOptionAccordion(
                        icon: Icons.cookie_outlined,
                        title: 'Lượng đường',
                        description: 'Tùy chọn độ ngọt',
                        badge: _availableSugarOptions[_sugar] ?? _sugar!,
                        expanded: _sugarExpanded,
                        onToggle: () =>
                            setState(() => _sugarExpanded = !_sugarExpanded),
                        child: Column(
                          children: [
                            for (final option in _availableSugarOptions.entries)
                              CustomizationSelectionRow(
                                label: option.value,
                                selected: _sugar == option.key,
                                onTap: () => setState(() {
                                  _sugar = option.key;
                                  _sugarExpanded = false;
                                }),
                              ),
                          ],
                        ),
                      ),
                    ],
                    if (widget.product.supportsIce) ...[
                      const SizedBox(height: 10),
                      CustomizationOptionAccordion(
                        icon: Icons.ac_unit,
                        title: 'Lượng đá',
                        description: 'Tùy chọn độ lạnh',
                        badge: _availableIceOptions[_ice] ?? _ice!,
                        expanded: _iceExpanded,
                        onToggle: () =>
                            setState(() => _iceExpanded = !_iceExpanded),
                        child: Column(
                          children: [
                            for (final option in _availableIceOptions.entries)
                              CustomizationSelectionRow(
                                label: option.value,
                                selected: _ice == option.key,
                                onTap: () => setState(() {
                                  _ice = option.key;
                                  _iceExpanded = false;
                                }),
                              ),
                          ],
                        ),
                      ),
                    ],
                    if (widget.allowedToppings.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      CustomizationOptionAccordion(
                        icon: Icons.local_florist_outlined,
                        title: 'Topping & Thêm món',
                        description: 'Tùy biến hương vị & số lượng',
                        badge: _toppingQuantity == 0
                            ? 'Chưa chọn topping'
                            : '$_toppingQuantity topping (+${formatOrderMoney(_toppingPrice)})',
                        badgeActive: _toppingQuantity > 0,
                        expanded: _toppingExpanded,
                        onToggle: () => setState(
                          () => _toppingExpanded = !_toppingExpanded,
                        ),
                        child: ProductToppingSelector(
                          searchController: _toppingSearchController,
                          query: _toppingQuery,
                          recommended: recommended,
                          others: others,
                          quantities: _toppingQuantities,
                          onSearch: (value) =>
                              setState(() => _toppingQuery = value),
                          onClearSearch: () {
                            _toppingSearchController.clear();
                            setState(() => _toppingQuery = '');
                          },
                          onChanged: _changeTopping,
                        ),
                      ),
                    ],
                    const SizedBox(height: 13),
                    const Text(
                      'Ghi chú cho Bar pha chế',
                      style: TextStyle(
                        color: AppColors.primary,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _noteController,
                      textInputAction: TextInputAction.done,
                      decoration: const InputDecoration(
                        hintText: 'Ví dụ: Kem để riêng, làm nóng, ít sữa...',
                        isDense: true,
                      ),
                    ),
                  ],
                ),
              ),
              ProductCustomizationFooter(
                quantity: _quantity,
                total: _unitPrice * _quantity,
                editing: widget.initialItem != null,
                onDecrease: _quantity > 1
                    ? () => setState(() => _quantity--)
                    : null,
                onIncrease: () => setState(() => _quantity++),
                onSave: _save,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
