import 'main_operations.dart';

class BaristaTicket {
  BaristaTicket.fromJson(JsonObject row)
    : data = jsonObject(row['ticket']),
      acceptance = row['acceptance'] == null
          ? null
          : jsonObject(row['acceptance']),
      mode = row['fulfillmentMode'] as String,
      hold = row['recoveryHoldReason'] as String?,
      cancellationPending = row['cancellationPending'] as bool? ?? false;
  final JsonObject data;
  final JsonObject? acceptance;
  final String mode;
  final String? hold;
  final bool cancellationPending;
  String get id => data['id'] as String;
  String get orderId => data['orderId'] as String;
  String get code => data['orderCode'] as String;
  String get status => data['status'] as String;
  int get cycle => data['remakeCount'] as int? ?? 0;
  String get location =>
      data['tableNumber'] == null ? 'Mang về' : 'Bàn ${data['tableNumber']}';
  String get label => cancellationPending
      ? 'Đang xác minh hủy đơn; chưa được pha'
      : switch (status) {
          'Pending' => acceptance == null ? 'Chờ tiếp nhận' : 'Đã tiếp nhận',
          'Brewing' =>
            acceptance == null ? 'Chờ tiếp nhận lượt pha lại' : 'Đang pha chế',
          'ReadyForPickup' => 'Sẵn sàng',
          'Completed' => 'Đã phục vụ',
          'Cancelled' => 'Đã hủy',
          _ => 'Cần kiểm tra',
        };
}

String baristaTime(Object? value) {
  final date = DateTime.tryParse(
    '$value',
  )?.toUtc().add(const Duration(hours: 7));
  if (date == null) return 'Chưa ghi nhận';
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(date.day)}/${two(date.month)} ${two(date.hour)}:${two(date.minute)}';
}

String printStatusLabel(Object? value) => switch (value) {
  'QUEUED' => 'Đang chờ in',
  'PRINTING' => 'Đang gửi máy in',
  'PRINTED' => 'Đã xác minh in thành công',
  'FAILED' => 'In thất bại',
  _ => 'Chưa xác minh kết quả in — không tự gửi lại',
};
