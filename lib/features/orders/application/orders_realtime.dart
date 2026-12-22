import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase/supabase_providers.dart';
import '../../admin/application/admin_providers.dart';
import '../../auth/application/auth_providers.dart';
import 'orders_providers.dart';

// ============================================================
// Realtime: "خط مفتوح" مع القاعدة.
// بدل ما التطبيق يسأل كل شوي "في جديد؟"، القاعدة بتبعتله لحالها
// أول ما يتغيّر أي طلب (زي إشعار).
// Realtime بيحترم RLS ← الزبون بيوصله تحديثات طلباته هو بس.
//
// أي شاشة بدها تحديث مباشر بتعمل: ref.watch(ordersRealtimeProvider)
// ولما ما يضل ولا شاشة تراقبه ← الخط بيتسكّر لحاله (autoDispose).
// ============================================================
final ordersRealtimeProvider = Provider.autoDispose<void>((ref) {
  final user = ref.watch(currentUserProvider);
  if (user == null) return;

  final client = ref.watch(supabaseClientProvider);
  final channel =
      client
          .channel('orders-${user.id}')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'orders',
            callback: (_) {
              // شي تغيّر ← خلّي الشاشات تجيب أحدث نسخة
              ref.invalidate(myOrdersProvider);
              ref.invalidate(orderProvider);
              ref.invalidate(adminOrdersProvider);
            },
          )
          .subscribe();

  ref.onDispose(() => client.removeChannel(channel));
});
