import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../models/home_dashboard_data.dart';
import '../models/qr_order_request.dart';
import '../models/serving_task.dart';
import '../models/table_model.dart';
import '../services/authenticated_api_client.dart';
import 'staff_operations_repository.dart';
import 'table_repository.dart';

class ApiStaffOperationsRepository extends ChangeNotifier
    implements StaffOperationsRepository {
  ApiStaffOperationsRepository({
    required AuthenticatedApiClient client,
    required TableMapRepository tables,
  }) : _client = client,
       _tables = tables {
    _tables.addListener(_relayChanges);
  }

  final AuthenticatedApiClient _client;
  final TableMapRepository _tables;
  List<BarOrder> _barOrders = const [];
  bool _isLoading = false;
  String? _loadError;

  @override
  bool get isLoading => _isLoading;

  @override
  String? get loadError => _loadError ?? _tables.loadError;

  @override
  bool get supportsQrOrders => false;

  @override
  bool get supportsSupportRequests => false;

  @override
  bool get supportsPaymentQueue => false;

  @override
  bool get supportsReadyItems => false;

  @override
  bool get supportsTableOperations => false;

  @override
  List<TableModel> get tables => _tables.tables;

  @override
  List<ServingTask> get orderItems => const [];

  @override
  List<SupportRequest> get supportRequests => const [];

  @override
  List<QrOrderRequest> get qrOrders => const [];

  @override
  List<ServingTask> get readyItems => const [];

  @override
  List<TableModel> get pendingPaymentTables => const [];

  @override
  List<BarOrder> get barOrders => List.unmodifiable(_barOrders);

  @override
  int get unreadNotificationCount => 0;

  @override
  int get pendingSupportCount => 0;

  @override
  int get occupiedTableCount => _tables.countByStatus(TableStatus.occupied);

  @override
  int get totalTableCount => _tables.tables.length;

  @override
  int get newGuestTableCount => _tables.tables.where((table) {
    final duration = table.servingDuration();
    return table.status == TableStatus.occupied &&
        duration != null &&
        duration <= const Duration(minutes: 15);
  }).length;

  @override
  TableModel? findTableByCode(String code) => _tables.findByCode(code);

  @override
  TableOperationalStatus? operationalStatusFor(TableModel table) => null;

  @override
  int countByOperationalStatus(TableOperationalStatus status) => 0;

  @override
  bool acceptSupportRequest(int index) => false;

  @override
  bool acceptQrOrder(String code) => false;

  @override
  Future<void> refresh() async {
    _isLoading = true;
    _loadError = null;
    notifyListeners();
    try {
      await _tables.refresh();
      final response = await _client.get('/api/v1/kitchen/queue');
      if (response.statusCode != 200) {
        throw ApiRequestException(
          statusCode: response.statusCode,
          message: _problemMessage(response.body),
        );
      }
      _barOrders = _parseQueue(response.body);
    } on SessionExpiredException {
      rethrow;
    } on ApiRequestException catch (error) {
      _loadError = error.message;
    } on Object catch (error, stackTrace) {
      debugPrint('Failed to parse preparation queue: $error\n$stackTrace');
      _loadError = 'Dữ liệu hàng đợi Bar không hợp lệ. Vui lòng thử lại.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  static List<BarOrder> _parseQueue(String body) {
    final payload = jsonDecode(body);
    if (payload is! Map<String, dynamic> || payload['orders'] is! List) {
      throw const FormatException('Preparation orders are missing.');
    }
    return [for (final value in payload['orders'] as List) _parseOrder(value)];
  }

  static BarOrder _parseOrder(Object? value) {
    if (value is! Map<String, dynamic> || value['items'] is! List) {
      throw const FormatException('Invalid preparation order.');
    }
    final code = value['orderCode'] as String?;
    final orderType = value['orderType'] as String?;
    if (code == null || orderType == null) {
      throw const FormatException('Invalid preparation order fields.');
    }

    final items = <_PreparationItem>[];
    for (final itemValue in value['items'] as List) {
      if (itemValue is! Map<String, dynamic>) {
        throw const FormatException('Invalid preparation item.');
      }
      items.add(_PreparationItem.fromJson(itemValue));
    }
    final isPreparing = items.any((item) => item.status == 'PREPARING');
    final createdAt = DateTime.tryParse('${value['createdAt'] ?? ''}');
    return BarOrder(
      tableCode: '',
      orderCode: code.startsWith('#') ? code : '#$code',
      status: isPreparing ? 'Đang pha chế' : 'Chờ Bar',
      summary: items.isEmpty
          ? 'Chưa có món trong hàng đợi'
          : items
                .take(3)
                .map(
                  (item) =>
                      '${item.quantity}× ${item.name}${item.variant == null ? '' : ' (${item.variant})'}',
                )
                .join(', '),
      timeLabel: _timeLabel(createdAt),
      isPreparing: isPreparing,
      locationLabel: switch (orderType.toUpperCase()) {
        'TAKEAWAY' => 'Mang về · Nhận tại quầy',
        'DINE_IN' => 'Phục vụ tại bàn',
        _ => 'Order tại cửa hàng',
      },
    );
  }

  static String _timeLabel(DateTime? value) {
    if (value == null) return '--:--';
    final local = value.toLocal();
    return '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }

  static String _problemMessage(String body) {
    try {
      final payload = jsonDecode(body);
      if (payload is Map<String, dynamic>) {
        return payload['detail'] as String? ??
            payload['title'] as String? ??
            'Không thể tải hàng đợi Bar.';
      }
    } on FormatException {
      // Use the localized fallback for non-JSON gateway responses.
    }
    return 'Không thể tải hàng đợi Bar.';
  }

  void _relayChanges() => notifyListeners();
}

class _PreparationItem {
  const _PreparationItem({
    required this.name,
    required this.quantity,
    required this.status,
    this.variant,
  });

  factory _PreparationItem.fromJson(Map<String, dynamic> value) {
    final name = value['productName'] as String?;
    final quantity = value['quantity'];
    final status = value['status'] as String?;
    if (name == null || quantity is! int || status == null) {
      throw const FormatException('Invalid preparation item fields.');
    }
    return _PreparationItem(
      name: name,
      quantity: quantity,
      status: status.toUpperCase(),
      variant: value['variantName'] as String?,
    );
  }

  final String name;
  final int quantity;
  final String status;
  final String? variant;
}
