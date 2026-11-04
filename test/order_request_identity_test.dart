import 'package:aicos_mobile/controllers/create_order_controller.dart';
import 'package:aicos_mobile/controllers/order_request_identity.dart';
import 'package:aicos_mobile/models/order_creation_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  CartItem item() {
    final source = CreateOrderController();
    final product = source.filteredProducts.first;
    source.dispose();
    return CartItem(
      id: 'line',
      product: product,
      size: product.sizes.first,
      quantity: 1,
      toppings: const [],
    );
  }

  test('unchanged cart keeps request key through draft restoration', () {
    final line = item();
    final identity = OrderRequestIdentity();
    final key = identity.forCart(
      scope: 'main:user:branch:table',
      guests: 2,
      customerName: '',
      items: [line],
    );
    final restored = OrderRequestIdentity(
      id: identity.id,
      signature: identity.signature,
    );
    expect(
      restored.forCart(
        scope: 'main:user:branch:table',
        guests: 2,
        customerName: '',
        items: [line.copyWith(id: 'restored-line')],
      ),
      key,
    );
  });
  test('changed quantity or branch creates a new request identity', () {
    final line = item();
    final identity = OrderRequestIdentity();
    final first = identity.forCart(
      scope: 'main:user:branch:table',
      guests: 2,
      customerName: '',
      items: [line],
    );
    final changed = identity.forCart(
      scope: 'main:user:branch:table',
      guests: 2,
      customerName: '',
      items: [line.copyWith(quantity: 2)],
    );
    expect(changed, isNot(first));
    final otherBranch = identity.forCart(
      scope: 'main:user:other-branch:table',
      guests: 2,
      customerName: '',
      items: [line.copyWith(quantity: 2)],
    );
    expect(otherBranch, isNot(changed));
    identity.clear();
    expect(identity.id, isNull);
  });
}
