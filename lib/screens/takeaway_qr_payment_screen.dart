import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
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
              const Text(
                'QR THỬ NGHIỆM — KHÔNG CHUYỂN TIỀN THẬT',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              if (repo.busy) const LinearProgressIndicator(),
              if (repo.snapshot?['amount'] case final int amount)
                Text('Tổng thanh toán: ${formatVnd(amount)}'),
              Text(switch (repo.state) {
                'Creating' => 'Đang tạo QR · Vui lòng chờ',
                'Confirmed' => 'Backend đã xác nhận thanh toán',
                'Pending' => 'Đang chờ xác nhận từ provider thử nghiệm',
                'Failed' =>
                  'Provider báo thất bại. Cần kiểm tra trước khi thu lại tiền.',
                'None' => 'Chưa có giao dịch QR',
                _ => 'Chưa xác định kết quả · Đang phục hồi',
              }),
              if (repo.payload case final String data)
                Center(
                  child: QrImageView(
                    data: data,
                    size: 240,
                    backgroundColor: Colors.white,
                    semanticsLabel:
                        'Mã QR Mock thử nghiệm, không phải QR ngân hàng',
                  ),
                ),
              if (repo.error != null) Text(repo.error!),
              if (repo.canCreate)
                FilledButton(
                  onPressed: () => _run(repo.create),
                  child: const Text('Tạo QR thử nghiệm'),
                ),
              OutlinedButton(
                onPressed: repo.busy ? null : () => _run(repo.refresh),
                child: const Text('Kiểm tra lại trạng thái'),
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
