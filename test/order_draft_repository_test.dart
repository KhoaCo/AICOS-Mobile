import 'package:aicos_mobile/controllers/create_order_controller.dart';
import 'package:aicos_mobile/models/order_creation_models.dart';
import 'package:aicos_mobile/repositories/order_draft_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final drafts = OrderDraftRepository.instance;

  tearDown(drafts.reset);

  test('draft is saved and restored independently for each table', () {
    final source = CreateOrderController();
    final restored = CreateOrderController();
    addTearDown(source.dispose);
    addTearDown(restored.dispose);
    final product = source.filteredProducts.first;
    final item = CartItem(
      id: '',
      product: product,
      size: product.sizes.first,
      sugar: '100%',
      ice: 'Bình thường',
      toppings: const [],
      quantity: 2,
    );
    source.addItem(item);

    drafts.save(tableCode: 'S01', guestCount: 3, items: source.cart);
    final draft = drafts.findByTable('S01')!;
    restored.restoreCart(draft.items);

    expect(draft.guestCount, 3);
    expect(restored.totalQuantity, 2);
    expect(drafts.findByTable('S02'), isNull);
  });

  test('saving an empty cart removes the draft', () {
    drafts.save(tableCode: 'S01', guestCount: 1, items: const []);

    expect(drafts.findByTable('S01'), isNull);
  });
}
