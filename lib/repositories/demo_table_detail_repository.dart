import 'package:flutter/foundation.dart';

import '../models/demo_table_repository.dart';
import '../models/table_model.dart';
import 'table_detail_repository.dart';
import 'table_repository.dart';

class DemoTableDetailRepository extends ChangeNotifier
    implements TableDetailRepository {
  DemoTableDetailRepository({required this.tableCode, TableRepository? tables})
    : _tables = tables ?? DemoTableRepository.instance {
    _tables.addListener(_relay);
  }

  final String tableCode;
  final TableRepository _tables;

  @override
  TableModel? get table => _tables.findByCode(tableCode);

  @override
  bool get isLoading => false;

  @override
  String? get loadError => null;

  @override
  bool get supportsMutations => true;

  @override
  Future<void> refresh() async {}

  @override
  void dispose() {
    _tables.removeListener(_relay);
    super.dispose();
  }

  void _relay() => notifyListeners();
}
