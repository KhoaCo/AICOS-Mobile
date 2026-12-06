import '../models/main_operations.dart';

/// A table on the plan: its cell counted from the top-left cell the plan uses.
class PlacedTable {
  const PlacedTable(this.table, this.column, this.row);
  final MainDiningTable table;
  final int column, row;
}

/// A facility (bar, cashier, toilets...) with the cells it covers, counted from the top-left cell the plan uses.
class PlacedFacility {
  const PlacedFacility(
    this.facility,
    this.column,
    this.row,
    this.columns,
    this.rows,
  );
  final MainAreaFacility facility;
  final int column, row, columns, rows;
}

/// The floor plan of one area, from the places the manager gave. It never hides a table: a table with no place (or one that shares a
/// cell with a table already placed) goes to [unplaced], and an area where nothing is placed has no plan at all ([hasPlan] is false), so
/// the screen shows its tables as a grid. The grid is the manager's (cells, not metres); only the part that is used is kept.
class TableFloorPlan {
  const TableFloorPlan._({
    required this.columns,
    required this.rows,
    required this.placed,
    required this.facilities,
    required this.unplaced,
  });

  /// Size of the used part of the grid, in cells.
  final int columns, rows;
  final List<PlacedTable> placed;
  final List<PlacedFacility> facilities;
  final List<MainDiningTable> unplaced;

  bool get hasPlan => placed.isNotEmpty;

  static TableFloorPlan of(MainTableArea area) {
    final taken = <(int, int)>{};
    final inPlace = <MainDiningTable>[];
    final unplaced = <MainDiningTable>[];
    for (final table in area.tables) {
      if (table.placed && taken.add((table.positionX!, table.positionY!))) {
        inPlace.add(table);
      } else {
        unplaced.add(table);
      }
    }
    if (inPlace.isEmpty) {
      return TableFloorPlan._(
        columns: 0,
        rows: 0,
        placed: const [],
        facilities: const [],
        unplaced: List.unmodifiable(area.tables),
      );
    }
    // The part of the grid that is used: every placed table and every cell a facility covers.
    final xs = [
      for (final t in inPlace) t.positionX!,
      for (final f in area.facilities) f.x,
    ];
    final ys = [
      for (final t in inPlace) t.positionY!,
      for (final f in area.facilities) f.y,
    ];
    final endXs = [
      for (final t in inPlace) t.positionX!,
      for (final f in area.facilities) f.x + f.width - 1,
    ];
    final endYs = [
      for (final t in inPlace) t.positionY!,
      for (final f in area.facilities) f.y + f.height - 1,
    ];
    final minX = xs.reduce((a, b) => a < b ? a : b);
    final minY = ys.reduce((a, b) => a < b ? a : b);
    final maxX = endXs.reduce((a, b) => a > b ? a : b);
    final maxY = endYs.reduce((a, b) => a > b ? a : b);
    return TableFloorPlan._(
      columns: maxX - minX + 1,
      rows: maxY - minY + 1,
      placed: [
        for (final t in inPlace)
          PlacedTable(t, t.positionX! - minX, t.positionY! - minY),
      ],
      facilities: [
        for (final f in area.facilities)
          PlacedFacility(f, f.x - minX, f.y - minY, f.width, f.height),
      ],
      unplaced: unplaced,
    );
  }
}
