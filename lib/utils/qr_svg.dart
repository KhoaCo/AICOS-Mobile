import 'package:qr/qr.dart';

/// A self-contained black-on-white SVG of [data] for the K80 HTML (no remote image, no script), with a 2-module quiet zone.
String qrSvg(String data) {
  final code = QrCode.fromData(
    data: data,
    errorCorrectLevel: QrErrorCorrectLevel.M,
  );
  final image = QrImage(code);
  final count = code.moduleCount;
  const quiet = 2;
  final path = StringBuffer();
  for (var row = 0; row < count; row++) {
    for (var col = 0; col < count; col++) {
      if (image.isDark(row, col)) {
        path.write('M${col + quiet} ${row + quiet}h1v1h-1z');
      }
    }
  }
  final size = count + quiet * 2;
  return '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 $size $size" shape-rendering="crispEdges" role="img" aria-label="Mã QR thanh toán">'
      '<rect width="$size" height="$size" fill="#fff"/><path d="$path" fill="#000"/></svg>';
}
