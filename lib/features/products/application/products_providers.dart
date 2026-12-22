import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/supabase/supabase_providers.dart';
import '../data/products_repository.dart';
import '../domain/product.dart';

final productsRepositoryProvider = Provider<ProductsRepository>(
  (ref) => ProductsRepository(ref.watch(supabaseClientProvider)),
);

/// FutureProvider بيعطينا 3 حالات جاهزة: تحميل ⏳ / بيانات / خطأ
final productsProvider = FutureProvider<List<Product>>(
  (ref) => ref.watch(productsRepositoryProvider).fetchProducts(),
);
