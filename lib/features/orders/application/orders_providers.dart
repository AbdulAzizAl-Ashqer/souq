import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/supabase/supabase_providers.dart';
import '../../auth/application/auth_providers.dart';
import '../data/orders_repository.dart';
import '../domain/order.dart';

final ordersRepositoryProvider = Provider<OrdersRepository>(
  (ref) => OrdersRepository(ref.watch(supabaseClientProvider)),
);

/// طلباتي — بتنعاد لحالها لما المستخدم يتغيّر (دخول/خروج)
final myOrdersProvider = FutureProvider<List<Order>>((ref) async {
  final user = ref.watch(currentUserProvider);
  if (user == null) return const [];
  return ref.watch(ordersRepositoryProvider).fetchMyOrders();
});

/// طلب واحد بالرقم (family = provider بياخد مدخل)
final orderProvider = FutureProvider.family<Order?, int>(
  (ref, id) => ref.watch(ordersRepositoryProvider).fetchOrder(id),
);
