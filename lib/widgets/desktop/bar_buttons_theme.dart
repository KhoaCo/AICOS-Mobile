import 'package:flutter/material.dart';

/// Buttons for an action bar that sits next to the content it acts on: rounded, short, and free to wrap their label.
ThemeData compactButtons(BuildContext context) {
  const shape = RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(10)),
  );
  const padding = EdgeInsets.symmetric(horizontal: 10, vertical: 8);
  const text = TextStyle(fontSize: 13, fontWeight: FontWeight.w600);
  return Theme.of(context).copyWith(
    visualDensity: VisualDensity.compact,
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        padding: padding,
        textStyle: text,
        shape: shape,
        minimumSize: const Size(0, 42),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        padding: padding,
        textStyle: text,
        shape: shape,
        minimumSize: const Size(0, 42),
      ),
    ),
  );
}
