import 'package:flutter/material.dart';

import '../../models/barista_ticket.dart';

class BaristaTicketCard extends StatelessWidget {
  const BaristaTicketCard({
    required this.ticket,
    required this.onTap,
    this.area,
    super.key,
  });
  final BaristaTicket ticket;
  final VoidCallback onTap;
  final String? area;
  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      onTap: onTap,
      leading: const Icon(Icons.local_cafe_outlined),
      title: Text(
        ticket.code,
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
      subtitle: Text(
        '${ticket.location}${area == null ? '' : ' · $area'}\nXuống Bar: ${baristaTime(ticket.data['createdAtUtc'])} · ${ticket.data['totalCups']} món\n${ticket.label}${ticket.acceptance == null ? '' : '\n${ticket.acceptance!['acceptedName']}'}',
      ),
      isThreeLine: true,
      trailing: const Icon(Icons.chevron_right),
    ),
  );
}
