import 'package:flutter/material.dart';

/// Pinned actions on tall sheets; one scrollable surface on short viewports.
class AdaptiveSheetBody extends StatelessWidget {
  const AdaptiveSheetBody({
    required this.header,
    required this.children,
    required this.footer,
    this.controller,
    this.scrollAll,
    this.padding = const EdgeInsets.fromLTRB(16, 14, 16, 18),
    super.key,
  });

  final Widget header, footer;
  final List<Widget> children;
  final ScrollController? controller;
  final bool? scrollAll;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      if (scrollAll ??
          (constraints.maxHeight <
              MediaQuery.textScalerOf(context).scale(400))) {
        return ListView(
          controller: controller,
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: EdgeInsets.zero,
          children: [
            header,
            Padding(
              padding: padding,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: children,
              ),
            ),
            footer,
          ],
        );
      }
      return Column(
        children: [
          header,
          Expanded(
            child: ListView(
              controller: controller,
              padding: padding,
              children: children,
            ),
          ),
          footer,
        ],
      );
    },
  );
}
