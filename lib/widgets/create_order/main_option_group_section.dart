import 'package:flutter/material.dart';

import '../../models/order_creation_models.dart';
import 'customization_options.dart';
import 'topping_selector.dart';
import 'option_choice_tiles.dart';

/// Original option visuals, driven by server kinds/IDs and cardinality.
class MainOptionGroupSection extends StatefulWidget {
  const MainOptionGroupSection({
    required this.group,
    required this.selectedIds,
    required this.onToggle,
    super.key,
  });

  final ProductOptionGroup group;
  final Set<String> selectedIds;
  final ValueChanged<String> onToggle;

  @override
  State<MainOptionGroupSection> createState() => _MainOptionGroupSectionState();
}

class _MainOptionGroupSectionState extends State<MainOptionGroupSection>
    with AutomaticKeepAliveClientMixin {
  final _search = TextEditingController();
  bool _expanded = false;
  String _query = '';
  ProductOptionGroup get _group => widget.group;
  @override
  bool get wantKeepAlive => true;
  List<Topping> get _selected => _group.options
      .where((option) => widget.selectedIds.contains(option.id))
      .toList();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool _enabled(Topping option) {
    if (widget.selectedIds.contains(option.id)) return true;
    if (option.requiresOptionId != null &&
        !widget.selectedIds.contains(option.requiresOptionId)) {
      return false;
    }
    return _group.singleChoice || _selected.length < _group.maxSelect;
  }

  void _toggle(Topping option) {
    if (!_enabled(option)) return;
    if (_group.singleChoice &&
        _group.minSelect > 0 &&
        widget.selectedIds.contains(option.id)) {
      return;
    }
    widget.onToggle(option.id);
    if (_group.singleChoice) setState(() => _expanded = false);
  }

  String get _title => switch (_group.kind) {
    ProductOptionGroupKind.sugar => 'Lượng đường',
    ProductOptionGroupKind.ice => 'Lượng đá',
    ProductOptionGroupKind.topping => 'Topping & Thêm món',
    _ => _group.name,
  };

  IconData get _icon => switch (_group.kind) {
    ProductOptionGroupKind.sugar => Icons.cookie_outlined,
    ProductOptionGroupKind.ice => Icons.ac_unit,
    ProductOptionGroupKind.topping => Icons.local_florist_outlined,
    _ => Icons.tune,
  };

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (_group.kind == ProductOptionGroupKind.size) {
      final sizes = [
        for (final option in _group.options)
          ProductSize(
            id: option.id,
            name: option.name,
            extraPrice: option.price,
          ),
      ];
      return CustomizationSizeSelector(
        sizes: sizes,
        selected: sizes
            .where((size) => widget.selectedIds.contains(size.id))
            .firstOrNull,
        isRequired: _group.minSelect > 0,
        enabledFor: (size) =>
            _enabled(_group.options.firstWhere((o) => o.id == size.id)),
        onSelected: (size) =>
            _toggle(_group.options.firstWhere((o) => o.id == size.id)),
      );
    }
    final selected = _selected;
    final cost = selected.fold(0, (sum, option) => sum + option.price);
    final badge = selected.isEmpty
        ? (_group.kind == ProductOptionGroupKind.topping
              ? 'Chưa chọn topping'
              : 'Chưa chọn')
        : _group.singleChoice
        ? selected.first.name
        : '${selected.length} ${_group.kind == ProductOptionGroupKind.topping ? 'topping' : 'lựa chọn'} (+${formatOrderMoney(cost)})';
    final options = _group.options
        .where(
          (option) => normalizeVietnamese(
            option.name,
          ).contains(normalizeVietnamese(_query.trim())),
        )
        .toList();
    return CustomizationOptionAccordion(
      icon: _icon,
      title: _title,
      description: _group.singleChoice
          ? (_group.minSelect > 0 ? 'Bắt buộc chọn 1' : 'Tùy chọn tối đa 1')
          : _group.maxSelect >= _group.options.length && _group.minSelect == 0
          ? '${_group.options.length} lựa chọn · Chọn nhiều loại theo sở thích'
          : 'Chọn ${_group.minSelect}–${_group.maxSelect} lựa chọn',
      badge: badge,
      badgeActive: selected.isNotEmpty,
      expanded: _expanded,
      onToggle: () => setState(() => _expanded = !_expanded),
      child: _group.kind == ProductOptionGroupKind.topping
          ? ProductToppingSelector(
              searchController: _search,
              query: _query,
              recommended: const [],
              others: options,
              quantities: {for (final option in selected) option.id: 1},
              enabledFor: _enabled,
              onSearch: (value) => setState(() => _query = value),
              onClearSearch: () {
                _search.clear();
                setState(() => _query = '');
              },
              onChanged: (option, quantity) {
                if ((quantity > 0) != widget.selectedIds.contains(option.id)) {
                  _toggle(option);
                }
              },
            )
          : _group.singleChoice &&
                {
                  ProductOptionGroupKind.sugar,
                  ProductOptionGroupKind.ice,
                }.contains(_group.kind)
          ? OptionChoiceTiles(
              options: _group.options,
              selectedIds: widget.selectedIds,
              enabledFor: _enabled,
              onSelected: _toggle,
            )
          : Column(
              children: [
                for (final option in _group.options)
                  CustomizationSelectionRow(
                    label: option.price == 0
                        ? option.name
                        : '${option.name} (+${formatOrderMoney(option.price)})',
                    selected: widget.selectedIds.contains(option.id),
                    onTap: _enabled(option) ? () => _toggle(option) : null,
                  ),
              ],
            ),
    );
  }
}
