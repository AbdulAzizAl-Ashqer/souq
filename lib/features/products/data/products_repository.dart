import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/product.dart';

class ProductsRepository {
  ProductsRepository(this._client);

  final SupabaseClient _client;

  /// جيب المنتجات المعروضة، الأحدث أول.
  /// هاد الكود بيتحوّل لطلب HTTP زي:
  /// GET /rest/v1/products?select=...&order=created_at.desc
  /// is_active = true: الزبون أصلاً ما بيشوف غيرها (RLS)، بس الأدمن بيشوف
  /// المخفية كمان ← فبنفلتر هون عشان المتجر يعرض المعروض بس.
  Future<List<Product>> fetchProducts() async {
    final rows = await _client
        .from('products')
        .select(
          'id, name, description, price_cents, image_url, stock, category',
        )
        .eq('is_active', true)
        .order('created_at', ascending: false);
    return rows.map(Product.fromJson).toList();
  }
}
