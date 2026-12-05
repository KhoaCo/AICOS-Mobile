import 'package:flutter/material.dart';

import '../../controllers/customer/customer_context_controller.dart';
import '../../controllers/customer/customer_hub.dart';
import '../../controllers/customer/indoor_map_controller.dart';
import '../../theme/app_theme.dart';
import '../../widgets/customer/customer_state_views.dart';
import '../../widgets/customer/indoor_map_legend.dart';
import '../../widgets/customer/indoor_map_view.dart';

Future<void> openIndoorMap(BuildContext context, CustomerHub hub) =>
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => IndoorMapScreen(hub: hub)));

/// Indoor map of the selected branch: floor picker, zoomable map, legend, and "Bạn đang ở đây" from the scanned table.
class IndoorMapScreen extends StatefulWidget {
  const IndoorMapScreen({required this.hub, super.key});
  final CustomerHub hub;

  @override
  State<IndoorMapScreen> createState() => _IndoorMapScreenState();
}

class _IndoorMapScreenState extends State<IndoorMapScreen> {
  late final IndoorMapController _map = IndoorMapController(
    widget.hub.repository,
    widget.hub.context,
  )..load();

  @override
  void dispose() {
    _map.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Bản đồ quán')),
    body: SafeArea(
      child: ListenableBuilder(
        listenable: _map,
        builder: (context, _) => switch (_map.status) {
          LoadStatus.idle || LoadStatus.loading => const CustomerLoadingView(
            label: 'Đang tải bản đồ…',
          ),
          LoadStatus.error => CustomerErrorView(
            message: _map.error ?? 'Không tải được bản đồ.',
            onRetry: _map.load,
          ),
          LoadStatus.ready
              when _map.layout == null || _map.layout!.floors.isEmpty =>
            const CustomerEmptyView(
              icon: Icons.map_outlined,
              title: 'Chưa có bản đồ',
              message:
                  'Chi nhánh này chưa có dữ liệu bản đồ. Hãy hỏi nhân viên nếu bạn cần tìm vị trí.',
            ),
          LoadStatus.ready => _Body(map: _map),
        },
      ),
    ),
  );
}

class _Body extends StatelessWidget {
  const _Body({required this.map});
  final IndoorMapController map;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      // Two panes (map | legend) on tablets and on phones held sideways; one column otherwise.
      final twoPanes =
          constraints.maxWidth >= 840 ||
          constraints.maxWidth > constraints.maxHeight * 1.2;
      final mapBox = DecoratedBox(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.outlineVariant),
        ),
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: IndoorMapView(controller: map),
        ),
      );
      final legend = ListView(
        padding: const EdgeInsets.all(16),
        children: [IndoorMapLegend(controller: map)],
      );
      return Column(
        children: [
          _FloorPicker(map: map),
          Expanded(
            child: twoPanes
                ? Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 4, 8, 16),
                          child: mapBox,
                        ),
                      ),
                      SizedBox(width: 360, child: legend),
                    ],
                  )
                : Column(
                    children: [
                      SizedBox(
                        height: constraints.maxHeight * .5,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                          child: mapBox,
                        ),
                      ),
                      Expanded(child: legend),
                    ],
                  ),
          ),
        ],
      );
    },
  );
}

class _FloorPicker extends StatelessWidget {
  const _FloorPicker({required this.map});
  final IndoorMapController map;

  @override
  Widget build(BuildContext context) {
    final floors = map.layout!.floors;
    // As many floors as the shop has: the row scrolls sideways when they do not fit.
    return SingleChildScrollView(
      key: const ValueKey('floor-picker'),
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Row(
        children: [
          for (final floor in floors)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: _FloorPill(
                key: ValueKey('floor-${floor.id}'),
                label: floor.label,
                selected: floor.id == map.selectedFloorId,
                onTap: () => map.selectFloor(floor.id),
              ),
            ),
        ],
      ),
    );
  }
}

class _FloorPill extends StatelessWidget {
  const _FloorPill({
    required this.label,
    required this.selected,
    required this.onTap,
    super.key,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: label,
    excludeSemantics: true,
    child: Material(
      color: selected ? AppColors.primary : Colors.white,
      shape: StadiumBorder(
        side: BorderSide(
          color: selected ? AppColors.primary : AppColors.outlineVariant,
        ),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48, minWidth: 88),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: selected ? AppColors.onPrimary : AppColors.onSurface,
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
