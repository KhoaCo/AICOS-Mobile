import 'package:flutter/foundation.dart';

import '../models/main_operations.dart';

/// Who took a collection: the code of its shift and the name of its cashier.
typedef TransactionOwner = ({String? shift, String? cashier});

/// Finds the shift and the cashier of the transaction open on the history page. The shifts the app already read are used first; a
/// shift that is not among them (an old one, or hidden by a filter on the shifts page) is read by its id, and a cashier without a shift
/// is named from the cashier id on the transaction. An answer is kept once it is whole; a failed read is tried again next time.
class TransactionOwners extends ChangeNotifier {
  TransactionOwners({
    required this.known,
    required this.readShift,
    required this.readName,
  });

  final List<JsonObject> Function() known;
  final Future<JsonObject> Function(String shiftId) readShift;
  final Future<String?> Function(String cashierId) readName;

  final Map<String, TransactionOwner> _owners = {};
  final Set<String> _asking = {};
  bool _disposed = false;

  /// The owner of [row] once it has been found, else null.
  TransactionOwner? of(JsonObject? row) =>
      row == null ? null : _owners['${row['eventId']}'];

  /// Starts finding the owner of [row] (nothing to do when it is known or being asked).
  Future<void> watch(JsonObject? row) async {
    if (row == null) return;
    final key = '${row['eventId']}';
    if (_owners.containsKey(key) || !_asking.add(key)) return;
    var whole = true;
    String? shift, cashier;
    final shiftId = row['shiftId'] as String?;
    final cashierId = row['cashierId'] as String?;
    if (shiftId != null) {
      var found = known().where((s) => s['id'] == shiftId).firstOrNull;
      if (found == null) {
        try {
          found = await readShift(shiftId);
        } catch (_) {
          whole = false;
        }
      }
      shift = found?['code'] as String?;
      cashier = found?['cashierName'] as String?;
    }
    if (cashier == null && cashierId != null) {
      try {
        cashier = await readName(cashierId);
      } catch (_) {
        whole = false;
      }
    }
    _asking.remove(key);
    if (_disposed) return;
    if (whole) _owners[key] = (shift: shift, cashier: cashier);
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
