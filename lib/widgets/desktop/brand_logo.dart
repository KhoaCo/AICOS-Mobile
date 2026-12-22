import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../desktop/desktop_auth.dart';
import '../../desktop/desktop_style.dart';
import 'aicos_logo_on_dark.dart';

/// The logo of the brand the account works for, on the dark sidebar, with the brand's name under it. The manager sets it on the website
/// (a picture saved with the brand, or a link to one). A brand with no logo, or one this app cannot draw, shows the AICOS artwork with
/// the brand's name; without a brand at all (demo) the AICOS artwork with its tagline stays.
class BrandLogo extends StatelessWidget {
  const BrandLogo({required this.brand, this.size = 84, super.key});
  final DesktopBrand? brand;
  final double size;

  /// The picture of a logo saved as a data link ("data:image/png;base64,..."); null for a web link or anything this app cannot read.
  static Uint8List? pictureOf(String? logo) {
    final value = logo?.trim() ?? '';
    if (!value.startsWith('data:image/') ||
        value.startsWith('data:image/svg')) {
      return null;
    }
    final comma = value.indexOf(',');
    if (comma < 0 || !value.substring(0, comma).endsWith(';base64')) {
      return null;
    }
    try {
      return base64Decode(value.substring(comma + 1));
    } on FormatException {
      return null;
    }
  }

  static bool _isWebLink(String? logo) {
    final uri = Uri.tryParse(logo?.trim() ?? '');
    return uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty;
  }

  @override
  Widget build(BuildContext context) {
    final brand = this.brand;
    final picture = pictureOf(brand?.logo);
    final link = picture == null && _isWebLink(brand?.logo)
        ? brand!.logo!.trim()
        : null;
    final fallback = AicosLogoOnDark(width: size * 1.28);
    Widget logo;
    if (picture != null || link != null) {
      Widget broken(BuildContext _, Object _, StackTrace? _) => fallback;
      logo = Container(
        key: const Key('brand-logo'),
        width: size,
        height: size,
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          // The logos are drawn for a light page: a cream tile keeps them readable on the dark sidebar.
          color: const Color(0xFFFBF5EC),
          borderRadius: BorderRadius.circular(18),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: picture != null
              ? Image.memory(
                  picture,
                  fit: BoxFit.contain,
                  gaplessPlayback: true,
                  errorBuilder: broken,
                )
              : Image.network(
                  link!,
                  fit: BoxFit.contain,
                  gaplessPlayback: true,
                  errorBuilder: broken,
                ),
        ),
      );
    } else {
      logo = fallback;
    }
    final name = brand?.name.trim() ?? '';
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Center(child: logo),
        const SizedBox(height: 6),
        Text(
          name.isEmpty ? 'Smart Coffee Chain' : name,
          key: const Key('brand-name'),
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: name.isEmpty ? 11 : 13,
            fontWeight: name.isEmpty ? FontWeight.w400 : FontWeight.w700,
            color: name.isEmpty
                ? DesktopColors.sidebarMuted
                : const Color(0xFFF6EBDF),
          ),
        ),
      ],
    );
  }
}
