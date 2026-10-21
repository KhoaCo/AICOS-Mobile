import 'package:flutter/material.dart';

enum NotificationFilter { all, unread, urgent }

class NotificationFilterBar extends StatelessWidget {
  const NotificationFilterBar({
    required this.selected,
    required this.onSelected,
    super.key,
  });

  final NotificationFilter selected;
  final ValueChanged<NotificationFilter> onSelected;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
    child: SegmentedButton<NotificationFilter>(
      segments: const [
        ButtonSegment(value: NotificationFilter.all, label: Text('Tất cả')),
        ButtonSegment(
          value: NotificationFilter.unread,
          label: Text('Chưa đọc'),
        ),
        ButtonSegment(value: NotificationFilter.urgent, label: Text('Ưu tiên')),
      ],
      selected: {selected},
      onSelectionChanged: (value) => onSelected(value.first),
    ),
  );
}
