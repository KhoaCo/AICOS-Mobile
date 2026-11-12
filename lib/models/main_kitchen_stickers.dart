import 'main_operations.dart';

/// Preview data only. Generation time does not establish physical print status.
class MainKitchenStickers {
  MainKitchenStickers.fromJson(JsonObject json)
    : ticketId = json['ticketId'] as String,
      orderCode = json['orderCode'] as String,
      tableCode = json['tableNumber'] as String?,
      orderType = json['orderType'] as String,
      stickers = jsonObjects(json['stickers']) {
    final total = json['totalStickers'] as int;
    if (total < 1 ||
        total != stickers.length ||
        stickers.map((s) => s['stickerId']).toSet().length != total) {
      throw const FormatException('Dữ liệu tem không đầy đủ.');
    }
    for (var i = 0; i < total; i++) {
      final sticker = stickers[i];
      if (sticker['cupIndex'] != i + 1 ||
          sticker['totalCupsInOrder'] != total ||
          sticker['orderCode'] != orderCode ||
          sticker['productName'] is! String ||
          sticker['stickerId'] is! String ||
          (sticker['customizations'] != null &&
              sticker['customizations'] is! String)) {
        throw const FormatException('Thông tin tem không hợp lệ.');
      }
    }
  }

  final String ticketId, orderCode, orderType;
  final String? tableCode;
  final List<JsonObject> stickers;
  String get locationLabel => tableCode != null
      ? 'Bàn $tableCode'
      : orderType == 'Takeaway'
      ? 'Mang về · $orderCode'
      : 'Loại phục vụ khác · $orderCode';
}
