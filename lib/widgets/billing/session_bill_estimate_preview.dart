import 'package:flutter/material.dart';

import '../../models/session_bill_view.dart';
import '../../models/table_model.dart';
import '../../services/session_estimate_document.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import 'session_estimate_export.dart';

/// Customer-facing estimate preview. No debt row, print job or payment mutation.
class SessionBillEstimatePreview extends StatelessWidget {
  const SessionBillEstimatePreview({
    required this.table,
    required this.lines,
    required this.amounts,
    required this.preparedAt,
    this.branchName,
    this.staffName,
    super.key,
  });
  final TableModel table;
  final List<SessionBillLine> lines;
  final SessionBillAmounts amounts;
  final DateTime preparedAt;
  final String? branchName, staffName;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          const Text(
            'Xem trước tạm tính',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 320),
            child: Container(
              color: AppColors.surfaceContainerLowest,
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Image.asset(
                    'assets/images/aicos_staff_emblem.png',
                    height: 42,
                    errorBuilder: (_, _, _) =>
                        const Icon(Icons.local_cafe_outlined),
                  ),
                  const Text(
                    'AICOS Coffee',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                  ),
                  if (branchName != null)
                    Text(branchName!, textAlign: TextAlign.center),
                  const SizedBox(height: 10),
                  const Text(
                    'TẠM TÍNH – CHƯA XÁC MINH THANH TOÁN',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                  ),
                  const Text(
                    'Bản xem trước chưa có mã bill được xác minh.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 10, color: AppColors.outline),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Bàn: ${table.code} · ${table.areaName ?? table.area.label}',
                  ),
                  if (table.activeSessionId != null)
                    Text('Phiên: ${table.activeSessionId}'),
                  Text('Lập lúc: ${mainTime(preparedAt)}'),
                  if (staffName != null) Text('Người lập: $staffName'),
                  const Divider(height: 22),
                  for (final line in lines) ...[
                    Text(
                      line.item.name,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    if (line.item.options.isNotEmpty)
                      Text(
                        line.item.options,
                        style: const TextStyle(fontSize: 10),
                      ),
                    if (line.item.note?.isNotEmpty == true)
                      Text(
                        'Ghi chú: ${line.item.note}',
                        style: const TextStyle(fontSize: 10),
                      ),
                    _Line(
                      '${line.item.quantity} × ${formatVnd(line.item.unitPrice)}',
                      formatVnd(line.item.totalPrice),
                    ),
                    const SizedBox(height: 10),
                  ],
                  const Divider(),
                  for (final amount in {
                    'Tạm tính': amounts.subtotal,
                    'Giảm giá': amounts.discount,
                    'Thuế': amounts.tax,
                    'Phí dịch vụ': amounts.serviceFee,
                    'Tổng thanh toán': amounts.total,
                  }.entries)
                    _Line(amount.key, formatVnd(amount.value)),
                  const SizedBox(height: 16),
                  const Text('Cảm ơn quý khách!', textAlign: TextAlign.center),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Chưa gửi máy in. Cần xác minh hóa đơn và cấu hình thiết bị trước khi in.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 11, color: AppColors.outline),
          ),
          const OutlinedButton(onPressed: null, child: Text('Gửi máy in')),
          SessionEstimateExport(
            buildDocument: () => SessionEstimateDocument(
              table: table,
              lines: lines,
              amounts: amounts,
              preparedAt: preparedAt,
              branchName: branchName,
              staffName: staffName,
            ),
          ),
        ],
      ),
    ),
  );
}

class _Line extends StatelessWidget {
  const _Line(this.label, this.value);
  final String label, value;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        Expanded(child: Text(label, style: const TextStyle(fontSize: 11))),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: const TextStyle(fontFamily: 'SpaceGrotesk', fontSize: 11),
          ),
        ),
      ],
    ),
  );
}
