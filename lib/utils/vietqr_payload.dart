/// Client-side guard for the bank (VietQR / EMVCo) payload Backend returns for a pending payOS attempt.
///
/// Backend already verified the receiving account, the amount and the transfer content against payOS' signed response.
/// This only refuses to draw something that is not a dynamic bank QR for exactly the amount on screen, so a link, a stale
/// value or a damaged string can never be shown as "scan with your banking app".
const vietQrFormat = 'VietQR-EMV';
const _maxLength = 512;

/// CRC-16/CCITT-FALSE: polynomial 0x1021, initial value 0xFFFF, no reflection.
String vietQrCrc(String data) {
  var crc = 0xFFFF;
  for (final unit in data.codeUnits) {
    crc ^= unit << 8;
    for (var i = 0; i < 8; i++) {
      crc = (crc & 0x8000) != 0
          ? ((crc << 1) ^ 0x1021) & 0xFFFF
          : (crc << 1) & 0xFFFF;
    }
  }
  return crc.toRadixString(16).toUpperCase().padLeft(4, '0');
}

Map<String, String>? _tlv(String text) {
  final fields = <String, String>{};
  var i = 0;
  while (i < text.length) {
    if (i + 4 > text.length) return null;
    final tag = text.substring(i, i + 2);
    final length = int.tryParse(text.substring(i + 2, i + 4));
    final lengthText = text.substring(i + 2, i + 4);
    if (length == null ||
        !RegExp(r'^\d{2}$').hasMatch(lengthText) ||
        i + 4 + length > text.length) {
      return null;
    }
    if (fields.containsKey(tag)) return null;
    fields[tag] = text.substring(i + 4, i + 4 + length);
    i += 4 + length;
  }
  return fields.isEmpty ? null : fields;
}

/// True when [payload] is a well-formed dynamic VietQR for exactly [amount] VND.
bool isVietQrPayload(String? payload, {required int amount}) {
  if (payload == null ||
      payload.length < 40 ||
      payload.length > _maxLength ||
      payload.codeUnits.any((c) => c < 0x20 || c > 0x7E)) {
    return false;
  }
  final top = _tlv(payload);
  final crc = top?['63'];
  if (top == null ||
      crc == null ||
      crc.length != 4 ||
      !payload.endsWith('6304$crc')) {
    return false;
  }
  if (vietQrCrc(payload.substring(0, payload.length - 4)) != crc) return false;
  return top['00'] == '01' &&
      top['01'] == '12' && // dynamic: the amount is fixed inside the QR
      top['53'] == '704' &&
      top['58'] == 'VN' &&
      top['54'] == '$amount' &&
      top['38'] != null &&
      top['62'] != null;
}

/// True when [payload] is a well-formed fixed VietQR (static initiation, no amount) for a Vietnamese bank account.
bool isStaticVietQrPayload(String? payload) {
  if (payload == null ||
      payload.length < 30 ||
      payload.length > _maxLength ||
      payload.codeUnits.any((c) => c < 0x20 || c > 0x7E)) {
    return false;
  }
  final top = _tlv(payload);
  final crc = top?['63'];
  if (top == null ||
      crc == null ||
      crc.length != 4 ||
      !payload.endsWith('6304$crc') ||
      vietQrCrc(payload.substring(0, payload.length - 4)) != crc) {
    return false;
  }
  return top['00'] == '01' &&
      top['01'] == '11' &&
      top['53'] == '704' &&
      top['58'] == 'VN' &&
      !top.containsKey('54') &&
      top['38'] != null;
}
