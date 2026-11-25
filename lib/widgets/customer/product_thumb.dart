import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../models/order_creation_models.dart';

/// Product picture. The catalog `imageUrl` may be an http(s) link or an uploaded picture as a `data:image/…;base64,…`
/// URL (the Backend allows up to 400.000 characters). Anything else — relative paths, other schemes, undecodable or
/// oversized data — is ignored and the warm emoji tile is shown, so a bad image never breaks the menu.
class ProductThumb extends StatefulWidget {
  const ProductThumb({
    required this.product,
    this.size = 72,
    this.radius = 14,
    this.width,
    super.key,
  });
  final Product product;
  final double size, radius;

  /// Optional wider tile (defaults to a square of [size]).
  final double? width;

  static const _maxDataUrlLength = 500000;

  static Color tint(ProductCategory category) => switch (category) {
    ProductCategory.coffee => const Color(0xFFEAD7C4),
    ProductCategory.tea => const Color(0xFFFFE0C2),
    ProductCategory.freeze => const Color(0xFFE6DDF1),
    ProductCategory.juice => const Color(0xFFD9ECD3),
    _ => const Color(0xFFF3E6D6),
  };

  /// Decoded bytes of a valid base64 image data URL, or null.
  static Uint8List? decodeDataUrl(String? url) {
    if (url == null ||
        !url.startsWith('data:image/') ||
        url.length > _maxDataUrlLength) {
      return null;
    }
    final comma = url.indexOf(',');
    if (comma < 0 || !url.substring(0, comma).contains(';base64')) return null;
    try {
      return base64Decode(url.substring(comma + 1));
    } on FormatException {
      return null;
    }
  }

  static bool isWebUrl(String? url) {
    final uri = url == null ? null : Uri.tryParse(url);
    return uri != null &&
        uri.hasAuthority &&
        (uri.scheme == 'http' || uri.scheme == 'https');
  }

  @override
  State<ProductThumb> createState() => _ProductThumbState();
}

class _ProductThumbState extends State<ProductThumb> {
  String? _resolvedFor;
  Uint8List? _bytes;

  void _resolve() {
    final url = widget.product.imageUrl;
    if (url == _resolvedFor) return;
    _resolvedFor = url;
    _bytes = ProductThumb.decodeDataUrl(url);
  }

  @override
  Widget build(BuildContext context) {
    _resolve();
    final product = widget.product;
    final width = widget.width ?? widget.size;
    final base = ProductThumb.tint(product.category);
    final emoji = Text(
      product.icon,
      style: TextStyle(fontSize: widget.size * .5),
    );
    final url = product.imageUrl;
    final cache = (widget.size * MediaQuery.devicePixelRatioOf(context))
        .round();
    Widget? image;
    if (_bytes != null) {
      image = Image.memory(
        _bytes!,
        width: width,
        height: widget.size,
        fit: BoxFit.cover,
        cacheHeight: cache,
        errorBuilder: (_, _, _) => emoji,
      );
    } else if (ProductThumb.isWebUrl(url)) {
      image = Image.network(
        url!,
        width: width,
        height: widget.size,
        fit: BoxFit.cover,
        cacheHeight: cache,
        errorBuilder: (_, _, _) => emoji,
      );
    }
    return Container(
      width: width,
      height: widget.size,
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(widget.radius),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [base, Color.lerp(base, Colors.white, .55)!],
        ),
      ),
      child: image ?? emoji,
    );
  }
}
