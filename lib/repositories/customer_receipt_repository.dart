import '../models/customer_receipt.dart';
import '../models/main_operations.dart';
import 'main_identity_repository.dart';

Future<ReceiptStore> loadReceiptStore(
  MainIdentityRepository identity,
  String branchId,
) async {
  final data = jsonObject(
    await identity.request(
      'GET',
      '/api/v1/identity/branches/${Uri.encodeComponent(branchId)}',
    ),
  );
  if (data['id'] != branchId) {
    throw const FormatException('Thông tin cửa hàng không khớp chi nhánh.');
  }
  String? field(String key) {
    final value = data[key] as String?;
    return value?.trim().isNotEmpty == true ? value!.trim() : null;
  }

  if (field('name') == null) {
    throw const FormatException('Chưa xác minh tên chi nhánh.');
  }
  final brand = await _brandOf(identity);
  return ReceiptStore(
    name: field('name'),
    address: field('address'),
    phone: field('phone'),
    brandName: brand?.name.isNotEmpty == true ? brand!.name : null,
    brandLogo: brand?.logoUrl,
  );
}

/// The brand of the signed-in account for the slip's heading. A slip is never held back by it: without it the slip says "AICOS".
Future<({String name, String? logoUrl})?> _brandOf(
  MainIdentityRepository identity,
) async {
  final tenantId = identity.user?.tenantId;
  if (tenantId == null) return null;
  try {
    return await identity.brand(tenantId);
  } catch (_) {
    return null;
  }
}
