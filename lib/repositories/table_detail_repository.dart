import 'package:flutter/foundation.dart';

import '../models/table_model.dart';

abstract interface class TableDetailRepository implements Listenable {
  TableModel? get table;
  bool get isLoading;
  String? get loadError;
  bool get supportsMutations;

  Future<void> refresh();

  void dispose();
}
