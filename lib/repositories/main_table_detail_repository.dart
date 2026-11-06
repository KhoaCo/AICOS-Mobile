import 'package:flutter/foundation.dart';

import '../models/authentication_models.dart';
import '../models/main_operations.dart';
import '../models/table_model.dart';
import '../utils/display_formatters.dart';
import 'main_operations_repository.dart';
import 'table_detail_repository.dart';

class MainTableDetailRepository extends ChangeNotifier
    implements TableDetailRepository {
  MainTableDetailRepository(this.source, this.diningTable)
    : _table = diningTable.presentation();
  final MainOperationsRepository source;
  MainDiningTable diningTable;
  TableModel _table;
  final Map<String, String> orderIds = {};
  int? total, due;
  String? sessionId;
  bool _disposed = false;
  @override
  TableModel get table => _table;
  @override
  bool isLoading = false;
  @override
  String? loadError;
  @override
  bool get supportsMutations => false;

  @override
  Future<void> refresh() async {
    if (_disposed || isLoading) return;
    isLoading = true;
    loadError = null;
    notifyListeners();
    try {
      final currentTable = await source.table(
        diningTable.id,
        diningTable.branchId,
      );
      final sessions = await source.sessions(diningTable.branchId);
      final session = sessions
          .where((s) => s.tableId == diningTable.id)
          .firstOrNull;
      final bill = session == null ? null : await source.bill(session.id);
      final rounds = bill == null
          ? <JsonObject>[]
          : jsonObjects(bill['orders']);
      final names = await source.actors.names(
        rounds.map((r) => r['cashierId']).whereType<String>(),
      );
      if (_disposed) return;
      diningTable = currentTable;
      sessionId = session?.id;
      orderIds.clear();
      final orders = rounds.map((round) {
        final code = round['orderCode'] as String;
        orderIds[code] = round['orderId'] as String;
        final status = round['status'] as String;
        final cancelled = {
          'Cancelled',
          'NoShow',
          'Unfulfillable',
        }.contains(status);
        final delivered = round['deliveredAtUtc'] != null;
        final items = jsonObjects(round['items']);
        return TableOrderRound(
          code: code,
          itemCount: items.fold(
            0,
            (sum, item) => sum + (item['quantity'] as int),
          ),
          barStatus: switch (status) {
            'Preparing' => BarOrderStatus.preparing,
            'Ready' || 'Completed' => BarOrderStatus.completed,
            _ => BarOrderStatus.waiting,
          },
          amount: money(round['finalAmount']),
          orderedAt: mainTime(
            DateTime.parse(round['createdAtUtc'] as String).toLocal(),
          ),
          orderedBy: round['cashierId'] == null
              ? null
              : names[round['cashierId']] ??
                    'Nhân viên (ID): ${round['cashierId']}',
          barCompletedAt: round['readyAtUtc'] == null
              ? null
              : mainTime(
                  DateTime.parse(round['readyAtUtc'] as String).toLocal(),
                ),
          recordStatus: cancelled
              ? OrderRecordStatus.cancelled
              : OrderRecordStatus.active,
          items: items
              .map(
                (item) => OrderItem(
                  name: item['productName'] as String,
                  quantity: item['quantity'] as int,
                  unitPrice: money(item['unitPrice']),
                  options: jsonObjects(
                    item['options'] ?? [],
                  ).map((o) => o['name']).join(' · '),
                  note: item['note'] as String?,
                  status: cancelled
                      ? OrderItemStatus.cancelled
                      : delivered
                      ? OrderItemStatus.served
                      : switch (status) {
                          'Preparing' => OrderItemStatus.preparing,
                          'Ready' => OrderItemStatus.ready,
                          'Completed' => OrderItemStatus.served,
                          'Cancelled' => OrderItemStatus.cancelled,
                          _ => OrderItemStatus.waiting,
                        },
                ),
              )
              .toList(),
        );
      }).toList();
      _table = diningTable
          .presentation(session: session)
          .copyWith(orders: orders);
      total = bill == null ? null : money(bill['total']);
      due = bill == null ? null : money(bill['due']);
    } on SessionExpiredException {
      rethrow;
    } catch (failure) {
      if (!_disposed) {
        loadError = failure is AuthenticationException
            ? failure.message
            : 'Không tải được chi tiết bàn.';
      }
    } finally {
      if (!_disposed) {
        isLoading = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
