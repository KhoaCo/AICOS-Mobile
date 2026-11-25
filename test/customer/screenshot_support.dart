import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Optional evidence capture. Set AICOS_SCREENSHOT_DIR to write PNGs rendered by the real widget tree of the app
/// (flutter test render with the real fonts, NOT a device screenshot). Without the variable nothing is written.
String? get screenshotDir => Platform.environment['AICOS_SCREENSHOT_DIR'];

Future<void> loadAppFonts() async {
  Future<void> load(String family, List<String> files) async {
    final loader = FontLoader(family);
    for (final file in files) {
      final bytes = await File(file).readAsBytes();
      loader.addFont(
        Future.value(ByteData.view(Uint8List.fromList(bytes).buffer)),
      );
    }
    await loader.load();
  }

  await load('BeVietnamPro', const [
    'assets/fonts/BeVietnamPro-Regular.ttf',
    'assets/fonts/BeVietnamPro-Medium.ttf',
    'assets/fonts/BeVietnamPro-SemiBold.ttf',
    'assets/fonts/BeVietnamPro-Bold.ttf',
  ]);
  // Icons: Material icon font from the Flutter SDK (path from android/local.properties), so glyphs are not boxes.
  final root = Platform.environment['FLUTTER_ROOT'] ?? 'C:/src/flutter';
  final icons = File(
    '$root/bin/cache/artifacts/material_fonts/materialicons-regular.otf',
  );
  if (icons.existsSync()) await load('MaterialIcons', [icons.path]);
  await load('SpaceGrotesk', const ['assets/fonts/SpaceGrotesk-Variable.ttf']);
}

final _captureKey = GlobalKey();

/// Wrap the app root with this so [capture] can read it back.
Widget captureBoundary(Widget child) =>
    RepaintBoundary(key: _captureKey, child: child);

/// Saves the current frame as `<AICOS_SCREENSHOT_DIR>/<group>/<name>.png` when capture is enabled.
Future<void> capture(WidgetTester tester, String group, String name) async {
  final dir = screenshotDir;
  if (dir == null) return;
  await tester.runAsync(
    () => precacheImage(
      const AssetImage('assets/images/aicos_logo.jpg'),
      _captureKey.currentContext!,
    ),
  );
  await tester.pump();
  final boundary =
      _captureKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File('$dir/$group/$name.png');
    await file.parent.create(recursive: true);
    await file.writeAsBytes(data!.buffer.asUint8List());
  });
}
