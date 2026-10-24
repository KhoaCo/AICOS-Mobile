import '../config/app_config.dart';
import '../models/demo_table_repository.dart';
import '../repositories/api_authentication_repository.dart';
import '../repositories/api_order_repository.dart';
import '../repositories/api_product_catalog_repository.dart';
import '../repositories/api_staff_operations_repository.dart';
import '../repositories/api_table_repository.dart';
import '../repositories/authentication_repository.dart';
import '../repositories/demo_authentication_repository.dart';
import '../repositories/demo_staff_operations_repository.dart';
import '../repositories/mock_product_repository.dart';
import '../repositories/mock_order_repository.dart';
import '../repositories/order_repository.dart';
import '../repositories/product_catalog_repository.dart';
import '../repositories/staff_operations_repository.dart';
import '../repositories/table_repository.dart';
import 'authenticated_api_client.dart';
import 'token_store.dart';

abstract final class AppDependencies {
  static final TokenStore tokenStore = SecureTokenStore();

  static final AuthenticatedApiClient apiClient = AuthenticatedApiClient(
    baseUrl: AppConfig.apiBaseUrl,
    tokenStore: tokenStore,
  );

  static final AuthenticationRepository authentication = AppConfig.apiMode
      ? ApiAuthenticationRepository(
          baseUrl: AppConfig.apiBaseUrl,
          tokenStore: tokenStore,
        )
      : const DemoAuthenticationRepository();

  static final TableMapRepository tables = AppConfig.apiMode
      ? ApiTableRepository(client: apiClient)
      : DemoTableRepository.instance;

  static final ProductCatalogRepository productCatalog = AppConfig.apiMode
      ? ApiProductCatalogRepository(client: apiClient)
      : const MockProductRepository();

  static final OrderRepository orders = AppConfig.apiMode
      ? ApiOrderRepository(client: apiClient, tables: tables)
      : MockOrderRepository();

  static final StaffOperationsRepository staffOperations = AppConfig.apiMode
      ? ApiStaffOperationsRepository(client: apiClient, tables: tables)
      : DemoStaffOperationsRepository.instance;
}
