import 'package:flutter/foundation.dart';

import '../../models/customer/customer_models.dart';
import '../../models/customer/indoor_map_models.dart';
import '../../repositories/customer/customer_repository.dart';
import 'customer_context_controller.dart';

enum YouAreHereKind { none, found, missingPosition, otherFloor }

/// Where "Bạn đang ở đây" points: only a table that exists in the layout gets a marker; a table without position data
/// gets a message instead of a guessed marker.
class YouAreHere {
  const YouAreHere(this.kind, {this.table, this.session});
  final YouAreHereKind kind;
  final MapTable? table;
  final TableSession? session;
}

/// Map state for one branch: floor, highlighted facility and zoom (independent of page scroll, with +/−/reset).
class IndoorMapController extends ChangeNotifier {
  IndoorMapController(this._repository, this._context);
  final CustomerRepository _repository;
  final CustomerContextController _context;

  static const minScale = 1.0, maxScale = 4.0, zoomStep = 1.5;

  LoadStatus status = LoadStatus.idle;
  String? error;
  IndoorLayout? layout;
  String? selectedFloorId;
  FacilityType? selectedFacility;
  double scale = 1;

  Future<void> load() async {
    final branch = _context.branch;
    if (branch == null) return;
    status = LoadStatus.loading;
    error = null;
    notifyListeners();
    try {
      layout = await _repository.indoorLayout(branch.id);
      final session = _context.session;
      selectedFloorId =
          _floorOf(session)?.id ??
          (layout?.floors.isEmpty ?? true ? null : layout!.floors.first.id);
      status = LoadStatus.ready;
    } on CustomerApiException catch (e) {
      status = LoadStatus.error;
      error = e.message;
    }
    notifyListeners();
  }

  MapFloor? get floor => layout?.floorById(selectedFloorId);

  /// The floor the table stands on. Demo gives a floor id; the real Backend gives only the area name, which is the floor's label.
  MapFloor? _floorOf(TableSession? session) {
    if (session == null) return null;
    final byId = layout?.floorById(session.floorId);
    if (byId != null) return byId;
    final label = session.floorLabel.trim();
    if (label.isEmpty) return null;
    for (final floor in layout?.floors ?? const <MapFloor>[]) {
      if (floor.label == label) return floor;
    }
    return null;
  }

  YouAreHere get youAreHere {
    final session = _context.session;
    final current = floor;
    if (session == null ||
        session.branchId != layout?.branchId ||
        current == null) {
      return const YouAreHere(YouAreHereKind.none);
    }
    if (_floorOf(session)?.id != current.id) {
      return YouAreHere(YouAreHereKind.otherFloor, session: session);
    }
    final table = current.tableByCode(session.tableCode);
    return table == null
        ? YouAreHere(YouAreHereKind.missingPosition, session: session)
        : YouAreHere(YouAreHereKind.found, table: table, session: session);
  }

  void selectFloor(String id) {
    if (layout?.floorById(id) == null || id == selectedFloorId) return;
    selectedFloorId = id;
    // The highlighted facility is dropped when the new floor does not have it.
    if (selectedFacility != null &&
        !(floor?.facilityTypes.contains(selectedFacility) ?? false)) {
      selectedFacility = null;
    }
    scale = 1;
    notifyListeners();
  }

  void selectFacility(FacilityType? type) {
    selectedFacility = type == selectedFacility ? null : type;
    notifyListeners();
  }

  /// Applies a zoom factor within [minScale]..[maxScale]; returns the scale actually reached.
  double zoomBy(double factor) {
    scale = (scale * factor).clamp(minScale, maxScale);
    notifyListeners();
    return scale;
  }

  void resetZoom() {
    scale = 1;
    notifyListeners();
  }

  /// Gesture feedback from the viewer; keeps the +/− state in sync without re-notifying for tiny changes.
  void syncScale(double value) {
    final next = value.clamp(minScale, maxScale);
    if ((next - scale).abs() < .001) return;
    scale = next;
    notifyListeners();
  }

  bool get canZoomIn => scale < maxScale - .001;
  bool get canZoomOut => scale > minScale + .001;
}
