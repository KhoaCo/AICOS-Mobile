import '../models/authentication_models.dart';
import '../models/main_operations.dart';
import 'main_identity_repository.dart';

/// Two bounded GET contracts, never the management users API or guessed names.
class MainOrderActorRepository {
  MainOrderActorRepository(this.identity);
  final MainIdentityRepository identity;

  Iterable<List<String>> _batches(Iterable<String> ids) sync* {
    final unique = ids.toSet().toList();
    for (var i = 0; i < unique.length; i += 50) {
      yield unique.sublist(i, (i + 50).clamp(0, unique.length));
    }
  }

  Future<Map<String, String>> names(Iterable<String> staffIds) async {
    final names = <String, String>{};
    final requested = staffIds.toSet();
    final current = identity.user;
    if (current != null &&
        requested.contains(current.id) &&
        current.fullName.trim().isNotEmpty) {
      names[current.id] = current.fullName.trim();
    }
    try {
      for (final batch in _batches(
        requested.where((id) => !names.containsKey(id)),
      )) {
        final rows = jsonObjects(
          await identity.request(
            'GET',
            Uri(
              path: '/api/v1/identity/staff/display-names',
              queryParameters: {'ids': batch.join(',')},
            ).toString(),
          ),
        );
        for (final row in rows) {
          if (batch.contains(row['id']) &&
              row['fullName'] is String &&
              (row['fullName'] as String).trim().isNotEmpty) {
            names[row['id'] as String] = (row['fullName'] as String).trim();
          }
        }
      }
    } on SessionExpiredException {
      rethrow;
    } on AuthenticationException {
      /* Names are optional; do not hide an order if Identity is unavailable. */
    } on FormatException {
      /* Never invent a replacement name. */
    } on TypeError {
      /* Optional metadata from an older API is ignored. */
    }
    return names;
  }

  Future<Map<String, JsonObject>> forOrders(
    Iterable<String> orderIds,
    String branchId,
  ) async {
    final actors = <String, JsonObject>{};
    try {
      for (final batch in _batches(orderIds)) {
        final rows = jsonObjects(
          await identity.request(
            'GET',
            Uri(
              path: '/api/v1/orders/staff/creators',
              queryParameters: {'ids': batch.join(','), 'branchId': branchId},
            ).toString(),
          ),
        );
        for (final row in rows) {
          if (batch.contains(row['orderId'])) {
            actors[row['orderId'] as String] = row;
          }
        }
      }
      final resolved = await names(
        actors.values.map((a) => a['cashierId']).whereType<String>(),
      );
      for (final actor in actors.values) {
        actor['cashierName'] = resolved[actor['cashierId']];
      }
    } on SessionExpiredException {
      rethrow;
    } on AuthenticationException {
      /* Older runtimes still show tickets without actor enrichment. */
    } on FormatException {
      /* Partial metadata must not disable preparation controls. */
    } on TypeError {
      /* Keep the real ticket without inventing a name. */
    }
    return actors;
  }
}
