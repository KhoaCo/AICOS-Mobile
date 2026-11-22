import 'main_operations.dart';

/// An already confirmed move, retained until its Backend ACK is verified.
class PendingTableTransfer {
  const PendingTableTransfer({
    required this.sessionId,
    required this.source,
    required this.target,
    required this.operationId,
  });

  final String sessionId;
  final MainDiningTable source, target;
  final String? operationId;
}
