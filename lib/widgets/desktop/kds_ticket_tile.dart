import 'package:flutter/material.dart';

import '../../desktop/demo/demo_kitchen.dart';
import '../../models/barista_ticket.dart';
import '../../theme/app_theme.dart';
import 'desktop_state_views.dart';

/// One ticket in a queue column or list. It is a real focusable control: Tab reaches it, Enter/Space select it (selecting never starts work).
class KdsTicketTile extends StatelessWidget {
  const KdsTicketTile({
    required this.ticket,
    required this.selected,
    required this.onSelect,
    this.now,
    this.movedFrom,
    super.key,
  });

  final KdsTicket ticket;
  final bool selected;
  final VoidCallback onSelect;
  final DateTime? now;

  /// The table this ticket left when the cashier moved the session (shown until the barista says they know).
  final String? movedFrom;

  @override
  Widget build(BuildContext context) {
    final t = ticket.ticket;
    final created = ticket.createdAt;
    final minutes = created == null
        ? null
        : (now ?? DateTime.now()).difference(created).inMinutes;
    final late = (minutes ?? 0) >= 10;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: selected
            ? AppColors.primaryFixed
            : AppColors.surfaceContainerLowest,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: selected
                ? AppColors.primaryContainer
                : AppColors.outlineVariant,
            width: selected ? 2 : 1,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onSelect,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        t.code,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (minutes != null)
                      Text(
                        '$minutes phút',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: late ? AppColors.error : AppColors.outline,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${t.location}${ticket.area == null ? '' : ' · ${ticket.area}'}',
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    DesktopChip('${ticket.cups} món'),
                    if (ticket.pickupLabel != null)
                      DesktopChip(
                        'Đặt trước · ${ticket.pickupLabel}',
                        color: AppColors.secondaryContainer,
                        onColor: AppColors.onSecondaryContainer,
                      ),
                    if (movedFrom != null)
                      DesktopChip(
                        'Đổi từ bàn $movedFrom',
                        color: AppColors.tertiaryFixed,
                        onColor: AppColors.tertiary,
                      ),
                    DesktopChip(
                      t.label,
                      color: t.cancellationPending || t.hold != null
                          ? AppColors.errorContainer
                          : AppColors.secondaryFixed,
                      onColor: t.cancellationPending || t.hold != null
                          ? AppColors.onErrorContainer
                          : AppColors.onSecondaryContainer,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String kdsAcceptanceLine(BaristaTicket t) {
  final a = t.acceptance;
  if (a == null) return 'Chưa có ai tiếp nhận';
  return 'Tiếp nhận: ${a['acceptedName']} · ${baristaTime(a['acceptedAtUtc'])}';
}
