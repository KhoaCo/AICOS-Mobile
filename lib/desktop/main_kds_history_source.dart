import '../repositories/main_barista_repository.dart';
import '../repositories/main_operations_repository.dart';
import 'kds_source.dart';

/// Where the history page reads the tickets the bar has finished: made, served or cancelled. Read only; it never sends a command.
abstract interface class KdsHistorySource {
  /// The newest finished tickets (first page).
  Future<List<KdsTicket>> fetch();

  /// More pages exist beyond what the reads returned so far.
  bool get hasMore;

  /// The next page, added to what [fetch] returned.
  Future<List<KdsTicket>> fetchMore();

  /// The ticket with its lines, read fresh.
  Future<KdsTicket> detail(String id);

  void dispose();
}

/// The history of the branch's bar on the real Backend (the same list the phone app reads, with `history=true`).
class MainKdsHistorySource implements KdsHistorySource {
  MainKdsHistorySource(this.operations, String branchId)
    : _list = MainBaristaRepository(operations, branchId, pageSize: pageSize)
        ..history = true;

  /// One read asks for this many tickets (the Backend allows 100).
  static const pageSize = 50;

  final MainOperationsRepository operations;
  final MainBaristaRepository _list;

  @override
  Future<List<KdsTicket>> fetch() async {
    await _list.load();
    return _rows();
  }

  @override
  bool get hasMore => _list.hasMore;

  @override
  Future<List<KdsTicket>> fetchMore() async {
    await _list.load(append: true);
    return _rows();
  }

  List<KdsTicket> _rows() {
    final error = _list.error;
    if (error != null) throw StateError(error);
    return [for (final t in _list.tickets) KdsTicket.fromBarista(t)];
  }

  @override
  Future<KdsTicket> detail(String id) async {
    final repo = BaristaTicketRepository(operations, id);
    try {
      await repo.refresh();
      final detail = repo.detail;
      if (repo.error != null || detail == null) {
        throw StateError(repo.error ?? 'no detail');
      }
      return KdsTicket(detail);
    } finally {
      repo.dispose();
    }
  }

  @override
  void dispose() => _list.dispose();
}
