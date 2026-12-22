import 'package:flutter_test/flutter_test.dart';
import 'package:mini_store/features/orders/domain/order.dart';
import 'package:mini_store/features/products/domain/product.dart';

Map<String, dynamic> _product(int id, {String category = 'tech'}) => {
  'id': id,
  'name': 'Product $id',
  'description': null,
  'price_cents': 1000,
  'image_url': null,
  'stock': 5,
  'category': category,
};

void main() {
  group('Order.fromJson', () {
    final json = {
      'id': 12,
      'status': 'paid',
      'total_cents': 3500,
      'shipping_cents': 500,
      'created_at': '2026-12-06T19:30:00Z',
      'paid_at': '2026-12-06T19:31:00Z',
      'shipping_address': {
        'name': 'Test',
        'phone': '0790000000',
        'city': 'Amman',
        'line': 'Street 1',
      },
      'order_items': [
        // unit price is a snapshot from purchase time, not the current price
        {'quantity': 2, 'unit_price_cents': 1000, 'products': _product(1)},
        {'quantity': 1, 'unit_price_cents': 1000, 'products': _product(2)},
        // a product hidden by RLS comes back as null and must be skipped
        {'quantity': 1, 'unit_price_cents': 999, 'products': null},
      ],
    };

    test('parses totals, status and address', () {
      final order = Order.fromJson(json);
      expect(order.id, 12);
      expect(order.status, OrderStatus.paid);
      expect(order.subtotalCents, 3000);
      expect(order.address?.city, 'Amman');
      expect(order.paidAt, isNotNull);
    });

    test('skips items whose product is not visible', () {
      final order = Order.fromJson(json);
      expect(order.items, hasLength(2));
      expect(order.itemCount, 3);
      expect(order.items.first.totalCents, 2000);
    });
  });

  group('enum parsing', () {
    test('OrderStatus falls back to pending for unknown values', () {
      expect(OrderStatus.fromKey('shipped'), OrderStatus.shipped);
      expect(OrderStatus.fromKey('???'), OrderStatus.pending);
      expect(OrderStatus.fromKey(null), OrderStatus.pending);
    });

    test('ProductCategory falls back to home', () {
      expect(ProductCategory.fromKey('stationery'), ProductCategory.stationery);
      expect(ProductCategory.fromKey('unknown'), ProductCategory.home);
    });

    test('Product.isActive defaults to true when the column is absent', () {
      expect(Product.fromJson(_product(1)).isActive, isTrue);
      expect(
        Product.fromJson({..._product(1), 'is_active': false}).isActive,
        isFalse,
      );
    });
  });
}
