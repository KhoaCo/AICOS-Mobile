import 'package:flutter/material.dart';

import '../../repositories/main_session_bill_repository.dart';
import '../../theme/app_theme.dart';

class SessionBillBackendPanel extends StatelessWidget {
  const SessionBillBackendPanel({
    required this.repository,
    required this.onRetry,
    required this.onRefresh,
    required this.onClose,
    this.onViewQr,
    this.onReviewDiscount,
    this.showClose = true,
    super.key,
  });
  final MainSessionBillRepository repository;
  final VoidCallback? onRetry, onRefresh, onClose;
  final VoidCallback? onViewQr;
  final VoidCallback? onReviewDiscount;
  final bool showClose;
  @override
  Widget build(BuildContext context) {
    final bill = repository.bill;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (repository.loading || repository.sending)
              const LinearProgressIndicator(),
            Text(
              bill?.label ?? 'Chưa xác minh hóa đơn',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            if (bill != null) SelectableText('Mã Bill: ${bill.id}'),
            if (bill?.discountReviewRequired == true) ...[
              const Text(
                'Bill đã đổi món. Kiểm tra và lưu lại giảm giá trước khi thu tiền.',
              ),
              TextButton.icon(
                onPressed: onReviewDiscount,
                icon: const Icon(Icons.percent),
                label: const Text('Kiểm tra giảm giá'),
              ),
            ],
            if (bill?.paid == true) ...[
              Text(
                '${bill!.payment!.method == 'Cash' ? 'Thu ngân xác nhận' : 'Nhân viên tạo giao dịch'}: ${repository.cashierName ?? 'Chưa xác minh tên'}',
              ),
              Text(
                'Phương thức: ${bill.payment!.method == 'Cash' ? 'Tiền mặt' : 'QR'}',
              ),
              SelectableText('Mã giao dịch: ${bill.payment!.reference}'),
            ],
            if (repository.closeError != null) Text(repository.closeError!),
            if (repository.error != null)
              Text(
                repository.error!,
                style: const TextStyle(color: AppColors.error),
              ),
            if (bill?.qrIsTest == true)
              const Text(
                'QR KIỂM THỬ — không sử dụng để thu tiền thật.',
                style: TextStyle(fontSize: 12, color: AppColors.error),
              ),
            if (bill?.pending == true) ...[
              const Text(
                'Đang chờ Backend xác minh. Không thu tiền mặt hoặc tạo QR khác.',
              ),
              SelectableText('Nội dung giao dịch: ${bill!.payment!.reference}'),
              if (bill.payment!.checkoutUrl != null)
                SelectableText('Thông tin QR: ${bill.payment!.checkoutUrl}'),
            ],
            if (bill?.paid == true && bill?.orderingAcknowledged == false)
              const Text(
                'Đã ghi nhận tiền, đang chờ đồng bộ vận hành. Không thu lại tiền.',
              ),
            if (bill?.needsReconciliation == true)
              const Text(
                'Có giao dịch cần đối soát. Liên hệ quản lý; không thu thêm hoặc đóng phiên.',
              ),
            if (bill?.payment?.status == 'FAILED')
              Text(
                bill?.effectiveQrProvider == 'PayOS'
                    ? 'Giao dịch payOS cần được kiểm tra trước khi thu lại tiền. Chưa tạo QR khác hoặc chuyển sang Cash.'
                    : 'Backend đã xác minh giao dịch không thành công. Có thể chọn phương thức và xác nhận lại.',
              ),
            for (final reason in repository.eligibility?.labels ?? <String>[])
              Text(reason, style: const TextStyle(fontSize: 11)),
            Wrap(
              spacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: onRefresh,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Kiểm tra trạng thái'),
                ),
                if (repository.hasUncertainRequest)
                  OutlinedButton(
                    onPressed: onRetry,
                    child: const Text('Gửi lại yêu cầu cũ'),
                  ),
                if (bill?.payment?.method == 'QR' && onViewQr != null)
                  OutlinedButton.icon(
                    onPressed: onViewQr,
                    icon: const Icon(Icons.qr_code_2),
                    label: const Text('Xem giao dịch QR'),
                  ),
                if (showClose && bill?.paid == true)
                  FilledButton.tonal(
                    onPressed: onClose,
                    child: const Text('Đóng phiên bàn'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
