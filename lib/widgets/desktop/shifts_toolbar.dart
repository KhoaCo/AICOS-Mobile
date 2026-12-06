import 'package:flutter/material.dart';

import '../../desktop/desktop_shifts_controller.dart';
import '../../theme/app_theme.dart';

/// Above the shift table: the search (a code or a cashier) and the choice of open, closed or all shifts.
class ShiftsToolbar extends StatelessWidget {
  const ShiftsToolbar({required this.shifts, super.key});
  final DesktopShiftsController shifts;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
    child: Wrap(
      spacing: 10,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SizedBox(
          width: 250,
          child: TextField(
            key: const Key('shifts-search'),
            onChanged: shifts.setSearch,
            decoration: const InputDecoration(
              isDense: true,
              suffixIcon: Icon(Icons.search, size: 20),
              hintText: 'Tìm mã ca, thu ngân...',
              border: OutlineInputBorder(),
            ),
          ),
        ),
        for (final (key, label, value) in [
          ('all', 'Tất cả', null),
          ('open', 'Đang mở', 'OPEN'),
          ('closed', 'Đã kết ca', 'CLOSED'),
        ])
          ChoiceChip(
            key: Key('shifts-filter-$key'),
            selected: shifts.status == value,
            showCheckmark: false,
            selectedColor: AppColors.primaryContainer,
            backgroundColor: AppColors.surfaceContainerLowest,
            labelStyle: TextStyle(
              fontWeight: FontWeight.w700,
              color: shifts.status == value
                  ? Colors.white
                  : AppColors.onSurface,
            ),
            onSelected: (_) => shifts.setStatus(value),
            label: Text(label),
          ),
      ],
    ),
  );
}
