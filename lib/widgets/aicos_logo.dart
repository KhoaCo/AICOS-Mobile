import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const aicosLogoAsset = 'assets/images/aicos_logo.jpg';

Future<String> aicosLogoDataUri() async {
  final data = await rootBundle.load(aicosLogoAsset);
  return 'data:image/jpeg;base64,${base64Encode(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes))}';
}

/// Keeps the supplied artwork intact; crops only its outer white space in layout.
class AicosLogo extends StatelessWidget {
  const AicosLogo({this.width = 100, this.monochrome = false, super.key});
  final double width;
  final bool monochrome;
  @override
  Widget build(BuildContext context) {
    Widget image = Image.asset(
      aicosLogoAsset,
      width: width,
      semanticLabel: 'Logo AICOS',
      fit: BoxFit.contain,
    );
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
          color: Colors.white,
          child: Center(child: Transform.scale(scale: 1.6, child: image)),
        ),
      ),
    );
  }
}
