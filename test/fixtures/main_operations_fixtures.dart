import 'dart:convert';
import 'package:http/http.dart' as http;

http.Response jsonResponse(Object? value, [int status = 200]) => http.Response(
  jsonEncode(value),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

Map<String, dynamic> diningTable({
  String id = 'table-1',
  String status = 'Available',
}) => {
  'id': id,
  'tableCode': id == 'table-1' ? 'S01' : 'S02',
  'areaId': 'area-1',
  'areaName': 'Sân vườn phía Đông',
  'branchId': 'branch-id',
  'capacity': 4,
  'status': status,
  'qrToken': 'test-table-reference',
};
Map<String, dynamic> floorPlan() => {
  'branchId': 'branch-id',
  'areas': [
    {
      'id': 'area-1',
      'name': 'Sân vườn phía Đông',
      'tables': [
        diningTable(),
        diningTable(id: 'table-2', status: 'OutOfService'),
      ],
    },
  ],
};
Map<String, dynamic> menu() => {
  'branchId': 'branch-id',
  'categories': [
    {
      'id': 'special-category',
      'name': 'Món đặc biệt',
      'products': [
        {
          'id': 'product-1',
          'name': 'Cà phê thử nghiệm',
          'description': null,
          'basePrice': 10000,
          'price': 12000,
          'isAvailable': true,
          'imageUrl': null,
          'optionGroups': [
            {
              'id': 'size',
              'name': 'Cỡ ly',
              'kind': 'Size',
              'selectionType': 'Single',
              'isRequired': true,
              'maxSelections': 1,
              'options': [
                {
                  'id': 'm',
                  'name': 'Vừa',
                  'priceDelta': 0,
                  'isDefault': true,
                  'requiresOptionId': null,
                },
                {
                  'id': 'l',
                  'name': 'Lớn',
                  'priceDelta': 5000,
                  'isDefault': false,
                  'requiresOptionId': null,
                },
              ],
            },
            {
              'id': 'extra',
              'name': 'Thêm món',
              'kind': 'Other',
              'selectionType': 'Multiple',
              'isRequired': false,
              'maxSelections': 1,
              'options': [
                {
                  'id': 'extra-1',
                  'name': 'Thêm kem',
                  'priceDelta': 3000,
                  'isDefault': false,
                  'requiresOptionId': 'l',
                },
              ],
            },
          ],
        },
      ],
    },
  ],
};
Map<String, dynamic> mainOrder({String id = 'order-1'}) => {
  'id': id,
  'orderCode': 'BK-001',
  'branchId': 'branch-id',
  'cashierId': 'user-id',
  'customerId': null,
  'tableId': 'table-1',
  'tableNumber': 'S01',
  'type': 'DineIn',
  'status': 'Ready',
  'paymentStatus': 'Unpaid',
  'finalAmount': 20000,
  'createdAtUtc': '2026-11-03T03:00:00Z',
  'deliveredAtUtc': null,
  'items': [
    {
      'productId': 'product-1',
      'productName': 'Cà phê thử nghiệm',
      'quantity': 1,
      'unitPrice': 20000,
      'totalPrice': 20000,
      'options': [],
    },
  ],
};
const counterCapabilities = {
  'counterIdempotency': true,
  'counterTableSessions': true,
  'tableOrderFilter': true,
};
