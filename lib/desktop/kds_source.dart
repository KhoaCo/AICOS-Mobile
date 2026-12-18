import '../models/barista_ticket.dart';
import '../models/main_cup_serving.dart';
import '../models/main_operations.dart';

/// A kitchen ticket as the Barista workspace reads it: the same `BaristaTicket` model the Main API fills (so the status labels and the
/// accept rules stay in one place), plus the lines and the area the detail panel shows. A list row carries no lines; the detail read does.
class KdsTicket {
  KdsTicket(JsonObject row)
    : this.from(
        BaristaTicket.fromJson(row),
        row: row,
        items: row['items'] == null ? const [] : jsonObjects(row['items']),
        hasDetail: row['items'] != null,
        area: row['areaName'] as String?,
      );

  KdsTicket.fromBarista(BaristaTicket ticket)
    : this.from(
        ticket,
        row: {
          'ticket': ticket.data,
          'acceptance': ticket.acceptance,
          'fulfillmentMode': ticket.mode,
          'recoveryHoldReason': ticket.hold,
          'cancellationPending': ticket.cancellationPending,
        },
        items: const [],
        hasDetail: false,
        area: null,
      );

  KdsTicket.from(
    this.ticket, {
    required this.row,
    required this.items,
    required this.hasDetail,
    required this.area,
  });

  final JsonObject row;
  final BaristaTicket ticket;
  final List<JsonObject> items;

  /// False for a list row: the lines are read when the ticket is selected.
  final bool hasDetail;
  final String? area;

  String get id => ticket.id;
  String? get table => ticket.data['tableNumber'] as String?;

  /// The print jobs (slip, labels) the Backend recorded for this ticket, with the status the Backend gave them.
  List<JsonObject> get printJobs =>
      row['printJobs'] == null ? const [] : jsonObjects(row['printJobs']);
  DateTime? get createdAt =>
      DateTime.tryParse('${ticket.data['createdAtUtc']}')?.toLocal();

  /// The barista who accepted this ticket (for its current cycle) is [id] or, when the id is not known, is called [name].
  bool acceptedBy({String? id, required String name}) {
    final accepted = ticket.acceptance;
    if (accepted == null) return false;
    return id != null
        ? accepted['acceptedBy'] == id
        : accepted['acceptedName'] == name;
  }

  int get cups => (ticket.data['totalCups'] as num?)?.toInt() ?? 0;

  /// "Hẹn lấy 20:15" (Vietnam time, like the other times on this screen) for a customer who ordered ahead (pickup); null for an order
  /// made at the counter or a table.
  String? get pickupLabel {
    final at = ticket.data['scheduledPickupTimeUtc'];
    if (DateTime.tryParse('$at') == null) return null;
    return 'Hẹn lấy ${baristaTime(at).split(' ').last}';
  }
}

/// The Backend (or the Demo kitchen) refused a command because the ticket is no longer what the screen showed: somebody took it, it was
/// remade, or it is on hold. The list is read again and the reason shown.
class KdsConflict implements Exception {
  const KdsConflict([this.message]);
  final String? message;
  @override
  String toString() => message ?? 'Phiếu đã thay đổi.';
}

/// The command was sent but no answer came back. The same request (same key and body) is kept for [KdsSource.retryUncertain]; nothing
/// else can be sent until it is resolved, so a lost answer can never become a second action.
class KdsUncertain implements Exception {
  const KdsUncertain([this.message]);
  final String? message;
  @override
  String toString() =>
      message ??
      'Chưa xác minh được kết quả. Kiểm tra trạng thái hoặc gửi lại đúng yêu cầu cũ.';
}

/// Where the Barista workspace gets tickets and sends commands. Demo and Main are separate implementations and never fall back to each
/// other. Errors: [KdsConflict] (stale), [KdsUncertain] (no answer), `SessionExpiredException` (the sign-in ended); anything else is a
/// plain failure of that call.
abstract interface class KdsSource {
  /// The tickets of the active queue (first page).
  Future<List<KdsTicket>> fetch();

  /// More pages exist beyond what [fetch] returned.
  bool get hasMore;
  Future<List<KdsTicket>> fetchMore();

  /// The ticket with its lines (and print jobs, cups) read fresh.
  Future<KdsTicket> detail(String id);

  /// Cup-by-cup state of a `CupV1` ticket; null for a whole-order ticket.
  Future<MainCupSnapshot?> cups(KdsTicket ticket);

  Future<void> accept(KdsTicket ticket, {required String actorName});
  Future<void> markReady(KdsTicket ticket);

  /// `start` or `ready` for one cup.
  Future<void> cupAction(MainCup cup, String action);

  /// Whether this source can show print jobs and ask the Backend for labels or a reprint. Printing itself is done by the Backend's
  /// print-job pipeline (with its audit), never by this app; the app never marks a job printed.
  bool get supportsPrinting;

  /// The Backend's preview of a print job (read only: it creates nothing and prints nothing).
  Future<JsonObject> preview(String jobId);

  /// Asks the Backend to print labels for the chosen lines (`itemId` + `copies`).
  Future<void> requestLabels(KdsTicket ticket, List<JsonObject> selection);

  /// Asks the Backend to print the slip of [job] again.
  Future<void> reprintSlip(KdsTicket ticket, JsonObject job);

  /// A command was sent without an answer; true until [retryUncertain] settles it.
  bool get hasUncertain;
  Future<void> retryUncertain();

  void dispose();
}
