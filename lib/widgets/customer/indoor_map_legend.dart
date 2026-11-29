import 'package:flutter/material.dart';

import '../../controllers/customer/indoor_map_controller.dart';
import '../../models/customer/indoor_map_models.dart';
import '../../theme/app_theme.dart';

/// Legend + facility picker + "you are here" status. Chips are the accessible, full-size alternative to tapping the map.
class IndoorMapLegend extends StatelessWidget {
  const IndoorMapLegend({required this.controller, super.key});
  final IndoorMapController controller;

  @override
  Widget build(BuildContext context) {
    final floor = controller.floor;
    if (floor == null) return const SizedBox.shrink();
    final types = floor.facilityTypes.toList()
      ..sort((a, b) => a.index.compareTo(b.index));
    final selected = controller.selectedFacility;
    final matches = selected == null
        ? const <MapFacility>[]
        : floor.facilities.where((f) => f.type == selected).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _HereCard(here: controller.youAreHere),
        const SizedBox(height: 12),
        const Text(
          'Tiện ích trên tầng này',
          style: TextStyle(
            color: AppColors.primary,
            fontSize: 15,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        if (types.isEmpty)
          const Text(
            'Tầng này chưa có dữ liệu tiện ích.',
            style: TextStyle(color: AppColors.outline),
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final type in types)
                FilterChip(
                  key: ValueKey('legend-${type.name}'),
                  avatar: Icon(type.icon, size: 18),
                  label: Text(type.label),
                  selected: selected == type,
                  onSelected: (_) => controller.selectFacility(type),
                ),
            ],
          ),
        if (selected != null) ...[
          const SizedBox(height: 10),
          Container(
            key: const ValueKey('facility-info'),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.secondaryFixed.withValues(alpha: .6),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(selected.icon, color: AppColors.secondary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '${selected.label}: ${matches.length} vị trí được đánh dấu trên bản đồ'
                    '${matches.first.note == null ? '' : '. ${matches.first.note}'}.',
                    style: const TextStyle(fontSize: 13, height: 1.4),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 14),
        Wrap(
          spacing: 14,
          runSpacing: 6,
          children: [
            if (controller.layout?.occupancyKnown ?? true) ...const [
              _Key(
                color: Color(0xFFDDEFD3),
                border: Color(0xFF5E9B4A),
                label: 'Bàn trống',
              ),
              _Key(
                color: AppColors.secondaryContainer,
                border: AppColors.secondary,
                label: 'Đang sử dụng',
              ),
            ] else
              const _Key(
                color: AppColors.surfaceContainerHigh,
                border: AppColors.outline,
                label: 'Bàn',
              ),
            if (types.contains(FacilityType.aircon))
              const _Key(
                color: Color(0x333B7EA1),
                border: Color(0xFF3B7EA1),
                label: 'Khu máy lạnh',
              ),
            const _Key(
              color: AppColors.primary,
              border: AppColors.primary,
              label: 'Bàn của bạn',
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          (controller.layout?.versioned ?? true)
              ? 'Bản đồ phiên bản ${controller.layout?.version ?? '—'} · ${floor.label}'
              : '${floor.label} · sơ đồ theo vị trí bàn quán đã đặt, chỉ để tham khảo',
          style: const TextStyle(color: AppColors.outline, fontSize: 11),
        ),
      ],
    );
  }
}

class _Key extends StatelessWidget {
  const _Key({required this.color, required this.border, required this.label});
  final Color color, border;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 14,
        height: 14,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: border, width: 1.5),
        ),
      ),
      const SizedBox(width: 6),
      Flexible(child: Text(label, style: const TextStyle(fontSize: 12))),
    ],
  );
}

class _HereCard extends StatelessWidget {
  const _HereCard({required this.here});
  final YouAreHere here;

  @override
  Widget build(BuildContext context) {
    final (icon, text) = switch (here.kind) {
      YouAreHereKind.found => (
        Icons.place,
        'Bạn đang ở bàn ${here.session!.tableCode} · ${here.session!.floorLabel} · ${here.session!.zoneLabel}.',
      ),
      YouAreHereKind.otherFloor => (
        Icons.layers_outlined,
        'Bạn đang ở bàn ${here.session!.tableCode} thuộc ${here.session!.floorLabel}. Chọn tầng đó để xem vị trí.',
      ),
      YouAreHereKind.missingPosition => (
        Icons.location_off_outlined,
        'Bàn ${here.session!.tableCode} chưa có dữ liệu vị trí trên bản đồ, nên chưa đánh dấu "Bạn đang ở đây".',
      ),
      YouAreHereKind.none => (
        Icons.qr_code_2,
        'Quét QR tại bàn để thấy vị trí "Bạn đang ở đây" trên bản đồ.',
      ),
    };
    return Container(
      key: ValueKey('here-${here.kind.name}'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: here.kind == YouAreHereKind.found
            ? AppColors.primaryFixed
            : AppColors.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppColors.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontSize: 13, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}
