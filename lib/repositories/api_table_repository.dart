import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../models/table_model.dart';
import '../services/authenticated_api_client.dart';
import 'table_repository.dart';

class ApiTableRepository extends ChangeNotifier implements TableMapRepository {
  ApiTableRepository({required AuthenticatedApiClient client})
    : _client = client;

  final AuthenticatedApiClient _client;
  List<TableModel> _tables = const [];
  bool _isLoading = false;
  String? _loadError;

  @override
  List<TableModel> get tables => List.unmodifiable(_tables);

  @override
  bool get isLoading => _isLoading;

  @override
  String? get loadError => _loadError;

  @override
  int countByStatus(TableStatus status) =>
      _tables.where((table) => table.status == status).length;

  @override
  TableModel? findByCode(String code) {
    final normalized = code.trim().toUpperCase();
    for (final table in _tables) {
      if (table.code == normalized) return table;
    }
    return null;
  }

  @override
  Future<void> refresh() async {
    _isLoading = true;
    _loadError = null;
    notifyListeners();

    try {
      final response = await _client.get('/api/v1/tables/map');
      if (response.statusCode != 200) {
        throw ApiRequestException(
          statusCode: response.statusCode,
          message: _problemMessage(
            response.body,
            fallback: 'Không thể tải sơ đồ bàn.',
          ),
        );
      }
      _tables = _parseMap(response.body);
    } on SessionExpiredException {
      rethrow;
    } on ApiRequestException catch (error) {
      _loadError = error.message;
    } on Object catch (error, stackTrace) {
      debugPrint('Failed to parse table map: $error\n$stackTrace');
      _loadError = 'Dữ liệu sơ đồ bàn không hợp lệ. Vui lòng thử lại.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  @override
  Future<bool> markCleaningComplete(String code) async {
    final table = findByCode(code);
    if (table?.id == null || table?.status != TableStatus.cleaning) {
      return false;
    }

    final response = await _client.post('/api/v1/tables/${table!.id}/cleaned');
    if (response.statusCode != 200) {
      throw ApiRequestException(
        statusCode: response.statusCode,
        message: _problemMessage(
          response.body,
          fallback: 'Không thể xác nhận dọn xong bàn ${table.code}.',
        ),
      );
    }

    await refresh();
    return findByCode(code)?.status == TableStatus.vacant;
  }

  static List<TableModel> _parseMap(String body) {
    final payload = jsonDecode(body);
    if (payload is! Map<String, dynamic>) {
      throw const FormatException('Table map must be an object.');
    }
    final areas = payload['areas'];
    if (areas is! List) {
      throw const FormatException('Table map areas are missing.');
    }

    final tables = <TableModel>[];
    for (var areaIndex = 0; areaIndex < areas.length; areaIndex++) {
      final area = areas[areaIndex];
      if (area is! Map<String, dynamic>) {
        throw const FormatException('Invalid table area.');
      }
      final areaName = area['name'] as String?;
      final areaTables = area['tables'];
      if (areaName == null || areaTables is! List) {
        throw const FormatException('Invalid table area fields.');
      }
      final mappedArea = _parseArea(areaName, areaIndex);

      for (final value in areaTables) {
        if (value is! Map<String, dynamic>) {
          throw const FormatException('Invalid table.');
        }
        tables.add(_parseTable(value, mappedArea, areaName));
      }
    }
    return tables;
  }

  static TableModel _parseTable(
    Map<String, dynamic> value,
    TableArea area,
    String areaName,
  ) {
    final id = value['id'] as String?;
    final code = value['tableNumber'] as String?;
    final capacity = value['capacity'] as int?;
    final status = _parseStatus(value['status']);
    final activeSession = value['activeSession'];
    if (id == null || code == null || capacity == null) {
      throw const FormatException('Invalid table fields.');
    }
    if (activeSession != null && activeSession is! Map<String, dynamic>) {
      throw const FormatException('Invalid active table session.');
    }

    final session = activeSession as Map<String, dynamic>?;
    final openedAt = DateTime.tryParse('${session?['openedAt'] ?? ''}');
    return TableModel(
      id: id,
      code: code.toUpperCase(),
      area: area,
      areaName: areaName,
      status: status,
      seatCount: capacity,
      description: switch (status) {
        TableStatus.vacant => 'Bàn sạch sẵn sàng',
        TableStatus.occupied => 'Phiên phục vụ đang mở',
        TableStatus.cleaning => 'Khách đã rời · Cần dọn bàn',
      },
      startedAt: openedAt,
      activeSessionId: session?['id'] as String?,
      hasActiveGuestSession: session != null,
    );
  }

  static TableArea _parseArea(String name, int index) {
    final normalized = name.trim().toLowerCase();
    if (normalized.contains('trệt') ||
        normalized.contains('tret') ||
        normalized.contains('ground')) {
      return TableArea.groundFloor;
    }
    if (normalized.contains('lầu') ||
        normalized.contains('lau') ||
        normalized.contains('tầng 1') ||
        normalized.contains('first')) {
      return TableArea.firstFloor;
    }
    if (normalized.contains('ban công') ||
        normalized.contains('ban cong') ||
        normalized.contains('balcony')) {
      return TableArea.balcony;
    }
    return TableArea.values[index.clamp(0, TableArea.values.length - 1)];
  }

  static TableStatus _parseStatus(Object? value) => switch (value) {
    'AVAILABLE' => TableStatus.vacant,
    'OCCUPIED' => TableStatus.occupied,
    'CLEANING' => TableStatus.cleaning,
    _ => throw FormatException('Unsupported table status: $value'),
  };

  static String _problemMessage(String body, {required String fallback}) {
    try {
      final payload = jsonDecode(body);
      if (payload is Map<String, dynamic>) {
        return payload['detail'] as String? ??
            payload['title'] as String? ??
            fallback;
      }
    } on FormatException {
      // Use the localized fallback for non-JSON gateway responses.
    }
    return fallback;
  }
}
