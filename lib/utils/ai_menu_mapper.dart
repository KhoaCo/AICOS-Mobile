import '../models/customer/ai_models.dart';
import '../models/order_creation_models.dart';

/// Build the AI menu snapshot from [Product] rows (parity with web `toAiMenuItems`).
List<AiMenuItem> toAiMenuItems(Iterable<Product> products) {
  return [
    for (final p in products)
      if (p.available)
        AiMenuItem(
          id: p.id,
          name: p.name,
          price: p.price,
          category: p.categoryName ?? p.category.name,
          description: p.description.isEmpty ? null : p.description,
          sizes: [
            for (final s in p.sizes)
              AiOptionDelta(label: s.name, priceDelta: s.extraPrice),
          ],
          sugarLevels: [for (final s in p.sugarOptions) s.name],
          iceLevels: [for (final s in p.iceOptions) s.name],
          toppings: [
            for (final group in p.optionGroups)
              if (group.kind == ProductOptionGroupKind.topping)
                for (final o in group.options)
                  AiOptionDelta(label: o.name, priceDelta: o.price),
          ],
        ),
  ];
}
