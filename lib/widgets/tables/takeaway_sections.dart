import 'package:flutter/material.dart';

import '../../models/takeaway_map_entry.dart';
import '../../models/takeaway_order.dart';
import 'takeaway_map_section.dart';

class TakeawayOrderSection extends StatelessWidget {
  const TakeawayOrderSection({
    required this.orders,
    required this.onView,
    required this.onCreate,
    this.query = '',
    this.onCreateOrder,
    super.key,
  });

  final List<TakeawayOrder> orders;
  final ValueChanged<TakeawayOrder> onView;
  final VoidCallback onCreate;
  final String query;
  final Future<String?> Function()? onCreateOrder;

  @override
  Widget build(BuildContext context) => TakeawayMapSection(
    orders: orders.map(TakeawayMapEntry.demo).toList(),
    query: query,
    onCreate: onCreate,
    onCreateOrder: onCreateOrder,
    onOrder: (id) => onView(orders.firstWhere((order) => order.code == id)),
  );
}
