import 'package:flutter/material.dart';

import '../../models/authentication_models.dart';
import '../../models/main_kitchen_stickers.dart';

class MainKitchenStickerPreview extends StatefulWidget {
  const MainKitchenStickerPreview({required this.load, super.key});
  final Future<MainKitchenStickers> Function() load;

  @override
  State<MainKitchenStickerPreview> createState() => _StickerPreviewState();
}

class _StickerPreviewState extends State<MainKitchenStickerPreview> {
  late Future<MainKitchenStickers> _loading = widget.load();

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Tem từng ly')),
    body: FutureBuilder<MainKitchenStickers>(
      future: _loading,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          final error = snapshot.error;
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    error is AuthenticationException
                        ? error.message
                        : 'Không tải được dữ liệu tem. Vui lòng thử lại.',
                  ),
                  FilledButton(
                    onPressed: () {
                      final loading = widget.load();
                      setState(() {
                        _loading = loading;
                      });
                    },
                    child: const Text('Thử lại'),
                  ),
                ],
              ),
            ),
          );
        }
        final preview = snapshot.requireData;
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'Bản xem tem · Chưa xác minh trạng thái in. Chưa kết nối máy in tem.',
            ),
            const SizedBox(height: 12),
            for (final sticker in preview.stickers)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${preview.orderCode} · ${preview.locationLabel}'),
                      Text(
                        'Ly ${sticker['cupIndex']}/${sticker['totalCupsInOrder']} · ${sticker['productName']}',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      if (sticker['customizations'] case final String note
                          when note.trim().isNotEmpty)
                        Text(note),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    ),
  );
}
