import '../../products/domain/product.dart';

/// حالات الطلب — نفس القيم المسموحة بعمود status بالقاعدة
enum OrderStatus {
  pending,
  paid,
  shipped,
  cancelled;

  static OrderStatus fromKey(String? key) => values.firstWhere(
    (s) => s.name == key,
    orElse: () => OrderStatus.pending,
  );

  String get label => switch (this) {
    pending => 'بانتظار الدفع',
    paid => 'قيد التجهيز',
    shipped => 'تم الشحن',
    cancelled => 'ملغى',
  };
}

/// سطر بالطلب: المنتج + الكمية + السعر وقت الشراء (مش السعر الحالي)
class OrderItem {
  const OrderItem({
    required this.product,
    required this.quantity,
    required this.unitPriceCents,
  });

  final Product product;
  final int quantity;
  final int unitPriceCents;

  int get totalCents => unitPriceCents * quantity;

  factory OrderItem.fromJson(Map<String, dynamic> json) => OrderItem(
    product: Product.fromJson(json['products'] as Map<String, dynamic>),
    quantity: json['quantity'] as int,
    unitPriceCents: json['unit_price_cents'] as int,
  );
}

/// عنوان التوصيل
class ShippingAddress {
  const ShippingAddress({
    required this.name,
    required this.phone,
    required this.city,
    required this.line,
  });

  final String name;
  final String phone;
  final String city;
  final String line;

  Map<String, dynamic> toJson() => {
    'name': name,
    'phone': phone,
    'city': city,
    'line': line,
  };

  static ShippingAddress? fromJson(Map<String, dynamic>? json) {
    if (json == null) return null;
    return ShippingAddress(
      name: json['name'] as String? ?? '',
      phone: json['phone'] as String? ?? '',
      city: json['city'] as String? ?? '',
      line: json['line'] as String? ?? '',
    );
  }
}

class Order {
  const Order({
    required this.id,
    required this.status,
    required this.totalCents,
    required this.shippingCents,
    required this.createdAt,
    required this.paidAt,
    required this.address,
    required this.items,
  });

  final int id;
  final OrderStatus status;
  final int totalCents;
  final int shippingCents;
  final DateTime createdAt;
  final DateTime? paidAt;
  final ShippingAddress? address;
  final List<OrderItem> items;

  int get subtotalCents => totalCents - shippingCents;
  int get itemCount => items.fold(0, (sum, i) => sum + i.quantity);

  factory Order.fromJson(Map<String, dynamic> json) => Order(
    id: json['id'] as int,
    status: OrderStatus.fromKey(json['status'] as String?),
    totalCents: json['total_cents'] as int,
    shippingCents: json['shipping_cents'] as int? ?? 0,
    createdAt: DateTime.parse(json['created_at'] as String).toLocal(),
    paidAt:
        json['paid_at'] == null
            ? null
            : DateTime.parse(json['paid_at'] as String).toLocal(),
    address: ShippingAddress.fromJson(
      json['shipping_address'] as Map<String, dynamic>?,
    ),
    items: [
      for (final i in (json['order_items'] as List? ?? const []))
        if (i['products'] != null)
          OrderItem.fromJson(i as Map<String, dynamic>),
    ],
  );
}
