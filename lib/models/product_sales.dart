import 'main_operations.dart';

/// What one product sold over a range: cups (the quantity on the order lines), the money of those lines and in how many orders.
class ProductSale {
  const ProductSale({
    required this.name,
    required this.cups,
    required this.revenue,
    required this.orders,
  });
  final String name;
  final int cups, revenue, orders;
}

/// The products the branch sold over a range, best seller first, worked out from the orders the Backend listed. Only orders that count as
/// sold: not cancelled, no-show or unfulfillable, and paid or completed (the rule the Backend uses for its own best sellers). The money is
/// the order lines at their prices, before any discount on the whole order. [partial] when the range had more orders than were read.
class ProductSales {
  const ProductSales(this.products, this.soldOrders, {this.partial = false});

  factory ProductSales.fromOrders(
    Iterable<MainOrder> orders, {
    bool partial = false,
  }) {
    final cups = <String, int>{}, revenue = <String, int>{};
    final names = <String, String>{}, count = <String, int>{};
    var sold = 0;
    for (final order in orders) {
      if (order.isVoid ||
          !(order.paymentStatus == 'Paid' || order.status == 'Completed')) {
        continue;
      }
      sold++;
      final seen = <String>{};
      for (final line in order.items) {
        final name = '${line['productName'] ?? ''}'.trim();
        if (name.isEmpty) continue;
        final key = '${line['productId'] ?? name}';
        names.putIfAbsent(key, () => name);
        cups[key] = (cups[key] ?? 0) + wholeVnd(line['quantity']);
        revenue[key] = (revenue[key] ?? 0) + wholeVnd(line['totalPrice']);
        if (seen.add(key)) count[key] = (count[key] ?? 0) + 1;
      }
    }
    final products =
        [
          for (final key in cups.keys)
            ProductSale(
              name: names[key]!,
              cups: cups[key]!,
              revenue: revenue[key]!,
              orders: count[key]!,
            ),
        ]..sort((a, b) {
          final byCups = b.cups.compareTo(a.cups);
          return byCups != 0 ? byCups : a.name.compareTo(b.name);
        });
    return ProductSales(products, sold, partial: partial);
  }

  /// Best seller first (the same number of cups: by name).
  final List<ProductSale> products;

  /// How many of the listed orders counted as sold.
  final int soldOrders;
  final bool partial;

  int get totalCups => products.fold(0, (sum, p) => sum + p.cups);
  int get totalRevenue => products.fold(0, (sum, p) => sum + p.revenue);
}
