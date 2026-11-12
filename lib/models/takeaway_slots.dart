/// Local presentation positions only. Orders retain their real server identity.
class TakeawaySlots {
  static const count = 10;
  final Map<String, int> _positions = {};

  int? position(String id) => _positions[id];

  void synchronize(Iterable<String> orderIds, {int? reserved}) {
    final ids = orderIds.toSet();
    _positions.removeWhere((id, _) => !ids.contains(id));
    for (final id in ids) {
      if (_positions.containsKey(id)) continue;
      for (var slot = 1; slot <= count; slot++) {
        if (slot != reserved && !_positions.containsValue(slot)) {
          _positions[id] = slot;
          break;
        }
      }
    }
  }

  void placeCreated(String orderId, int slot) {
    if (slot < 1 || slot > count) throw RangeError.range(slot, 1, count);
    _positions.removeWhere((id, value) => id == orderId || value == slot);
    _positions[orderId] = slot;
  }
}
