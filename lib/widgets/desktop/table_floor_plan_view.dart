import 'package:flutter/material.dart';

import '../../desktop/desktop_cashier_controller.dart';
import '../../desktop/table_floor_plan.dart';
import '../../models/customer/indoor_map_models.dart';
import '../../theme/app_theme.dart';
import 'table_card.dart';

/// The 2D floor of one area: tables and facilities where the manager put them. The plan fills the width of its card up to [_maxCell]
/// pixels per cell and never goes under [_minCell]: in a narrow window it scrolls sideways instead of squeezing the tables.
class TableFloorPlanView extends StatefulWidget {
  const TableFloorPlanView({
    required this.controller,
    required this.plan,
    super.key,
  });
  final DesktopCashierController controller;
  final TableFloorPlan plan;

  @override
  State<TableFloorPlanView> createState() => _TableFloorPlanViewState();
}

class _TableFloorPlanViewState extends State<TableFloorPlanView> {
  static const _minCell = 64.0;
  static const _maxCell = 150.0;

  /// A cell is a little wider than tall, like a table seen from above.
  static const _aspect = .86;
  static const _pad = 8.0;
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  FacilityType? _kind(String type) => switch (type) {
    'Wc' => FacilityType.wc,
    'Bar' => FacilityType.bar,
    'Cashier' => FacilityType.cashier,
    'Stairs' => FacilityType.stairs,
    'Entrance' => FacilityType.entrance,
    'AirConditioned' => FacilityType.aircon,
    'Outdoor' => FacilityType.outdoor,
    'Balcony' => FacilityType.balcony,
    _ => null,
  };

  /// Zones (air-conditioned room, garden, balcony) lie behind the tables as a tint; the rest are blocks of the room.
  bool _isZone(FacilityType? kind) =>
      kind == FacilityType.aircon ||
      kind == FacilityType.outdoor ||
      kind == FacilityType.balcony;

  @override
  Widget build(BuildContext context) {
    final plan = widget.plan;
    return LayoutBuilder(
      builder: (context, box) {
        final cell = ((box.maxWidth - 2 * _pad - 4) / plan.columns).clamp(
          _minCell,
          _maxCell,
        );
        final height = cell * _aspect;
        final width = cell * plan.columns + 2 * _pad;
        final zones = [
          for (final f in plan.facilities)
            if (_isZone(_kind(f.facility.type))) f,
        ];
        final blocks = [
          for (final f in plan.facilities)
            if (!_isZone(_kind(f.facility.type))) f,
        ];
        final canvas = SizedBox(
          key: const Key('table-floor-plan'),
          width: width,
          height: height * plan.rows + 2 * _pad,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: const Color(0xFFFBF5EC),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFCDB8A6), width: 2),
            ),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                for (final f in zones) _zone(f, cell, height),
                for (final f in blocks) _block(f, cell, height),
                for (final t in plan.placed) _table(t, cell, height),
              ],
            ),
          ),
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Scrollbar(
              controller: _scroll,
              child: SingleChildScrollView(
                controller: _scroll,
                scrollDirection: Axis.horizontal,
                // Centered when there is room, scrollable from the left edge when there is not.
                child: ConstrainedBox(
                  constraints: BoxConstraints(minWidth: box.maxWidth),
                  child: Center(child: canvas),
                ),
              ),
            ),
            if (zones.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Khu vực: ${{for (final f in zones) f.facility.note ?? _kind(f.facility.type)!.label}.join(' · ')}',
                  key: const Key('table-floor-zones'),
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Positioned _at(
    PlacedFacility f,
    double cell,
    double height, {
    required Widget child,
    double inset = 3,
    Key? key,
  }) => Positioned(
    key: key,
    left: _pad + f.column * cell + inset,
    top: _pad + f.row * height + inset,
    width: f.columns * cell - 2 * inset,
    height: f.rows * height - 2 * inset,
    child: child,
  );

  Widget _zone(PlacedFacility f, double cell, double height) {
    final kind = _kind(f.facility.type);
    final tint = switch (kind) {
      FacilityType.aircon => const Color(0xFFE6F0F8),
      FacilityType.outdoor => const Color(0xFFE6F2E0),
      _ => const Color(0xFFF3EAD9),
    };
    return _at(
      f,
      cell,
      height,
      inset: 1,
      child: DecoratedBox(
        key: Key('facility-${f.facility.type}-${f.cellKey}'),
        decoration: BoxDecoration(
          color: tint,
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    );
  }

  Widget _block(PlacedFacility f, double cell, double height) {
    final kind = _kind(f.facility.type);
    final label = f.facility.note ?? kind?.label ?? f.facility.type;
    final entrance = kind == FacilityType.entrance;
    final bar = kind == FacilityType.bar || kind == FacilityType.cashier;
    return _at(
      f,
      cell,
      height,
      child: DecoratedBox(
        key: Key('facility-${f.facility.type}-${f.cellKey}'),
        decoration: BoxDecoration(
          color: bar ? const Color(0xFFEBD9C4) : const Color(0xFFF1E9DF),
          borderRadius: BorderRadius.circular(bar ? 14 : 10),
          border: Border.all(color: const Color(0xFFD9C3AE)),
        ),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    entrance
                        ? Icons.arrow_upward
                        : (kind?.icon ?? Icons.crop_square),
                    size: 22,
                    color: AppColors.primary,
                  ),
                  Text(
                    entrance || bar ? label.toUpperCase() : label,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _table(PlacedTable placed, double cell, double height) => Positioned(
    left: _pad + placed.column * cell + 5,
    top: _pad + placed.row * height + 5,
    width: cell * widget.plan.tableSpan - 10,
    height: height * widget.plan.tableSpan - 10,
    child: TableCard(controller: widget.controller, table: placed.table),
  );
}
