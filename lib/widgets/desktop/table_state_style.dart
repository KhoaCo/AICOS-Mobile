import 'package:flutter/material.dart';

import '../../desktop/table_state.dart';
import '../../theme/app_theme.dart';

/// The colours and icon of each table state, shared by the legend, the cards, the floor plan and the detail so they always agree.
/// Green is free, amber has guests, lilac still owes, blue is paid and grey is out of service.
extension TableStateStyle on TableState {
  Color get color => switch (this) {
    TableState.free => const Color(0xFFE2F4DA),
    TableState.occupied => const Color(0xFFFCE8C8),
    TableState.unpaid => const Color(0xFFE9E3FA),
    TableState.paid => const Color(0xFFDCEBFA),
    TableState.outOfService => AppColors.surfaceContainerHigh,
  };

  /// The outline of a card of this state (the legend dot uses it too).
  Color get border => switch (this) {
    TableState.free => const Color(0xFF9CCB8A),
    TableState.occupied => const Color(0xFFE8B866),
    TableState.unpaid => const Color(0xFF9C8BD6),
    TableState.paid => const Color(0xFF8DB5E3),
    TableState.outOfService => AppColors.outlineVariant,
  };

  Color get onColor => switch (this) {
    TableState.free => const Color(0xFF2E6B2A),
    TableState.occupied => const Color(0xFF7A4E00),
    TableState.unpaid => const Color(0xFF4B3A93),
    TableState.paid => const Color(0xFF1F4B7A),
    TableState.outOfService => AppColors.onSurfaceVariant,
  };

  IconData get icon => switch (this) {
    TableState.free => Icons.table_restaurant_outlined,
    TableState.occupied => Icons.people_outline,
    TableState.unpaid => Icons.payments_outlined,
    TableState.paid => Icons.check_circle_outline,
    TableState.outOfService => Icons.block,
  };
}

/// A state as a small coloured label.
class TableStateChip extends StatelessWidget {
  const TableStateChip(this.state, {super.key});
  final TableState state;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: state.color,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: state.border),
    ),
    child: Text(
      state.label,
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        color: state.onColor,
      ),
    ),
  );
}

/// "Phiên đang mở": the table has an open session (its payment state is the other chip beside it). [empty] is the grey "Phiên không còn
/// đơn": the session is still open on the Backend but all its orders were cancelled.
class SessionOpenChip extends StatelessWidget {
  const SessionOpenChip({this.empty = false, super.key});
  final bool empty;

  @override
  Widget build(BuildContext context) {
    final ink = empty ? AppColors.onSurfaceVariant : const Color(0xFF2E6B1F);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: empty ? AppColors.surfaceContainerHigh : const Color(0xFFE2F4DA),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: empty ? AppColors.outlineVariant : const Color(0xFF9CCB8A),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            empty ? Icons.remove_circle_outline : Icons.check_circle_outline,
            size: 13,
            color: ink,
          ),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              empty ? 'Phiên không còn đơn' : 'Phiên đang mở',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
