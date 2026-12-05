import 'package:flutter/material.dart';

import '../../controllers/customer/indoor_map_controller.dart';
import '../../models/customer/indoor_map_models.dart';
import '../../theme/app_theme.dart';

/// Renders one floor from normalized layout data. Pan/pinch zoom stays inside the map; +/−/reset buttons make zoom
/// possible without gestures.
class IndoorMapView extends StatefulWidget {
  const IndoorMapView({required this.controller, super.key});
  final IndoorMapController controller;

  @override
  State<IndoorMapView> createState() => _IndoorMapViewState();
}

class _IndoorMapViewState extends State<IndoorMapView> {
  final _transform = TransformationController();
  Size _viewport = Size.zero;
  var _applying = false;

  IndoorMapController get _map => widget.controller;

  @override
  void initState() {
    super.initState();
    _transform.addListener(_onTransform);
    _map.addListener(_onMap);
  }

  @override
  void dispose() {
    _map.removeListener(_onMap);
    _transform.dispose();
    super.dispose();
  }

  void _onTransform() {
    if (_applying) return;
    _map.syncScale(_transform.value.getMaxScaleOnAxis());
  }

  /// Buttons/floor changes drive the matrix: zoom about the viewport centre, back to identity at 1x.
  void _onMap() {
    final current = _transform.value.getMaxScaleOnAxis();
    final target = _map.scale;
    if ((current - target).abs() < .001) return;
    _applying = true;
    if (target <= 1.001 || _viewport.isEmpty) {
      _transform.value = Matrix4.identity();
    } else {
      final centre = Offset(_viewport.width / 2, _viewport.height / 2);
      final factor = target / current;
      final zoom = Matrix4.identity()
        ..translateByDouble(centre.dx, centre.dy, 0, 1)
        ..scaleByDouble(factor, factor, 1, 1)
        ..translateByDouble(-centre.dx, -centre.dy, 0, 1);
      _transform.value = zoom * _transform.value;
    }
    _applying = false;
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _map,
    builder: (context, _) {
      final floor = _map.floor;
      if (floor == null) return const SizedBox.shrink();
      return LayoutBuilder(
        builder: (context, constraints) {
          _viewport = constraints.biggest;
          final width = constraints.maxWidth;
          final height = constraints.maxHeight;
          final mapW = width / height > floor.aspectRatio
              ? height * floor.aspectRatio
              : width;
          final mapH = mapW / floor.aspectRatio;
          return Stack(
            children: [
              Positioned.fill(
                child: ClipRect(
                  child: InteractiveViewer(
                    transformationController: _transform,
                    minScale: IndoorMapController.minScale,
                    maxScale: IndoorMapController.maxScale,
                    child: SizedBox(
                      width: width,
                      height: height,
                      child: Center(
                        child: SizedBox(
                          width: mapW,
                          height: mapH,
                          child: _Floor(
                            floor: floor,
                            map: _map,
                            width: mapW,
                            height: mapH,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(right: 4, bottom: 4, child: _ZoomControls(map: _map)),
            ],
          );
        },
      );
    },
  );
}

class _ZoomControls extends StatelessWidget {
  const _ZoomControls({required this.map});
  final IndoorMapController map;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white.withValues(alpha: .92),
    borderRadius: BorderRadius.circular(12),
    elevation: 2,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          key: const ValueKey('map-zoom-in'),
          tooltip: 'Phóng to',
          onPressed: map.canZoomIn
              ? () => map.zoomBy(IndoorMapController.zoomStep)
              : null,
          icon: const Icon(Icons.add),
          constraints: const BoxConstraints.tightFor(width: 48, height: 48),
        ),
        IconButton(
          key: const ValueKey('map-zoom-out'),
          tooltip: 'Thu nhỏ',
          onPressed: map.canZoomOut
              ? () => map.zoomBy(1 / IndoorMapController.zoomStep)
              : null,
          icon: const Icon(Icons.remove),
          constraints: const BoxConstraints.tightFor(width: 48, height: 48),
        ),
        IconButton(
          key: const ValueKey('map-zoom-reset'),
          tooltip: 'Về mặc định',
          onPressed: map.canZoomOut ? map.resetZoom : null,
          icon: const Icon(Icons.center_focus_strong_outlined),
          constraints: const BoxConstraints.tightFor(width: 48, height: 48),
        ),
      ],
    ),
  );
}

class _Floor extends StatelessWidget {
  const _Floor({
    required this.floor,
    required this.map,
    required this.width,
    required this.height,
  });
  final MapFloor floor;
  final IndoorMapController map;
  final double width, height;

  static bool _isZone(FacilityType type) =>
      type == FacilityType.aircon ||
      type == FacilityType.outdoor ||
      type == FacilityType.balcony;

  static Color _tint(FacilityType type) => switch (type) {
    FacilityType.aircon => const Color(0xFF3B7EA1),
    FacilityType.outdoor => AppColors.tertiary,
    FacilityType.balcony => const Color(0xFF6A8F3B),
    FacilityType.wc => const Color(0xFF6E5A9E),
    FacilityType.bar => AppColors.primaryContainer,
    FacilityType.cashier => AppColors.secondary,
    FacilityType.stairs => const Color(0xFF7A6E66),
    FacilityType.entrance => AppColors.error,
  };

  @override
  Widget build(BuildContext context) {
    final here = map.youAreHere;
    final tableSize = (width * .052).clamp(18.0, 40.0);
    final zones = floor.facilities.where((f) => _isZone(f.type));
    final points = floor.facilities.where((f) => !_isZone(f.type));
    final plantSize = (width * .045).clamp(16.0, 26.0);
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.primary, width: 3),
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          if (floor.tables.isEmpty && floor.facilities.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Quán chưa xếp bàn trên sơ đồ của tầng này.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.onSurfaceVariant),
                ),
              ),
            ),
          for (final f in zones) _facility(f, zone: true),
          for (final f in points) _facility(f, zone: false),
          for (final plant in floor.plants)
            Positioned(
              left: plant.x * width - plantSize / 2,
              top: plant.y * height - plantSize / 2,
              width: plantSize,
              height: plantSize,
              child: const _Plant(),
            ),
          for (final table in floor.tables)
            Positioned(
              left: table.x * width - tableSize * .8,
              top: table.y * height - tableSize * .8,
              width: tableSize * 1.6,
              height: tableSize * 1.6,
              child: _TableSquare(
                unit: tableSize,
                code: table.code,
                occupied: table.occupied,
                occupancyKnown: map.layout?.occupancyKnown ?? true,
                here:
                    here.kind == YouAreHereKind.found &&
                    here.table?.code == table.code,
              ),
            ),
          if (here.kind == YouAreHereKind.found)
            Positioned(
              left: (here.table!.x * width - 44).clamp(0.0, width - 88),
              top: (here.table!.y * height + tableSize / 2 + 2).clamp(
                0.0,
                height - 22,
              ),
              width: 88,
              height: 20,
              child: const _HereBubble(),
            ),
        ],
      ),
    );
  }

  Widget _facility(MapFacility f, {required bool zone}) {
    final selected = map.selectedFacility == f.type;
    final tint = _tint(f.type);
    return Positioned(
      left: f.x * width,
      top: f.y * height,
      width: f.w * width,
      height: f.h * height,
      child: Semantics(
        button: true,
        selected: selected,
        label: f.note == null ? f.type.label : '${f.type.label}, ${f.note}',
        child: GestureDetector(
          key: ValueKey('facility-${f.type.name}-${f.x}-${f.y}'),
          behavior: HitTestBehavior.opaque,
          onTap: () => map.selectFacility(f.type),
          child: Container(
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              color: tint.withValues(alpha: selected ? .5 : (zone ? .12 : .22)),
              borderRadius: BorderRadius.circular(zone ? 10 : 6),
              border: Border.all(
                color: selected ? AppColors.secondary : tint,
                width: selected ? 3 : 1,
              ),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: zone ? Alignment.topLeft : Alignment.center,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    f.type == FacilityType.entrance
                        ? Icons.arrow_upward
                        : f.type.icon,
                    size: 14,
                    color: tint,
                  ),
                  const SizedBox(width: 3),
                  Text(
                    f.type.label,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: tint,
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
}

class _Plant extends StatelessWidget {
  const _Plant();

  @override
  Widget build(BuildContext context) => const DecoratedBox(
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: Color(0xFF8DBE63),
      border: Border.fromBorderSide(
        BorderSide(color: Color(0xFF5E9B4A), width: 2),
      ),
    ),
  );
}

/// Square table with four chairs. Free = green, in use = orange (Demo data), yours = dark brown.
class _TableSquare extends StatelessWidget {
  const _TableSquare({
    required this.unit,
    required this.code,
    required this.occupied,
    required this.occupancyKnown,
    required this.here,
  });
  final String code;
  final double unit;

  /// [occupancyKnown] false (the real Backend): every table is drawn the same and nothing claims it is free or in use.
  final bool occupied, occupancyKnown, here;

  @override
  Widget build(BuildContext context) {
    final border = here
        ? AppColors.primary
        : !occupancyKnown
        ? AppColors.outline
        : occupied
        ? AppColors.secondary
        : const Color(0xFF5E9B4A);
    final fill = here
        ? AppColors.primary
        : !occupancyKnown
        ? AppColors.surfaceContainerHigh
        : occupied
        ? AppColors.secondaryContainer
        : const Color(0xFFDDEFD3);
    Widget chair({required bool vertical}) => Container(
      width: vertical ? unit * .2 : unit * .55,
      height: vertical ? unit * .55 : unit * .2,
      decoration: BoxDecoration(
        color: border.withValues(alpha: .55),
        borderRadius: BorderRadius.circular(3),
      ),
    );
    return Semantics(
      label:
          'Bàn $code${here ? ', bạn đang ở đây' : (!occupancyKnown ? '' : (occupied ? ', đang sử dụng' : ', còn trống'))}',
      child: Stack(
        alignment: Alignment.center,
        children: [
          Align(alignment: Alignment.topCenter, child: chair(vertical: false)),
          Align(
            alignment: Alignment.bottomCenter,
            child: chair(vertical: false),
          ),
          Align(alignment: Alignment.centerLeft, child: chair(vertical: true)),
          Align(alignment: Alignment.centerRight, child: chair(vertical: true)),
          FractionallySizedBox(
            widthFactor: .62,
            heightFactor: .62,
            child: Container(
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: fill,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: border, width: here ? 3 : 1.5),
              ),
              child: Padding(
                padding: const EdgeInsets.all(2),
                child: FittedBox(
                  child: Text(
                    code,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: here ? Colors.white : AppColors.onSurface,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HereBubble extends StatelessWidget {
  const _HereBubble();

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: AppColors.secondaryContainer,
      borderRadius: BorderRadius.circular(999),
    ),
    alignment: Alignment.center,
    child: const FittedBox(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 6),
        child: Text(
          'Bạn đang ở đây',
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w800,
            color: AppColors.onSecondaryContainer,
          ),
        ),
      ),
    ),
  );
}
