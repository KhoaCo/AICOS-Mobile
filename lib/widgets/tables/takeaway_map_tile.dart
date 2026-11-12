import 'package:flutter/material.dart';

import '../../models/takeaway_map_entry.dart';
import '../../theme/app_theme.dart';

class TakeawayMapTile extends StatelessWidget {
  const TakeawayMapTile({
    required this.entry,
    required this.label,
    required this.onPressed,
    super.key,
  });

  final TakeawayMapEntry entry;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final color = entry.ready ? AppColors.tertiary : AppColors.secondary;
    return Material(
      color: color.withValues(alpha: .08),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        key: ValueKey('takeaway-order-${entry.id}'),
        onTap: onPressed,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(
            border: Border.all(color: color.withValues(alpha: .35)),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: color,
                        fontFamily: 'SpaceGrotesk',
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Icon(Icons.takeout_dining_outlined, size: 16, color: color),
                ],
              ),
              Text(
                entry.code,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontFamily: 'SpaceGrotesk', fontSize: 9),
              ),
              const SizedBox(height: 3),
              Expanded(
                child: Text(
                  entry.status,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: color,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                '${entry.time} · ${_money(entry.amount)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.onSurfaceVariant,
                  fontSize: 9,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                'Xem đơn ›',
                style: TextStyle(
                  color: color,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _money(int amount) =>
      '${amount.toString().replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.')}đ';
}
