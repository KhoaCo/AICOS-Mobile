/// What happened when the app tried to print a receipt. **No outcome here ever means "paper came out"**: only a person (or a device report
/// the app does not have) can say that. A hand-off to the operating system, a print dialog or a spooler job proves nothing about paper.
enum PrintOutcome {
  /// No printing adapter exists in this build (the default on Windows today). Nothing was sent anywhere.
  unavailable,

  /// The receipt was handed to a spooler / dialog / device. Whether it printed is unknown and must be checked at the printer.
  handedOff,
}

/// The printing adapter of the Windows app. It is an interface on purpose: the choice of a real transport (the Windows print dialog, a
/// raw ESC/POS spooler queue, a network printer on port 9100, a USB virtual COM port) is a separate decision that needs a real K80 printer
/// to prove, and none is wired in yet. See `docs/WINDOWS_DESKTOP_PROGRESS_D0_D2.md` (section 15).
abstract interface class DesktopReceiptPrinter {
  /// A short name for messages ("Máy in K80 quầy").
  String get name;

  /// Sends the receipt HTML (the same K80 snapshot the preview shows). Never marks anything printed, never changes a Bill or a payment.
  Future<PrintOutcome> printHtml(String html);
}

/// The honest default: there is no printer adapter on this build.
class UnavailableReceiptPrinter implements DesktopReceiptPrinter {
  const UnavailableReceiptPrinter();

  @override
  String get name => 'Chưa có máy in';

  @override
  Future<PrintOutcome> printHtml(String html) async => PrintOutcome.unavailable;
}
