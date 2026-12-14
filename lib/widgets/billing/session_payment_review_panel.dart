import 'package:flutter/material.dart';

import '../../models/session_payment_review.dart';
import '../../theme/app_theme.dart';

class SessionPaymentReviewPanel extends StatelessWidget {
  const SessionPaymentReviewPanel({
    required this.onCheck,
    this.review,
    this.busy = false,
    this.stale = false,
    this.error,
    super.key,
  });
  final VoidCallback? onCheck;
  final SessionPaymentReview? review;
  final bool busy, stale;
  final String? error;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 16),
    child: Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Đối soát giao dịch',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          const Text(
            'Chỉ kiểm tra số liệu đang được ghi nhận. Kết quả này chưa xác nhận hóa đơn đã thanh toán hoặc đủ điều kiện đóng phiên.',
            style: TextStyle(fontSize: 11, color: AppColors.onSurfaceVariant),
          ),
          if (stale)
            const Text(
              'Các lượt gọi món đã thay đổi. Cần kiểm tra lại.',
              style: TextStyle(fontSize: 11),
            ),
          if (error != null)
            Text(
              error!,
              style: const TextStyle(fontSize: 11, color: AppColors.error),
            ),
          if (!stale && review != null) ...[
            const SizedBox(height: 8),
            for (final reason in review!.closeEligibility?.labels ?? <String>[])
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(reason, style: const TextStyle(fontSize: 11)),
              ),
            if (review!.closeEligibility == null)
              const Text(
                'Chưa xác minh được điều kiện đóng phiên từ hệ thống.',
                style: TextStyle(fontSize: 11),
              ),
            if (review!.pending)
              const Text(
                'Có giao dịch đang chờ xác minh. Không thu thêm hoặc tạo giao dịch mới trước khi đối soát.',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.secondary,
                ),
              ),
            if (review!.needsReconciliation)
              const Text(
                'Có số liệu hoặc hoàn tiền cần đối soát. Liên hệ quản lý trước khi tiếp tục.',
                style: TextStyle(fontSize: 12, color: AppColors.error),
              ),
            if (review!.incomplete)
              const Text(
                'Chưa đọc đủ trạng thái của mọi lượt. Chưa thể xác minh kết quả thanh toán.',
                style: TextStyle(fontSize: 11),
              ),
            for (final line in review!.lines)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  '${line.orderCode} · ${line.settlement?.label ?? 'Chưa tải được kết quả'}',
                  style: const TextStyle(fontSize: 11),
                ),
              ),
          ],
          OutlinedButton.icon(
            onPressed: busy ? null : onCheck,
            icon: const Icon(Icons.fact_check_outlined, size: 18),
            label: Text(busy ? 'Đang kiểm tra…' : 'Kiểm tra giao dịch'),
          ),
        ],
      ),
    ),
  );
}
