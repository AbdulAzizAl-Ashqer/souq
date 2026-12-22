import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/empty_state.dart';
import '../../auth/application/auth_providers.dart';
import '../../products/presentation/widgets/product_art.dart';
import '../application/orders_providers.dart';
import '../application/orders_realtime.dart';
import '../domain/order.dart';
import 'widgets/order_widgets.dart';

// ============================================================
// طلباتي — من جدول orders. RLS بيضمن إن كل زبون بيشوف طلباته هو بس،
// حتى لو حدا عدّل التطبيق وطلب "كل الطلبات".
// ============================================================
class OrdersScreen extends ConsumerWidget {
  const OrdersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final orders = ref.watch(myOrdersProvider);
    // الأدمن غيّر الحالة؟ بتتحدّث هون فوراً بدون تحديث الصفحة
    ref.watch(ordersRealtimeProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'طلباتي',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body:
          user == null
              ? EmptyState(
                icon: Icons.lock_outline_rounded,
                title: 'سجّل الدخول لعرض طلباتك',
                message: 'طلباتك محفوظة في حسابك ولا يطّلع عليها أحد سواك.',
                actionLabel: 'تسجيل الدخول',
                onAction: () => context.push('/sign-in'),
              )
              : orders.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error:
                    (_, __) => EmptyState(
                      icon: Icons.wifi_off_rounded,
                      title: 'تعذّر تحميل الطلبات',
                      message: 'تحقق من اتصالك بالإنترنت ثم حاول مرة أخرى.',
                      actionLabel: 'إعادة المحاولة',
                      onAction: () => ref.invalidate(myOrdersProvider),
                    ),
                data:
                    (list) =>
                        list.isEmpty
                            ? EmptyState(
                              icon: Icons.receipt_long_outlined,
                              title: 'لا توجد طلبات بعد',
                              message:
                                  'عند إتمام أول طلب، ستتمكن من تتبّعه هنا خطوة بخطوة.',
                              actionLabel: 'ابدأ التسوّق',
                              onAction: () => context.go('/'),
                            )
                            : RefreshIndicator(
                              onRefresh:
                                  () => ref.refresh(myOrdersProvider.future),
                              child: Center(
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: 620,
                                  ),
                                  child: ListView.separated(
                                    physics:
                                        const AlwaysScrollableScrollPhysics(),
                                    padding: const EdgeInsets.fromLTRB(
                                      16,
                                      4,
                                      16,
                                      120,
                                    ),
                                    itemCount: list.length,
                                    separatorBuilder:
                                        (_, __) => const SizedBox(height: 12),
                                    itemBuilder:
                                        (context, i) => _OrderCard(
                                              order: list[i],
                                            )
                                            .animate(delay: (50 * (i % 8)).ms)
                                            .fadeIn(duration: 350.ms)
                                            .slideY(
                                              begin: 0.12,
                                              end: 0,
                                              curve: AppMotion.curve,
                                            ),
                                  ),
                                ),
                              ),
                            ),
              ),
    );
  }
}

class _OrderCard extends ConsumerWidget {
  const _OrderCard({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const maxThumbs = 4;
    final thumbs = order.items.take(maxThumbs).toList();
    final extra = order.items.length - thumbs.length;

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/orders/${order.id}'),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    'طلب #${order.id}',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const Spacer(),
                  OrderStatusPill(status: order.status),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                formatOrderDate(order.createdAt),
                style: const TextStyle(fontSize: 12, color: AppColors.muted),
              ),
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final item in thumbs)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 6),
                      child: SizedBox(
                        width: 40,
                        height: 50,
                        child: ArchFrame(
                          bottomRadius: 8,
                          child: ProductArtwork(product: item.product),
                        ),
                      ),
                    ),
                  if (extra > 0)
                    Container(
                      width: 40,
                      height: 50,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(
                        color: AppColors.ground,
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(20),
                          bottom: Radius.circular(8),
                        ),
                      ),
                      child: Text(
                        '+$extra',
                        textDirection: TextDirection.ltr,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.muted,
                        ),
                      ),
                    ),
                  const Spacer(),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '${order.itemCount} قطع',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.muted,
                        ),
                      ),
                      Text(
                        formatPrice(order.totalCents),
                        textDirection: TextDirection.ltr,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              if (order.status == OrderStatus.pending) ...[
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed:
                        () => resumePayment(
                          context,
                          ref.read(ordersRepositoryProvider),
                          order.id,
                        ),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(44),
                      side: const BorderSide(color: AppColors.brand),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text('إكمال الدفع'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
