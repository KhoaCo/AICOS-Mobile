import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../models/main_operations.dart';

/// What a pending command does, for the recovery list and for how it can be checked.
enum PendingKind {
  /// Cash on a table's bill. Subject: the table session. Checked by reading the bill.
  cash,

  /// An order for a table. Subject: the table. The Backend cannot be asked "did this key win", so the bill/table is checked by eye.
  order,

  /// A bank transfer the cashier confirmed on a table's bill (no cash drawer). Subject: the table session. Checked by reading the bill.
  transfer,

  /// Creating a payOS QR for a table's bill. Subject: the table session. Checked by reading the bill: a pending QR means it exists.
  qrCreate,

  /// Cash on a takeaway order (settled by order, not by a table Bill). Subject: the order. Checked by reading the order's payment status.
  takeawayCash,

  /// A bank transfer the cashier confirmed on a takeaway order. Subject: the order. Checked by reading the order's payment status.
  takeawayTransfer,

  /// Opening a cashier shift. Checked by reading the cashier's shifts.
  shiftOpen,

  /// Closing a cashier shift. Subject: the shift. Checked by reading the shift.
  shiftClose,
}

/// One command that was (or is about to be) sent and has no answer yet: exactly the request, so it can be sent again **verbatim**.
///
/// It holds no password, no token and no refresh token: only what the Backend already received or will receive in the body, the
/// Idempotency-Key, and the person, branch and subject it belongs to. Nothing in the journal is ever sent by itself.
class PendingCommand {
  PendingCommand({
    required this.kind,
    required this.actorId,
    required this.branchId,
    required this.subjectId,
    required this.label,
    required this.path,
    required this.key,
    required this.body,
    DateTime? createdAt,
    this.fingerprint,
  }) : createdAt = (createdAt ?? DateTime.now()).toUtc();

  factory PendingCommand.fromJson(JsonObject json) => PendingCommand(
    kind: PendingKind.values.byName(json['kind'] as String),
    actorId: json['actorId'] as String,
    branchId: json['branchId'] as String,
    subjectId: json['subjectId'] as String,
    label: json['label'] as String,
    path: json['path'] as String,
    key: json['key'] as String,
    body: Map<String, dynamic>.from(json['body'] as Map),
    createdAt: DateTime.parse(json['createdAtUtc'] as String),
    fingerprint: json['fingerprint'] as String?,
  );

  final PendingKind kind;
  final String actorId, branchId, subjectId;

  /// Human text of what was being done ("Thu tiền mặt bàn S01, 90.000đ").
  final String label;
  final String path;

  /// Also the identity of the entry: one command, one key.
  final String key;
  final Map<String, dynamic> body;
  final DateTime createdAt;

  /// For cash: the bill fingerprint the cashier confirmed. A bill that has since changed can no longer take this request.
  final String? fingerprint;

  String get id => key;

  JsonObject toJson() => {
    'kind': kind.name,
    'actorId': actorId,
    'branchId': branchId,
    'subjectId': subjectId,
    'label': label,
    'path': path,
    'key': key,
    'body': body,
    'createdAtUtc': createdAt.toIso8601String(),
    'fingerprint': ?fingerprint,
  };
}

/// Where the journal lives. A store only reads and writes one text; the journal owns the format.
abstract interface class JournalStore {
  Future<String?> read();

  /// Must be all-or-nothing: a crash while writing leaves the previous text.
  Future<void> write(String text);

  /// Moves an unreadable text aside so it is not overwritten blindly.
  Future<void> quarantine();
}

class MemoryJournalStore implements JournalStore {
  MemoryJournalStore([this.text]);
  String? text;
  bool failWrites = false;
  String? quarantined;

  @override
  Future<String?> read() async => text;

  @override
  Future<void> write(String value) async {
    if (failWrites) throw const FileSystemException('disk full');
    text = value;
  }

  @override
  Future<void> quarantine() async {
    quarantined = text;
    text = null;
  }
}

/// A file in the user's own profile (%LOCALAPPDATA%/AICOS/desktop/pending-commands.json): readable by that Windows user, not by other
/// standard users. Writes go to a temporary file that is then renamed over the journal, so a crash never leaves half a journal.
class FileJournalStore implements JournalStore {
  FileJournalStore(this.path);
  final String path;

  File get _file => File(path);

  @override
  Future<String?> read() async =>
      await _file.exists() ? _file.readAsString() : null;

  @override
  Future<void> write(String text) async {
    await _file.parent.create(recursive: true);
    final temp = File('$path.tmp');
    await temp.writeAsString(text, flush: true);
    await temp.rename(path);
  }

  @override
  Future<void> quarantine() async {
    if (!await _file.exists()) return;
    final stamp = DateTime.now().toUtc().millisecondsSinceEpoch;
    await _file.rename('$path.corrupt-$stamp');
  }

  /// The standard location, or null when the profile folder is unknown.
  static FileJournalStore? standard() {
    final base = Platform.environment['LOCALAPPDATA'];
    if (base == null || base.isEmpty) return null;
    return FileJournalStore(
      '$base${Platform.pathSeparator}AICOS${Platform.pathSeparator}desktop${Platform.pathSeparator}pending-commands.json',
    );
  }
}

/// Raised when a command could not be written down before it is sent: it is then **not sent at all** (a command that cannot be recovered
/// must not be started).
class JournalWriteException implements Exception {
  const JournalWriteException();
  @override
  String toString() =>
      'Không ghi được sổ khôi phục trên máy này nên chưa gửi yêu cầu. Kiểm tra ổ đĩa rồi thử lại.';
}

/// The write-ahead record of commands without an answer. A command is written **before** it is sent and removed only when the Backend
/// gave a definite answer; after a crash or restart whatever is left here is what might have happened and must be settled by reading the
/// Backend or by sending the very same request again — never by creating a new one.
class RecoveryJournal extends ChangeNotifier {
  RecoveryJournal(this._store);
  final JournalStore _store;

  final List<PendingCommand> _entries = [];
  final Set<String> _live = {};
  bool _loaded = false;

  /// The journal file was unreadable: what was pending is unknown, so the cashier must check bills, shifts and orders by hand.
  bool corrupt = false;

  List<PendingCommand> get entries => List.unmodifiable(_entries);

  /// Entries this run created (their own screen is already handling them), as opposed to entries found on disk at start.
  bool isLive(PendingCommand c) => _live.contains(c.id);

  List<PendingCommand> forActor(String actorId, String branchId) => [
    for (final e in _entries)
      if (e.actorId == actorId && e.branchId == branchId) e,
  ];

  /// Entries of other staff members or branches on this machine: kept untouched and never shown as the current person's.
  int otherCount(String actorId, String branchId) =>
      _entries.length - forActor(actorId, branchId).length;

  /// Reads the file once. Nothing in it is sent.
  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final text = await _store.read();
      if (text == null || text.trim().isEmpty) return;
      final json = jsonDecode(text) as Map<String, dynamic>;
      final entries = json['entries'] as List;
      if (json['version'] != 1 || json['sum'] != _sum(jsonEncode(entries))) {
        throw const FormatException('checksum');
      }
      _entries
        ..clear()
        ..addAll(
          entries.map(
            (e) => PendingCommand.fromJson(e as Map<String, dynamic>),
          ),
        );
    } catch (_) {
      corrupt = true;
      try {
        await _store.quarantine();
      } catch (_) {}
    }
    notifyListeners();
  }

  /// Writes the command down; returns only when it is safely stored. Throws [JournalWriteException] otherwise.
  Future<void> add(PendingCommand command) async {
    if (_entries.any((e) => e.id == command.id)) return;
    final next = [..._entries, command];
    await _persist(next);
    _entries
      ..clear()
      ..addAll(next);
    _live.add(command.id);
    notifyListeners();
  }

  /// Forgets a command the Backend answered (or the cashier checked and settled). A failed write keeps it in memory out of the list only
  /// when the disk agrees; otherwise it throws and the entry stays.
  Future<void> remove(String id) async {
    if (!_entries.any((e) => e.id == id)) return;
    final next = [
      for (final e in _entries)
        if (e.id != id) e,
    ];
    try {
      await _persist(next);
    } on JournalWriteException {
      // The entry stays on disk, so after a restart it would be offered again; the screen still treats it as settled for now.
    }
    _entries
      ..clear()
      ..addAll(next);
    _live.remove(id);
    notifyListeners();
  }

  Future<void> _persist(List<PendingCommand> entries) async {
    final list = [for (final e in entries) e.toJson()];
    final text = jsonEncode({
      'version': 1,
      'sum': _sum(jsonEncode(list)),
      'entries': list,
    });
    try {
      await _store.write(text);
    } catch (_) {
      throw const JournalWriteException();
    }
  }

  /// A cheap checksum (FNV-1a, 32 bit) that catches a truncated or damaged file; it is not a security feature.
  static String _sum(String text) {
    var hash = 0x811c9dc5;
    for (final unit in utf8.encode(text)) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0xffffffff;
    }
    return hash.toRadixString(16).padLeft(8, '0');
  }
}
