import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../aicos_logo.dart';

/// The brand artwork on a dark background. The supplied logo is brown and orange on white, so on the dark sidebar it is redrawn from the
/// same file: the white becomes transparent, the brown parts become the sidebar's cream, and the orange stays orange. Nothing is drawn
/// by hand and nothing is added to the assets; the picture is decoded once, small, and kept.
class AicosLogoOnDark extends StatefulWidget {
  const AicosLogoOnDark({
    this.width = 150,
    this.cream = const Color(0xFFF6EBDF),
    super.key,
  });
  final double width;

  /// What the brown parts of the artwork turn into.
  final Color cream;

  /// The redrawn picture, for tests that need it outside the widget tree.
  @visibleForTesting
  static Future<ui.Image?> redraw(Color cream) =>
      _AicosLogoOnDarkState.redrawArtwork(cream);

  @override
  State<AicosLogoOnDark> createState() => _AicosLogoOnDarkState();
}

class _AicosLogoOnDarkState extends State<AicosLogoOnDark> {
  static final _cache = <int, Future<ui.Image?>>{};
  late final Future<ui.Image?> _image = _cache.putIfAbsent(
    widget.cream.toARGB32(),
    () => redrawArtwork(widget.cream),
  );

  /// Cropped aspect of the artwork, used for the space reserved while it loads.
  static const _aspect = 1.22;

  @override
  Widget build(BuildContext context) => FutureBuilder<ui.Image?>(
    future: _image,
    builder: (context, snapshot) {
      final image = snapshot.data;
      if (image != null) {
        return SizedBox(
          width: widget.width,
          child: AspectRatio(
            aspectRatio: image.width / image.height,
            child: RawImage(image: image, fit: BoxFit.contain),
          ),
        );
      }
      if (snapshot.connectionState == ConnectionState.done) {
        // Could not be redrawn: the original artwork on its own white tile is better than no logo.
        return AicosLogo(width: widget.width);
      }
      return SizedBox(width: widget.width, height: widget.width / _aspect);
    },
  );

  static Future<ui.Image?> redrawArtwork(Color cream) async {
    try {
      final data = await rootBundle.load(aicosLogoAsset);
      final codec = await ui.instantiateImageCodec(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        targetWidth: 760,
      );
      final source = (await codec.getNextFrame()).image;
      final raw = await source.toByteData(format: ui.ImageByteFormat.rawRgba);
      if (raw == null) return null;
      final w = source.width, h = source.height;
      final px = raw.buffer.asUint8List();
      final out = Uint8List(px.length);
      final cr = (cream.r * 255).round(),
          cg = (cream.g * 255).round(),
          cb = (cream.b * 255).round();
      var minX = w, minY = h, maxX = -1, maxY = -1;
      for (var y = 0; y < h; y++) {
        for (var x = 0; x < w; x++) {
          final i = (y * w + x) * 4;
          final r = px[i] / 255, g = px[i + 1] / 255, b = px[i + 2] / 255;
          // Coverage: how far the pixel is from the white background.
          final a = math.max(1 - r, math.max(1 - g, 1 - b)).clamp(0.0, 1.0);
          if (a < 0.03) continue;
          // The ink colour that, over white, gives this pixel.
          final ir = ((r - (1 - a)) / a).clamp(0.0, 1.0);
          final ig = ((g - (1 - a)) / a).clamp(0.0, 1.0);
          final ib = ((b - (1 - a)) / a).clamp(0.0, 1.0);
          // Dark ink (the brown) turns cream; bright ink (the orange) stays.
          final v = math.max(ir, math.max(ig, ib));
          final t = ((v - 0.45) / 0.35).clamp(0.0, 1.0);
          out[i] = (cr + (ir * 255 - cr) * t).round();
          out[i + 1] = (cg + (ig * 255 - cg) * t).round();
          out[i + 2] = (cb + (ib * 255 - cb) * t).round();
          out[i + 3] = (a * 255).round();
          if (a > 0.2) {
            minX = math.min(minX, x);
            maxX = math.max(maxX, x);
            minY = math.min(minY, y);
            maxY = math.max(maxY, y);
          }
        }
      }
      if (maxX < 0) return null;
      // Crop to the artwork, with a small margin.
      const pad = 6;
      final x0 = math.max(0, minX - pad), y0 = math.max(0, minY - pad);
      final x1 = math.min(w - 1, maxX + pad), y1 = math.min(h - 1, maxY + pad);
      final cw = x1 - x0 + 1, ch = y1 - y0 + 1;
      final cropped = Uint8List(cw * ch * 4);
      for (var y = 0; y < ch; y++) {
        final from = ((y0 + y) * w + x0) * 4;
        cropped.setRange(y * cw * 4, (y + 1) * cw * 4, out, from);
      }
      final completer = Completer<ui.Image>();
      ui.decodeImageFromPixels(
        cropped,
        cw,
        ch,
        ui.PixelFormat.rgba8888,
        completer.complete,
      );
      return completer.future;
    } catch (_) {
      return null;
    }
  }
}
