import 'package:flutter/material.dart';

import '../models/authentication_models.dart';
import '../models/main_operations.dart';
import '../models/main_settlement.dart';
import '../repositories/main_operations_repository.dart';
import '../widgets/serving/main_order_detail_view.dart';

class MainOrderDetailScreen extends StatefulWidget {
  const MainOrderDetailScreen({
    required this.orderId,
    required this.branchId,
    required this.repository,
    super.key,
  });
  final String orderId, branchId;
  final MainOperationsRepository repository;
  @override
  State<MainOrderDetailScreen> createState() => _MainOrderDetailState();
}

class _MainOrderDetailState extends State<MainOrderDetailScreen> {
  MainOrder? _order;
  List<JsonObject> _payments = [];
  MainSettlement? _settlement;
  String? _settlementError;
  String? _error;
  bool _busy = false;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } on SessionExpiredException {
      if (mounted) {
        Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
      }
    } catch (failure) {
      if (mounted) {
        setState(
          () => _error = failure is AuthenticationException
              ? failure.message
              : 'Không tải được chi tiết đơn. Vui lòng thử lại.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _read() async {
    final order = await widget.repository.order(widget.orderId);
    final payments = await widget.repository.payments(
      widget.orderId,
      widget.branchId,
    );
    if (mounted) {
      setState(() {
        _order = order;
        _payments = payments;
        _settlement = null;
        _settlementError = null;
      });
    }
    try {
      final snapshot = await widget.repository.settlement(
        widget.orderId,
        widget.branchId,
      );
      if (mounted) setState(() => _settlement = snapshot);
    } on SessionExpiredException {
      rethrow;
    } catch (_) {
      if (mounted) {
        setState(
          () => _settlementError =
              'Chưa tải được kết quả đối soát. Vui lòng thử lại.',
        );
      }
    }
  }

  Future<void> _load() => _run(_read);
  Future<void> _deliver() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Khách đã nhận đủ món?'),
        content: const Text(
          'Thao tác này xác nhận giao món, không xác nhận thanh toán.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Quay lại'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Đã giao món'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _run(() async {
      await widget.repository.deliver(widget.orderId);
      await _read();
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Chi tiết đơn hàng'),
      actions: [
        IconButton(
          onPressed: _busy ? null : _load,
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: MainOrderDetailView(
      order: _order,
      payments: _payments,
      settlement: _settlement,
      settlementError: _settlementError,
      busy: _busy,
      error: _error,
      onDeliver:
          _order?.canDeliver == true &&
              widget.repository.identity.user?.canOperateCounter == true
          ? _deliver
          : null,
    ),
  );
}
