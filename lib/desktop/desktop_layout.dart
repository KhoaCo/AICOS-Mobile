import 'package:flutter/widgets.dart';

/// Window-width classes of the Windows workspaces. They follow the logical width of the window (not the device), so resizing,
/// maximising, Windows DPI scaling and large text all end up in the same decision.
enum DesktopSize {
  /// Under 960: one main panel; secondary panels are reached by a tab or a back button. Content scrolls.
  compact,

  /// 960 to 1279: compact navigation, two panels or a detail that opens by selection.
  medium,

  /// From 1280: sidebar and several panels side by side.
  wide;

  static const mediumFrom = 960.0;
  static const wideFrom = 1280.0;

  static DesktopSize ofWidth(double width) => width >= wideFrom
      ? DesktopSize.wide
      : width >= mediumFrom
      ? DesktopSize.medium
      : DesktopSize.compact;

  /// Decided from the space the widget really has (the sidebar is already taken off), so the same rule works in tests and on screen.
  static DesktopSize of(BuildContext context) =>
      ofWidth(MediaQuery.sizeOf(context).width);
}
