import 'dart:convert';
import 'dart:io' show zlib;
import 'dart:typed_data';

/// [rgba] (four bytes a pixel, as a screen capture gives it) as red, green, blue bytes, a see-through pixel laid on white paper.
Uint8List rgbaOnWhite(Uint8List rgba) {
  final rgb = Uint8List(rgba.length ~/ 4 * 3);
  for (var i = 0, o = 0; i + 3 < rgba.length; i += 4, o += 3) {
    final alpha = rgba[i + 3];
    for (var c = 0; c < 3; c++) {
      rgb[o + c] = (rgba[i + c] * alpha + 255 * (255 - alpha) + 127) ~/ 255;
    }
  }
  return rgb;
}

/// A one-page PDF of a receipt picture: the page is 80 mm wide (a K80 roll) and as tall as the picture, which fills it. [rgb] holds
/// width × height pixels of three bytes each (red, green, blue), top row first.
///
/// The receipt is stored as the picture of what the cashier saw (no text to select), which keeps every Vietnamese letter and the QR
/// exactly as previewed and needs no font or PDF package.
Uint8List receiptPdf({
  required Uint8List rgb,
  required int width,
  required int height,
}) {
  if (width <= 0 || height <= 0 || rgb.length != width * height * 3) {
    throw ArgumentError('The picture does not match its size.');
  }
  // 80 mm in points (1 pt = 1/72 in).
  const pageWidth = 80 / 25.4 * 72;
  final pageHeight = pageWidth * height / width;
  final pixels = zlib.encode(rgb);
  String number(double v) => v.toStringAsFixed(2);

  final out = BytesBuilder();
  final offsets = <int>[];
  void write(String s) => out.add(latin1.encode(s));
  void object(int id, String body, {Uint8List? stream}) {
    offsets.add(out.length);
    write('$id 0 obj\n$body\n');
    if (stream != null) {
      write('stream\n');
      out.add(stream);
      write('\nendstream\n');
    }
    write('endobj\n');
  }

  write('%PDF-1.4\n');
  object(1, '<< /Type /Catalog /Pages 2 0 R >>');
  object(2, '<< /Type /Pages /Kids [3 0 R] /Count 1 >>');
  object(
    3,
    '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 ${number(pageWidth)} ${number(pageHeight)}] '
    '/Resources << /XObject << /Receipt 5 0 R >> >> /Contents 4 0 R >>',
  );
  final content = latin1.encode(
    'q ${number(pageWidth)} 0 0 ${number(pageHeight)} 0 0 cm /Receipt Do Q',
  );
  object(4, '<< /Length ${content.length} >>', stream: content);
  object(
    5,
    '<< /Type /XObject /Subtype /Image /Width $width /Height $height /ColorSpace /DeviceRGB '
    '/BitsPerComponent 8 /Filter /FlateDecode /Length ${pixels.length} >>',
    stream: Uint8List.fromList(pixels),
  );

  final xref = out.length;
  write('xref\n0 ${offsets.length + 1}\n0000000000 65535 f \n');
  for (final offset in offsets) {
    write('${offset.toString().padLeft(10, '0')} 00000 n \n');
  }
  write(
    'trailer\n<< /Size ${offsets.length + 1} /Root 1 0 R >>\nstartxref\n$xref\n%%EOF\n',
  );
  return out.toBytes();
}
