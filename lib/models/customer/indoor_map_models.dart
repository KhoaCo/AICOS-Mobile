import 'package:flutter/material.dart';

/// Indoor map data is per branch and floor, in normalized 0..1 coordinates, so the renderer never hardcodes a layout.
enum FacilityType {
  wc,
  bar,
  cashier,
  stairs,
  entrance,
  aircon,
  outdoor,
  balcony,
}

extension FacilityInfo on FacilityType {
  String get label => switch (this) {
    FacilityType.wc => 'Nhà vệ sinh',
    FacilityType.bar => 'Quầy bar',
    FacilityType.cashier => 'Thu ngân',
    FacilityType.stairs => 'Cầu thang',
    FacilityType.entrance => 'Lối vào',
    FacilityType.aircon => 'Khu máy lạnh',
    FacilityType.outdoor => 'Khu ngoài trời',
    FacilityType.balcony => 'Ban công',
  };
  IconData get icon => switch (this) {
    FacilityType.wc => Icons.wc,
    FacilityType.bar => Icons.local_cafe_outlined,
    FacilityType.cashier => Icons.point_of_sale,
    FacilityType.stairs => Icons.stairs_outlined,
    FacilityType.entrance => Icons.meeting_room_outlined,
    FacilityType.aircon => Icons.ac_unit,
    FacilityType.outdoor => Icons.park_outlined,
    FacilityType.balcony => Icons.deck_outlined,
  };
}

class MapFacility {
  const MapFacility({
    required this.type,
    required this.x,
    required this.y,
    this.w = .14,
    this.h = .12,
    this.note,
  });
  final FacilityType type;
  final double x, y, w, h;
  final String? note;
}

class MapTable {
  const MapTable(this.code, this.x, this.y, {this.occupied = false});
  final String code;
  final double x, y;

  /// Demo occupancy used by the legend ("Bàn trống" / "Đang sử dụng"); not a Backend state.
  final bool occupied;
}

class MapPoint {
  const MapPoint(this.x, this.y);
  final double x, y;
}

class MapFloor {
  const MapFloor({
    required this.id,
    required this.label,
    required this.aspectRatio,
    required this.facilities,
    required this.tables,
    this.plants = const [],
  });
  final String id, label;

  /// Decorative plants (normalized positions); purely visual.
  final List<MapPoint> plants;

  /// width / height of the floor plan.
  final double aspectRatio;
  final List<MapFacility> facilities;
  final List<MapTable> tables;

  MapTable? tableByCode(String code) {
    for (final table in tables) {
      if (table.code == code) return table;
    }
    return null;
  }

  Set<FacilityType> get facilityTypes => {for (final f in facilities) f.type};
}

class IndoorLayout {
  const IndoorLayout({
    required this.branchId,
    required this.version,
    required this.floors,
    this.occupancyKnown = true,
    this.versioned = true,
  });
  final String branchId;
  final int version;
  final List<MapFloor> floors;

  /// The real Backend never tells a guest which tables are in use (that is the shop's business), so its map draws every table the same;
  /// only Demo knows an occupancy.
  final bool occupancyKnown;

  /// The real Backend has no layout version: the map then shows no version number.
  final bool versioned;

  MapFloor? floorById(String? id) {
    for (final floor in floors) {
      if (floor.id == id) return floor;
    }
    return null;
  }
}
