import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/barista_ticket.dart';
import '../../models/main_operations.dart';
import '../aicos_logo.dart';

class BaristaPrintPreview extends StatelessWidget {
  const BaristaPrintPreview({required this.preview, super.key});
  final JsonObject preview;
  @override
  Widget build(BuildContext context) {
    final doc = jsonObject(preview['document']);
    final labels = doc['kind'] == 'LABELS';
    return Scaffold(
      appBar: AppBar(title: Text(labels ? 'Xem tem dán ly' : 'Phiếu pha chế')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Center(child: AicosLogo(width: 80, monochrome: true)),
          Text(printStatusLabel(preview['status'])),
          const Text('Bản xem trước không xác nhận máy in đã in.'),
          for (final line in jsonObjects(doc['lines']))
            for (
              var copy = 0;
              copy < (labels ? line['copies'] as int : 1);
              copy++
            )
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(doc['brand'] as String),
                      Text('${doc['orderCode']} · ${doc['location']}'),
                      Text(
                        '${labels ? '' : '${line['copies']} × '}${line['name']}',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text('${line['options'] ?? 'Không ghi chú'}'),
                      Text('Giờ đặt: ${baristaTime(doc['orderedAtUtc'])}'),
                      if (!labels) ...[
                        Text('Tiếp nhận: ${baristaTime(doc['acceptedAtUtc'])}'),
                        Text('Barista: ${doc['acceptedName']}'),
                      ],
                    ],
                  ),
                ),
              ),
          OutlinedButton.icon(
            onPressed: () async {
              await Clipboard.setData(
                ClipboardData(text: preview['html'] as String),
              );
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Đã sao chép bản xem trước, không gửi máy in.',
                    ),
                  ),
                );
              }
            },
            icon: const Icon(Icons.copy),
            label: const Text('Sao chép bản xem trước'),
          ),
        ],
      ),
    );
  }
}
