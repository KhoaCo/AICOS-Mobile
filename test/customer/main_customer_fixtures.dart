import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// 1x1 transparent PNG as a data URL, like the pictures the Backend stores for uploaded products.
const tinyPngDataUrl =
    'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==';

const branchQ3 = 'b0000000-0000-4000-8000-000000000003';
const branchQ1 = 'b0000000-0000-4000-8000-000000000001';
const branchNew = 'b0000000-0000-4000-8000-0000000000aa';

List<Map<String, dynamic>> branchesJson() => [
  {
    'id': branchQ3,
    'name': 'AICOS Hồ Con Rùa',
    'address': '1 Công trường Quốc Tế, Quận 3',
    'phone': '028 3930 0000',
    'openingTime': '07:00:00',
    'closingTime': '22:30:00',
    'status': 'Active',
    'createdAtUtc': '2026-01-01T00:00:00Z',
    'updatedAtUtc': null,
  },
  {
    'id': branchQ1,
    'name':
        'AICOS Nguyễn Huệ — chi nhánh có tên rất dài để kiểm tra hiển thị nhiều dòng',
    'address': null,
    'phone': null,
    'openingTime': '07:30:00',
    'closingTime': null,
    'status': 'Active',
    'createdAtUtc': '2026-01-01T00:00:00Z',
    'updatedAtUtc': null,
  },
  {
    'id': branchNew,
    'name': 'AICOS Chi nhánh mới',
    'address': '   ',
    'phone': '',
    'openingTime': null,
    'closingTime': null,
    'status': 'Active',
    'createdAtUtc': '2026-01-01T00:00:00Z',
    'updatedAtUtc': null,
  },
];

Map<String, dynamic> option(
  String id,
  String name, {
  num delta = 0,
  bool isDefault = false,
}) => {
  'id': id,
  'name': name,
  'priceDelta': delta,
  'isDefault': isDefault,
  'requiresOptionId': null,
};

Map<String, dynamic> product(
  String id,
  String name, {
  num price = 45000,
  String? imageUrl,
  bool withOptions = true,
  String groupKind = 'Size',
}) => {
  'id': id,
  'name': name,
  'description': 'Mô tả $name',
  'imageUrl': imageUrl,
  'basePrice': price,
  'price': price,
  'hasBranchPrice': false,
  'isAvailable': true,
  'tags': <String>[],
  'optionGroups': withOptions
      ? [
          {
            'id': '$id-g1',
            'name': 'Kích cỡ',
            'kind': groupKind,
            'selectionType': 'Single',
            'isRequired': true,
            'maxSelections': 1,
            'sortOrder': 1,
            'options': [
              option('$id-s', 'Nhỏ', isDefault: true),
              option('$id-l', 'Lớn', delta: 6000),
            ],
          },
        ]
      : <Map<String, dynamic>>[],
};

/// A menu with dynamic categories, long names, a data-URL picture, a relative picture path and a plain link.
Map<String, dynamic> menuJson(String branchId, {int extraProducts = 0}) => {
  'branchId': branchId,
  'categories': [
    {
      'id': 'cat-coffee',
      'name': 'Cà phê',
      'products': [
        product('p1', 'Phin Sữa Đá Đậm Vị', price: 35000),
        product(
          'p2',
          'Cà Phê Muối Kem Béo Đặc Biệt Phiên Bản Giới Hạn Mùa Thu Đông Rất Dài',
          price: 52000,
          imageUrl: tinyPngDataUrl,
        ),
        product(
          'p3',
          'Bạc Xỉu',
          price: 45000.0,
          imageUrl: '/uploads/relative.png',
        ),
        for (var i = 0; i < extraProducts; i++)
          product('x$i', 'Món thêm số $i', price: 30000 + i * 1000),
      ],
    },
    {
      'id': 'cat-tea',
      'name': 'Trà trái cây',
      'products': [
        product(
          'p4',
          'Trà Đào Cam Sả',
          price: 49000,
          imageUrl: 'https://cdn.example.test/p4.png',
          groupKind: 'Weird',
        ),
        product('p5', 'Trà Vải', price: 49000, withOptions: false),
      ],
    },
  ],
};

class RequestLog {
  final requests = <http.Request>[];
  Iterable<String> get lines => requests.map(
    (r) =>
        '${r.method} ${r.url.path}${r.url.hasQuery ? '?${r.url.query}' : ''}',
  );
}

http.Response jsonOk(Object? body, [int status = 200]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

/// A client that serves the public GET endpoints (branches, menu, and the floor plan: none unless [floorPlan] is given) and records every request.
MockClient publicApi(
  RequestLog log, {
  List<Map<String, dynamic>>? branches,
  Map<String, Map<String, dynamic>>? menus,
  Map<String, dynamic>? floorPlan,
  Future<http.Response> Function(http.Request request)? override,
}) => MockClient((request) async {
  log.requests.add(request);
  if (override != null) return override(request);
  final path = request.url.path;
  if (request.method == 'GET' && path == '/api/v1/identity/branches/active') {
    return jsonOk(branches ?? branchesJson());
  }
  final match = RegExp(
    r'^/api/v1/menu/public/branches/([^/]+)/menu$',
  ).firstMatch(path);
  if (request.method == 'GET' && match != null) {
    final id = match[1]!;
    return jsonOk((menus ?? {})[id] ?? menuJson(id));
  }
  if (request.method == 'GET' &&
      RegExp(
        r'^/api/v1/tables/public/branches/([^/]+)/floor-plan$',
      ).hasMatch(path)) {
    return floorPlan == null
        ? jsonOk({'errorCode': 'not_found'}, 404)
        : jsonOk(floorPlan);
  }
  // A server without table ordering has no such endpoint (404): that is an answer, so the app stays browse-only and does not ask again.
  // Any other error would mean "could not be asked", and the app would retry.
  if (request.method == 'GET' && path == '/api/v1/orders/qr/capabilities') {
    return jsonOk({'errorCode': 'not_found'}, 404);
  }
  return jsonOk({'errorCode': 'test.unexpected_request'}, 418);
});
