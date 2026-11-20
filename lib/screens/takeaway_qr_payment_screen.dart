import 'package:flutter/material.dart';
import '../widgets/billing/payment_checkout_qr.dart';
import '../models/authentication_models.dart';
import '../repositories/main_takeaway_qr_repository.dart';
import '../utils/display_formatters.dart';
import '../widgets/billing/bill_page_header.dart';
import '../widgets/serving/operational_refresh_scope.dart';

class TakeawayQrPaymentScreen extends StatefulWidget {
  const TakeawayQrPaymentScreen({required this.repository, super.key});
  final MainTakeawayQrRepository repository;
  @override
  State<TakeawayQrPaymentScreen> createState() => _TakeawayQrPaymentState();
}

class _TakeawayQrPaymentState extends State<TakeawayQrPaymentScreen> {
  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
    } on SessionExpiredException {
      if (mounted) {
        Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
      }
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _run(widget.repository.refresh);
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: const BillPageHeader(title: 'QR đơn mang về'),
    body: OperationalRefreshScope(
      enabled: () =>
          !widget.repository.busy && widget.repository.state != 'Confirmed',
      onRefresh: () => _run(widget.repository.refresh),
      child: AnimatedBuilder(
        animation: widget.repository,
        builder: (context, _) {
          final repo = widget.repository;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                repo.production
                    ? 'Thanh toán chuyển khoản qua payOS'
                    : repo.sandbox
                    ? 'ZALOPAY SANDBOX — KHÔNG THANH TOÁN TIỀN THẬT'
                    : 'QR THỬ NGHIỆM — KHÔNG CHUYỂN TIỀN THẬT',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              if (repo.busy) const LinearProgressIndicator(),
              if (repo.snapshot != null && repo.snapshot!['available'] != true)
                Text(
                  'Backend chưa bật hoặc chưa cấu hình đầy đủ ${repo.production
                      ? 'payOS'
                      : repo.sandbox
                      ? 'ZaloPay sandbox'
                      : 'QR thử nghiệm'}. Chưa được tạo giao dịch; bạn vẫn có thể xem kết quả giao dịch cũ.',
                ),
              if (repo.snapshot?['amount'] case final int amount)
                Text('Tổng thanh toán: ${formatVnd(amount)}'),
              Text(switch (repo.state) {
                'Creating' => 'Đang tạo QR · Vui lòng chờ',
                'Confirmed' => 'Backend đã xác nhận thanh toán',
                'Pending' =>
                  repo.production
                      ? 'Đang chờ payOS xác nhận nhận tiền'
                      : 'Đang chờ xác nhận từ provider thử nghiệm',
                'Failed' =>
                  'Provider báo thất bại. Cần kiểm tra trước khi thu lại tiền.',
                'None' => 'Chưa có giao dịch QR',
                _ => 'Chưa xác định kết quả · Đang phục hồi',
              }),
              if (repo.payload case final String data)
                PaymentCheckoutQr(
                  data: data,
                  semanticsLabel: repo.production
                      ? 'Quét để mở trang thanh toán payOS'
                      : repo.sandbox
                      ? 'Quét để mở trang thanh toán ZaloPay sandbox'
                      : 'Mã QR Mock thử nghiệm, không phải QR ngân hàng',
                ),
              if (repo.error != null) Text(repo.error!),
              if (repo.canCreate)
                FilledButton(
                  onPressed: () => _run(repo.create),
                  child: Text(
                    repo.production
                        ? 'Tạo QR payOS'
                        : repo.sandbox
                        ? 'Tạo QR ZaloPay sandbox'
                        : 'Tạo QR thử nghiệm',
                  ),
                ),
              OutlinedButton(
                onPressed: repo.busy ? null : () => _run(repo.refresh),
                child: const Text('Kiểm tra lại trạng thái'),
              ),
              if ((repo.sandbox || repo.production) &&
                  repo.snapshot?['attempt'] != null &&
                  repo.state != 'Confirmed')
                OutlinedButton(
                  onPressed: repo.busy ? null : () => _run(repo.queryProvider),
                  child: Text(
                    repo.production
                        ? 'Đối soát với payOS'
                        : 'Đối soát với ZaloPay sandbox',
                  ),
                ),
              if (repo.production)
                const Text(
                  'QR mở trang thanh toán payOS. Kiểm tra đúng tài khoản nhận và số tiền trước khi chuyển.',
                ),
              const Text(
                'Không xác nhận nhận tiền tại Mobile. Thoát trang không hủy giao dịch và không đóng phiên.',
              ),
            ],
          );
        },
      ),
    ),
  );
}
