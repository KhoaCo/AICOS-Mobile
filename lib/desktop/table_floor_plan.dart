import 'dart:math' as math;

import '../models/main_operations.dart';

/// One cell of the website's floor editor, in its layout units.
const layoutUnitsPerCell = 40;

/// The floor the website draws for an area (440 × 360 layout units), in cells.
const websiteFloorColumns = 11.0, websiteFloorRows = 9.0;

/// The most cells a table may cover on a plan from the website, when its neighbours leave room.
const maxTableSpan = 1.8;

/// A table on the plan: where it starts, in cells, counted from the top-left of the plan (a part of a cell when the website placed it
/// freely). A table covers [TableFloorPlan.tableSpan] cells across and down.
class PlacedTable {
  const PlacedTable(this.table, this.column, this.row);
  final MainDiningTable table;
  final double column, row;
}

/// A facility (bar, cashier, toilets...) with the cells it covers, counted from the top-left of the plan.
class PlacedFacility {
  const PlacedFacility(
    this.facility,
    this.column,
    this.row,
    this.columns,
    this.rows,
  );
  final MainAreaFacility facility;
  final double column, row, columns, rows;

  /// "column-row" of its first cell, whole numbers written without decimals (for keys).
  String get cellKey => '${_short(column)}-${_short(row)}';
}

String _short(double v) =>
    v == v.roundToDouble() ? v.round().toString() : v.toStringAsFixed(2);

/// The floor plan of one area, from the places the manager gave. It never hides a table: a table with no place (or one that shares a
/// place with a table already placed) goes to [unplaced], and an area where nothing is placed has no plan at all ([hasPlan] is false), so
/// the screen shows its tables as a grid.
///
/// A plan made in the website's floor editor is drawn as the website draws it: the editor saves a table in layout units
/// ([layoutUnitsPerCell] to a cell) where it was dropped, and a facility (toilets, bar, stairs, zones) in cells when its first cell is below
/// one cell's worth of units, in layout units otherwise. The floor starts at the top-left corner and is at least the website's
/// ([websiteFloorColumns] × [websiteFloorRows] cells). An older plan whose tables all sit below one cell's worth of units is in cells, as
/// the website reads it too: only the part of its grid that is used is kept.
class TableFloorPlan {
  const TableFloorPlan._({
    required this.columns,
    required this.rows,
    required this.placed,
    required this.facilities,
    required this.unplaced,
    this.tableSpan = 1,
  });

  /// Size of the floor, in cells.
  final double columns, rows;
  final List<PlacedTable> placed;
  final List<PlacedFacility> facilities;
  final List<MainDiningTable> unplaced;

  /// How many cells a table covers across and down. On a plan from the website the tables are drawn as large as their neighbours allow
  /// (up to [maxTableSpan]) so that they stay readable on the website's small floor; an older plan in cells keeps one cell a table.
  final double tableSpan;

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
    const unit = layoutUnitsPerCell;
    final website = inPlace.any(
      (t) => t.positionX! >= unit || t.positionY! >= unit,
    );
    final tables = [
      for (final t in inPlace)
        website
            ? (t, t.positionX! / unit, t.positionY! / unit)
            : (t, t.positionX!.toDouble(), t.positionY!.toDouble()),
    ];
    final facilities = [
      for (final f in area.facilities)
        if (!website || (f.x < unit && f.y < unit))
          (
            f,
            f.x.toDouble(),
            f.y.toDouble(),
            f.width.toDouble(),
            f.height.toDouble(),
          )
        else
          (
            f,
            f.x / unit,
            f.y / unit,
            math.max(unit, f.width) / unit,
            math.max(unit, f.height) / unit,
          ),
    ];
    // Two tables overlap when they are closer than a span both across and down.
    var span = website ? maxTableSpan : 1.0;
    if (website) {
      for (var i = 0; i < tables.length; i++) {
        for (var j = i + 1; j < tables.length; j++) {
          final gap = math.max(
            (tables[i].$2 - tables[j].$2).abs(),
            (tables[i].$3 - tables[j].$3).abs(),
          );
          span = math.min(span, gap);
        }
      }
      span = math.max(1.0, span);
    }
    // Every placed table and every cell a facility covers.
    final maxX = [
      for (final t in tables) t.$2 + span,
      for (final f in facilities) f.$2 + f.$4,
    ].reduce(math.max);
    final maxY = [
      for (final t in tables) t.$3 + span,
      for (final f in facilities) f.$3 + f.$5,
    ].reduce(math.max);
    // The website's floor starts at its top-left corner; an older plan keeps only the part of its grid that is used.
    final minX = website
        ? 0.0
        : [
            for (final t in tables) t.$2,
            for (final f in facilities) f.$2,
          ].reduce(math.min);
    final minY = website
        ? 0.0
        : [
            for (final t in tables) t.$3,
            for (final f in facilities) f.$3,
          ].reduce(math.min);
    return TableFloorPlan._(
      columns: website
          ? math.max(websiteFloorColumns, maxX.ceilToDouble())
          : maxX - minX,
      rows: website
          ? math.max(websiteFloorRows, maxY.ceilToDouble())
          : maxY - minY,
      placed: [
        for (final (t, x, y) in tables) PlacedTable(t, x - minX, y - minY),
      ],
      facilities: [
        for (final (f, x, y, w, h) in facilities)
          PlacedFacility(f, x - minX, y - minY, w, h),
      ],
      unplaced: unplaced,
      tableSpan: span,
    );
  }
}
