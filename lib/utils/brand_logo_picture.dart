import 'dart:convert';
import 'dart:typed_data';

/// The picture of a brand logo saved as a data link ("data:image/png;base64,..."), as the website stores it; null for a web link, an SVG
/// (which Flutter cannot draw without a package) or anything that does not decode.
Uint8List? brandLogoPicture(String? logo) {
  final value = logo?.trim() ?? '';
  if (!value.startsWith('data:image/') || value.startsWith('data:image/svg')) {
    return null;
  }
  final comma = value.indexOf(',');
  if (comma < 0 || !value.substring(0, comma).endsWith(';base64')) {
    return null;
  }
  try {
    final bytes = base64Decode(value.substring(comma + 1));
    return bytes.isEmpty ? null : bytes;
  } on FormatException {
    return null;
  }
}
