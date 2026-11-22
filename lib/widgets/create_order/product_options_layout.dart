import 'package:flutter/material.dart';
import '../adaptive_sheet_body.dart';

/// Keep the actions pinned when there is room, and scroll the whole sheet when
/// the keyboard or large text leaves too little height for the options.
class ProductOptionsLayout extends StatelessWidget {
  const ProductOptionsLayout({
    required this.header,
    required this.children,
    required this.footer,
    super.key,
  });

  final Widget header, footer;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: FractionallySizedBox(
        heightFactor: .88,
        child: AdaptiveSheetBody(
          header: header,
          footer: footer,
          children: children,
        ),
      ),
    ),
  );
}
