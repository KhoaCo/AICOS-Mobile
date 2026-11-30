import '../models/main_operations.dart';
import '../models/authentication_models.dart';
import '../utils/vietqr_payload.dart';
import 'main_identity_repository.dart';

/// The branch's fixed (no-amount) bank QR with [content] as the transfer content, checked before use; null when the channel is not
/// available or anything looks wrong, so a slip simply prints without it.
Future<({String payload, String content})?> fetchTransferQr(
  MainIdentityRepository identity,
  String branchId,
  String content,
) async {
  if (identity.user?.canOperateCounter != true) return null;
  final text = content.trim().toUpperCase();
  if (text.isEmpty || text.length > 25) return null;
  try {
    final data = jsonObject(
      await identity.request(
        'GET',
        '/api/v1/payments/staff/transfer-qr?branchId=${Uri.encodeQueryComponent(branchId)}&content=${Uri.encodeQueryComponent(text)}',
      ),
    );
    final payload = data['payload'];
    if (data['available'] != true ||
        payload is! String ||
        !isStaticVietQrPayload(payload)) {
      return null;
    }
    return (payload: payload, content: text);
  } on SessionExpiredException {
    rethrow;
  } catch (_) {
    return null;
  }
}
