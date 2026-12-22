import '../models/main_operations.dart';

/// One cell of the website's floor editor, in its layout units.
const layoutUnitsPerCell = 40;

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
///
/// The website's floor editor saves a table in layout units ([layoutUnitsPerCell] to a cell) where it was dropped, not on a cell. Such a
/// plan is drawn tidy: its tables keep their order across and down the floor but stand on even cells next to each other, without the empty
/// floor between them, and its facilities (placed in cells, so they no longer line up with the tables) are left out. An older plan whose
/// tables all sit below one cell's worth of units is in cells, as the website reads it too, and is drawn as it is.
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
    if (inPlace.isNotEmpty &&
        inPlace.any(
          (t) =>
              t.positionX! >= layoutUnitsPerCell ||
              t.positionY! >= layoutUnitsPerCell,
        )) {
      return _tidy(inPlace, unplaced);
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

  /// Tables placed in layout units, on even cells: a column for each place across the floor and a row for each place down it, places
  /// closer than half a cell being one. Two tables that land on one cell stand side by side in that row.
  static TableFloorPlan _tidy(
    List<MainDiningTable> inPlace,
    List<MainDiningTable> unplaced,
  ) {
    List<int> ranks(List<int> values) {
      final sorted = values.toSet().toList()..sort();
      final rankOf = <int, int>{};
      var rank = -1;
      int? last;
      for (final v in sorted) {
        if (last == null || v - last >= layoutUnitsPerCell / 2) rank++;
        rankOf[v] = rank;
        last = v;
      }
      return [for (final v in values) rankOf[v]!];
    }

    final columnOf = ranks([for (final t in inPlace) t.positionX!]);
    final rowOf = ranks([for (final t in inPlace) t.positionY!]);
    final order = [for (var i = 0; i < inPlace.length; i++) i]
      ..sort((a, b) {
        final byRow = rowOf[a].compareTo(rowOf[b]);
        if (byRow != 0) return byRow;
        final byColumn = columnOf[a].compareTo(columnOf[b]);
        if (byColumn != 0) return byColumn;
        return inPlace[a].positionX!.compareTo(inPlace[b].positionX!);
      });
    final taken = <(int, int)>{};
    final placed = <PlacedTable>[];
    for (final i in order) {
      var column = columnOf[i];
      while (!taken.add((column, rowOf[i]))) {
        column++;
      }
      placed.add(PlacedTable(inPlace[i], column, rowOf[i]));
    }
    return TableFloorPlan._(
      columns: placed.map((p) => p.column).reduce((a, b) => a > b ? a : b) + 1,
      rows: placed.map((p) => p.row).reduce((a, b) => a > b ? a : b) + 1,
      placed: placed,
      facilities: const [],
      unplaced: unplaced,
    );
  }
}
