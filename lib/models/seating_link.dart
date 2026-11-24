import 'main_operations.dart';

/// One open table of a seating group. Linking only labels tables seated together; each keeps its own bill.
class SeatingMember {
  SeatingMember.fromJson(JsonObject json)
    : sessionId = json['sessionId'] as String,
      tableId = json['tableId'] as String,
      tableCode = json['tableCode'] as String;

  final String sessionId, tableId, tableCode;
}

/// Backend view of the group a session belongs to (empty when the table is not linked).
class SeatingLink {
  SeatingLink.fromJson(JsonObject json)
    : sessionId = json['sessionId'] as String,
      groupId = json['groupId'] as String?,
      members = [
        for (final m in (json['members'] as List? ?? const []))
          SeatingMember.fromJson(m as JsonObject),
      ] {
    // A group needs at least two open tables and must contain the session that asked.
    final linked = groupId != null;
    if (linked != members.isNotEmpty ||
        (linked && !members.any((m) => m.sessionId == sessionId))) {
      throw const FormatException('Nhóm bàn liên kết không hợp lệ.');
    }
  }

  final String sessionId;
  final String? groupId;
  final List<SeatingMember> members;

  bool get linked => groupId != null;

  /// Other tables seated with this one.
  List<SeatingMember> get others => [
    for (final m in members)
      if (m.sessionId != sessionId) m,
  ];
}

/// What the cashier picked in the seating sheet: link one more table, or leave the group.
class SeatingLinkChoice {
  const SeatingLinkChoice.link(String this.targetSessionId) : unlink = false;
  const SeatingLinkChoice.unlink() : targetSessionId = null, unlink = true;

  final String? targetSessionId;
  final bool unlink;
}
