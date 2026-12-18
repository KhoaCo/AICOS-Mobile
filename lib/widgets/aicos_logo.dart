import 'package:flutter/material.dart';

const aicosLogoAsset = 'assets/images/aicos_logo.jpg';

/// Keeps the supplied artwork intact; crops only its outer white space in layout.
class AicosLogo extends StatelessWidget {
  const AicosLogo({
    this.width = 100,
    this.monochrome = false,
    this.background = Colors.white,
    super.key,
  });
  final double width;
  final bool monochrome;

  /// The colour of the page the logo sits on. The artwork is a JPEG with a white ground, so on a tinted page it is multiplied
  /// with this colour and the white square disappears.
  final Color background;
  @override
  Widget build(BuildContext context) {
    Widget image = Image.asset(
      aicosLogoAsset,
      width: width,
      semanticLabel: 'Logo AICOS',
      fit: BoxFit.contain,
    );
    if (background != Colors.white) {
      image = ColorFiltered(
        colorFilter: ColorFilter.mode(background, BlendMode.modulate),
        child: image,
      );
    }
    if (monochrome) {
      image = ColorFiltered(
        colorFilter: const ColorFilter.matrix([
          2.9764,
          10.0128,
          1.0108,
          0,
          -2422.5,
          2.9764,
          10.0128,
          1.0108,
          0,
          -2422.5,
          2.9764,
          10.0128,
          1.0108,
          0,
          -2422.5,
          0,
          0,
          0,
          1,
          0,
        ]),
        child: image,
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: SizedBox(
        width: width,
        height: width / 1.23,
        child: ColoredBox(
          color: background,
          child: Center(child: Transform.scale(scale: 1.6, child: image)),
        ),
      ),
    );
  }
}
