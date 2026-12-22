/// أقسام المتجر — نفس القيم المسموحة بعمود category بالقاعدة
enum ProductCategory {
  tech,
  accessories,
  home,
  stationery;

  /// من النص اللي جاي من القاعدة ('tech') ← للقيمة بالـ enum
  static ProductCategory fromKey(String? key) => values.firstWhere(
    (c) => c.name == key,
    orElse: () => ProductCategory.home,
  );
}

class Product {
  const Product({
    required this.id,
    required this.name,
    required this.description,
    required this.priceCents,
    required this.imageUrl,
    required this.stock,
    required this.category,
    this.isActive = true,
  });

  final int id;
  final String name;
  final String? description;
  final int priceCents;
  final String? imageUrl;
  final int stock;
  final ProductCategory category;

  /// معروض بالمتجر؟ (الأدمن بيخفي المنتج بدل ما يحذفه)
  final bool isActive;

  bool get inStock => stock > 0;

  factory Product.fromJson(Map<String, dynamic> json) => Product(
    id: json['id'] as int,
    name: json['name'] as String,
    description: json['description'] as String?,
    priceCents: json['price_cents'] as int,
    imageUrl: json['image_url'] as String?,
    stock: json['stock'] as int,
    category: ProductCategory.fromKey(json['category'] as String?),
    isActive: json['is_active'] as bool? ?? true,
  );
}
