import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mini_store/features/cart/application/cart_controller.dart';
import 'package:mini_store/features/products/domain/product.dart';

Product _product(int priceCents) => Product(
  id: priceCents,
  name: 'P',
  description: null,
  priceCents: priceCents,
  imageUrl: null,
  stock: 10,
  category: ProductCategory.home,
);

({int subtotal, int shipping, int total}) _totals(List<CartLine> lines) {
  final container = ProviderContainer(
    overrides: [cartLinesProvider.overrideWith((ref) => lines)],
  );
  addTearDown(container.dispose);
  return container.read(cartTotalsProvider);
}

void main() {
  group('cartTotalsProvider', () {
    test('empty cart has no shipping fee', () {
      expect(_totals(const []), (subtotal: 0, shipping: 0, total: 0));
    });

    test('charges shipping below the free-shipping threshold', () {
      final t = _totals([CartLine(_product(1200), 2)]);
      expect(t.subtotal, 2400);
      expect(t.shipping, shippingFeeCents);
      expect(t.total, 2400 + shippingFeeCents);
    });

    test('shipping is free at or above the threshold', () {
      final t = _totals([CartLine(_product(freeShippingThresholdCents), 1)]);
      expect(t.shipping, 0);
      expect(t.total, freeShippingThresholdCents);
    });
  });
}
