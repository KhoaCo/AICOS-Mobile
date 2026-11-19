import 'package:http/http.dart' as http;

import '../config/main_backend_config.dart';
import '../controllers/customer_session_controller.dart';
import '../controllers/main_staff_controller.dart';
import '../repositories/customer_repository.dart';
import '../repositories/demo_customer_repository.dart';
import '../repositories/main_operations_repository.dart';
import '../models/demo_table_repository.dart';
import '../repositories/authentication_repository.dart';
import '../repositories/main_identity_repository.dart';
import '../repositories/demo_authentication_repository.dart';
import '../repositories/demo_staff_operations_repository.dart';
import '../repositories/mock_product_repository.dart';
import '../repositories/mock_order_repository.dart';
import '../repositories/order_repository.dart';
import '../repositories/product_catalog_repository.dart';
import '../repositories/staff_operations_repository.dart';
import '../repositories/table_repository.dart';
import 'main_backend_client.dart';

/// Demo workflows and the main Identity adapter stay separate.
abstract final class AppDependencies {
  static final mainOperations = MainOperationsRepository(mainIdentity);
  static final mainStaff = MainStaffController(mainOperations);
  static final mainIdentity = MainIdentityRepository(
    MainBackendClient(
      baseUrl: MainBackendConfig.endpoint,
      client: http.Client(),
    ),
  );

  static const AuthenticationRepository authentication =
      DemoAuthenticationRepository();

  static final TableMapRepository tables = DemoTableRepository.instance;

  static const ProductCatalogRepository productCatalog =
      MockProductRepository();

  static final OrderRepository orders = MockOrderRepository();

  static final StaffOperationsRepository staffOperations =
      DemoStaffOperationsRepository.instance;

  /// Guest and member screens. Demo data until the Backend adapter for customers exists (see docs/CUSTOMER_GUEST_UI.md).
  static final CustomerRepository customers = DemoCustomerRepository();
  static final customerSession = CustomerSessionController(customers);
}
