import '../models/main_operations.dart';
import 'main_branch_menu_parser.dart';
import 'main_identity_repository.dart';
import 'product_catalog_repository.dart';

class MainProductCatalogRepository implements ProductCatalogRepository {
  MainProductCatalogRepository(this.identity, this.branchId);
  final MainIdentityRepository identity;
  final String branchId;
  @override
  ProductCatalogData? get initialData => null;

  @override
  Future<ProductCatalogData> load() async => parseBranchMenu(
    jsonObject(
      await identity.request('GET', '/api/v1/menu/branches/$branchId/menu'),
    ),
    branchId,
  );
}
