import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

/// "Quét mã QR trên bàn". The camera scanner comes with the Backend wiring (it needs a scanner package); until then the tester
/// picks a demo table or types the code printed under the QR. Pops the QR token / table code.
class TableScanSheet extends StatefulWidget {
  const TableScanSheet({required this.demoTables, super.key});

  final List<String> demoTables;

  @override
  State<TableScanSheet> createState() => _TableScanSheetState();
}

class _TableScanSheetState extends State<TableScanSheet> {
  final _code = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        12,
        20,
        20 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.outlineVariant,
                borderRadius: BorderRadius.circular(9),
              ),
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'Quét mã QR trên bàn',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          AspectRatio(
            aspectRatio: 1.6,
            child: Container(
              decoration: BoxDecoration(
                color: AppColors.onSurface,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    width: 130,
                    height: 130,
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: AppColors.secondaryContainer,
                        width: 3,
                      ),
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  const Positioned(
                    bottom: 12,
                    child: Text(
                      'Camera quét QR sẽ có khi nối Backend',
                      style: TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'Bản demo: chọn bàn để giả lập vừa quét',
            style: TextStyle(color: AppColors.onSurfaceVariant, fontSize: 13),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final table in widget.demoTables)
                ActionChip(
                  key: Key('scan-$table'),
                  avatar: const Icon(Icons.table_restaurant_outlined, size: 18),
                  label: Text('Bàn $table'),
                  onPressed: () => Navigator.pop(context, table),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _code,
                  textCapitalization: TextCapitalization.characters,
                  decoration: InputDecoration(
                    hintText: 'Hoặc nhập mã bàn',
                    isDense: true,
                    filled: true,
                    fillColor: AppColors.surfaceContainerLow,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide.none,
                    ),
                  ),
                  onSubmitted: (v) => v.trim().isEmpty
                      ? null
                      : Navigator.pop(context, v.trim()),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: () => _code.text.trim().isEmpty
                    ? null
                    : Navigator.pop(context, _code.text.trim()),
                child: const Text('Vào bàn'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
