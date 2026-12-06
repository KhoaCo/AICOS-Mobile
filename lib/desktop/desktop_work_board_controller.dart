import 'package:flutter/foundation.dart';

import '../models/main_operations.dart';
import 'desktop_orders_controller.dart';
import 'work_orders.dart';

/// The Đơn hàng page: the orders [source] has read (a list of its own, so the Hóa đơn page keeps its filters), narrowed by the chip, seven
/// to a page. The search and the day are the source's; changing either (or the chip) goes back to the first page. Reads only.
class DesktopWorkBoardController extends ChangeNotifier {
  DesktopWorkBoardController(this.source) {
    source.addListener(notifyListeners);
  }

  final DesktopOrdersController source;
  static const pageSize = 7;

  WorkFilter filter = WorkFilter.all;
  int page = 0;
  String? selectedId;
  bool _disposed = false;

  /// The loaded orders that match the search and the day, before the chip: what the chips' counts come from.
  List<MainOrder> get scoped => source.scoped;

  int countOf(WorkFilter f) => scoped.where(f.matches).length;

  List<MainOrder> get rows => [
    for (final o in scoped)
      if (filter.matches(o)) o,
  ];

  int get pageCount => (rows.length / pageSize).ceil().clamp(1, 1 << 20);

  List<MainOrder> get pageRows {
    final all = rows;
    final from = page.clamp(0, pageCount - 1) * pageSize;
    return all.skip(from).take(pageSize).toList();
  }

  MainOrder? byId(String? id) =>
      id == null ? null : source.orders.where((o) => o.id == id).firstOrNull;

  MainOrder? get selected => byId(selectedId);

  void select(String? id) {
    selectedId = id;
    notifyListeners();
  }

  void setFilter(WorkFilter next) {
    filter = next;
    page = 0;
    notifyListeners();
  }

  void setPage(int next) {
    page = next.clamp(0, pageCount - 1);
    notifyListeners();
  }

  void setSearch(String value) {
    page = 0;
    source.setSearch(value);
  }

  void setDay(OrdersDay day) {
    page = 0;
    source.setDay(day);
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    source.removeListener(notifyListeners);
    super.dispose();
  }
}
