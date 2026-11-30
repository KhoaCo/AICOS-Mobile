import '../models/main_cup_serving.dart';
import '../models/authentication_models.dart';
import 'main_identity_repository.dart';
import 'main_order_actor_repository.dart';

class MainCupServingRepository {
  MainCupServingRepository(this.identity);
  final MainIdentityRepository identity;

  Future<MainCupSnapshot> load(String orderId) async {
    final data = Map<String, dynamic>.from(
      await identity.request(
            'GET',
            Uri(
              path: '/api/v1/kitchen/cups',
              queryParameters: {'orderId': orderId},
            ).toString(),
          )
          as Map,
    );
    final snapshot = MainCupSnapshot.fromJson(data);
    final owners = snapshot.cups
        .map((cup) => cup.owner)
        .whereType<String>()
        .toSet();
    if (owners.isEmpty) return snapshot;
    final names = await MainOrderActorRepository(identity).names(owners);
    return MainCupSnapshot.fromJson(data, ownerNames: Map.unmodifiable(names));
  }

  Future<void> execute(MainCupIntent intent) async {
    if (identity.user?.id != intent.actorId) {
      throw const AuthenticationException(
        'Nhân viên đã thay đổi. Không gửi lại thao tác của phiên cũ.',
      );
    }
    await identity.request(
      'POST',
      '/api/v1/kitchen/cups/${Uri.encodeComponent(intent.cupId)}/${intent.action}',
      headers: {'Idempotency-Key': intent.key},
      body: intent.body,
    );
  }
}

/// Retained verbatim after an uncertain timeout; refresh never fabricates an ACK.
class MainCupIntent {
  MainCupIntent(
    MainCup cup,
    this.action,
    this.key, {
    required this.actorId,
    String? reason,
    String? evidence,
  }) : cupId = cup.id,
       body = Map.unmodifiable({
         'expectedVersion': cup.version,
         'expectedCycle': cup.cycle,
         if (cup.routeVersion != null) 'expectedRouteVersion': cup.routeVersion,
         'claimId': cup.claim?['id'],
         'fence': cup.claim?['fence'],
         'confirmedAtBar': action == 'release',
         // Only a manager's resolution carries a reason and the evidence behind it.
         'reason': ?reason?.trim(),
         'evidence': ?evidence,
       });
  final String cupId, action, key;
  final String actorId;
  final Map<String, dynamic> body;
}
