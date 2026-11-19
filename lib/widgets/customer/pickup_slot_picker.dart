import 'package:flutter/material.dart';

import '../../models/customer_models.dart';
import '../../repositories/customer_repository.dart';
import '../../theme/app_theme.dart';
import 'customer_common.dart';

/// Hôm nay / Ngày mai, then the pickup times of the branch with how many orders each can still take.
class PickupSlotPicker extends StatefulWidget {
  const PickupSlotPicker({
    required this.repository,
    required this.branch,
    required this.selected,
    required this.onChanged,
    super.key,
  });

  final CustomerRepository repository;
  final CustomerBranch branch;
  final PickupSlot? selected;
  final ValueChanged<PickupSlot?> onChanged;

  @override
  State<PickupSlotPicker> createState() => _PickupSlotPickerState();
}

class _PickupSlotPickerState extends State<PickupSlotPicker> {
  var _tomorrow = false;
  Future<List<PickupSlot>>? _slots;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(PickupSlotPicker old) {
    super.didUpdateWidget(old);
    if (old.branch.id != widget.branch.id) _load();
  }

  void _load() {
    final now = DateTime.now();
    final day = _tomorrow ? now.add(const Duration(days: 1)) : now;
    setState(() {
      _slots = widget.repository.pickupSlots(widget.branch.id, day);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            for (final (label, tomorrow) in const [
              ('Hôm nay', false),
              ('Ngày mai', true),
            ])
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(label),
                  selected: _tomorrow == tomorrow,
                  onSelected: (_) {
                    _tomorrow = tomorrow;
                    widget.onChanged(null);
                    _load();
                  },
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          'Quán mở ${widget.branch.openingTime} - ${widget.branch.closingTime}, đặt trước tối thiểu 15 phút.',
          style: const TextStyle(
            color: AppColors.onSurfaceVariant,
            fontSize: 12,
          ),
        ),
        const SizedBox(height: 8),
        FutureBuilder<List<PickupSlot>>(
          future: _slots,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Padding(
                padding: EdgeInsets.all(12),
                child: LinearProgressIndicator(),
              );
            }
            final slots = snap.data ?? const [];
            if (slots.isEmpty) {
              return const Text(
                'Hôm nay đã hết giờ nhận. Chọn "Ngày mai" nhé.',
                style: TextStyle(color: AppColors.error, fontSize: 13),
              );
            }
            return SizedBox(
              height: 58,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: slots.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, i) {
                  final slot = slots[i];
                  final full = slot.remaining <= 0;
                  final on = widget.selected?.start == slot.start;
                  return ChoiceChip(
                    selected: on,
                    onSelected: full ? null : (_) => widget.onChanged(slot),
                    label: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          customerTime(slot.start),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          full ? 'Đã đầy' : 'Còn ${slot.remaining}',
                          style: const TextStyle(fontSize: 10),
                        ),
                      ],
                    ),
                  );
                },
              ),
            );
          },
        ),
      ],
    );
  }
}
