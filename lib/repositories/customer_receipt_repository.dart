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
  return ReceiptStore(
    name: field('name'),
    address: field('address'),
    phone: field('phone'),
  );
}
