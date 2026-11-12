import 'package:flutter/material.dart';

import '../../models/takeaway_map_entry.dart';
import '../../models/takeaway_slots.dart';
import '../../theme/app_theme.dart';
import 'compact_table_grid.dart';
import 'takeaway_map_tile.dart';
import 'takeaway_empty_slot.dart';

/// MV numbers are stable within this mounted branch view, never database table IDs.
class TakeawayMapSection extends StatefulWidget {
  const TakeawayMapSection({
    required this.orders,
    required this.onOrder,
    required this.onCreate,
    this.query = '',
    this.error,
    this.onRetry,
    this.onMore,
    this.loading = false,
    this.onCreateOrder,
    super.key,
  });

  final List<TakeawayMapEntry> orders;
  final ValueChanged<String> onOrder;
  final VoidCallback onCreate;
  final String query;
  final String? error;
  final VoidCallback? onRetry, onMore;
  final bool loading;
  final Future<String?> Function()? onCreateOrder;

  @override
  State<TakeawayMapSection> createState() => _TakeawayMapSectionState();
}

class _TakeawayMapSectionState extends State<TakeawayMapSection> {
  final _slots = TakeawaySlots();
  int? _creatingSlot;

  Future<void> _create(int slot) async {
    if (_creatingSlot != null) return;
    if (widget.onCreateOrder == null) {
      widget.onCreate();
      return;
    }
    setState(() => _creatingSlot = slot);
    try {
      final id = await widget.onCreateOrder!();
      if (mounted && id != null) _slots.placeCreated(id, slot);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Chưa tạo được đơn. Ô mang về vẫn trống.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _creatingSlot = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    _slots.synchronize(widget.orders.map((e) => e.id), reserved: _creatingSlot);
    String label(TakeawayMapEntry e) => _slots.position(e.id) == null
        ? e.code
        : 'MV${_slots.position(e.id).toString().padLeft(2, '0')}';
    final query = widget.query.trim().toLowerCase();
    final visible = widget.orders
        .where(
          (e) =>
              query.isEmpty ||
              '${label(e)} ${e.code} ${e.searchText}'.toLowerCase().contains(
                query,
              ),
        )
        .toList();
    final positions = {
      for (final e in visible)
        if (_slots.position(e.id) != null) _slots.position(e.id)!: e,
    };
    final visibleSlots = [
      for (var i = 1; i <= TakeawaySlots.count; i++)
        if (positions.containsKey(i) ||
            query.isEmpty ||
            'mv${i.toString().padLeft(2, '0')}'.contains(query))
          i,
    ];
    final overflow = visible
        .where((e) => _slots.position(e.id) == null)
        .toList();
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.takeout_dining_outlined,
                size: 17,
                color: AppColors.primary,
              ),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  'MANG VỀ',
                  style: TextStyle(
                    color: AppColors.primary,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Tạo đơn mang về',
                onPressed: _creatingSlot == null ? widget.onCreate : null,
                icon: const Icon(Icons.add_circle_outline),
              ),
            ],
          ),
          if (widget.error != null)
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  widget.error!,
                  style: const TextStyle(fontSize: 11, color: AppColors.error),
                ),
                TextButton(
                  onPressed: widget.onRetry,
                  child: const Text('Thử lại'),
                ),
              ],
            ),
          if (visible.isEmpty &&
              visibleSlots.isEmpty &&
              widget.error == null &&
              !widget.loading)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                query.isEmpty
                    ? widget.onMore == null
                          ? 'Chưa có đơn mang về đang xử lý.'
                          : 'Chưa có đơn đang xử lý trong phần đã tải. Tải thêm để xem tiếp.'
                    : 'Không có đơn mang về phù hợp.',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.onSurfaceVariant,
                ),
              ),
            ),
          CompactTableGrid(
            itemCount: visibleSlots.length,
            itemBuilder: (_, index) {
              final number = visibleSlots[index];
              final entry = positions[number];
              if (entry != null) {
                return TakeawayMapTile(
                  entry: entry,
                  label: label(entry),
                  onPressed: () => widget.onOrder(entry.id),
                );
              }
              return TakeawayEmptySlot(
                number: number,
                loading: widget.loading || _creatingSlot == number,
                onCreate:
                    widget.loading ||
                        widget.error != null ||
                        _creatingSlot != null
                    ? null
                    : () => _create(number),
              );
            },
          ),
          if (overflow.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              'Đơn mang về khác (${overflow.length})',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            CompactTableGrid(
              itemCount: overflow.length,
              itemBuilder: (_, i) => TakeawayMapTile(
                entry: overflow[i],
                label: overflow[i].code,
                onPressed: () => widget.onOrder(overflow[i].id),
              ),
            ),
          ],
          if (widget.loading) const LinearProgressIndicator(),
          if (widget.onMore != null)
            Center(
              child: TextButton(
                onPressed: widget.loading ? null : widget.onMore,
                child: const Text('Tải thêm đơn mang về'),
              ),
            ),
        ],
      ),
    );
  }
}
