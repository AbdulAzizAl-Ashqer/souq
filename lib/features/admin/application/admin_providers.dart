import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/supabase/supabase_providers.dart';
import '../../products/domain/product.dart';
import '../data/admin_repository.dart';

final adminRepositoryProvider = Provider<AdminRepository>(
  (ref) => AdminRepository(ref.watch(supabaseClientProvider)),
);

final adminProductsProvider = FutureProvider<List<Product>>(
  (ref) => ref.watch(adminRepositoryProvider).fetchAllProducts(),
);

final adminOrdersProvider = FutureProvider<List<AdminOrder>>(
  (ref) => ref.watch(adminRepositoryProvider).fetchAllOrders(),
);
