import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/money.dart';
import '../../products/presentation/widgets/product_art.dart';
import '../../../core/widgets/app_snackbar.dart';
import '../application/orders_providers.dart';
import '../data/orders_repository.dart';
import '../application/orders_realtime.dart';
import '../domain/order.dart';
import 'widgets/order_widgets.dart';

// ============================================================
// تفاصيل الطلب: مسار التتبّع (طلب ← دفع ← شحن)، المنتجات، العنوان، المبالغ.
// ============================================================
class OrderDetailsScreen extends ConsumerWidget {
  const OrderDetailsScreen({super.key, required this.orderId});

  final int orderId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(orderProvider(orderId));
    // الأدمن غيّر الحالة؟ بتتحدّث هون فوراً بدون تحديث الصفحة
    ref.watch(ordersRealtimeProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'طلب #$orderId',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error:
            (_, __) => Center(
              child: TextButton(
                onPressed: () => ref.invalidate(orderProvider(orderId)),
                child: const Text('تعذّر التحميل. إعادة المحاولة'),
              ),
            ),
        data: (order) {
          if (order == null) {
            return Center(
              child: TextButton(
                onPressed: () => context.go('/orders'),
                child: const Text('الطلب غير موجود. العودة إلى طلباتي'),
              ),
            );
          }
          return _Body(order: order);
        },
      ),
    );
  }
}

class _Body extends ConsumerWidget {
  const _Body({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = order.address;
    final sections = <Widget>[
      _Card(child: _Tracker(order: order)),
      const SizedBox(height: 12),
      _Card(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          children: [
            for (var i = 0; i < order.items.length; i++) ...[
              if (i > 0)
                const Divider(
                  height: 1,
                  indent: 16,
                  endIndent: 16,
                  color: AppColors.line,
                ),
              _ItemRow(item: order.items[i]),
            ],
          ],
        ),
      ),
      if (a != null) ...[
        const SizedBox(height: 12),
        _Card(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.location_on_outlined,
                size: 20,
                color: AppColors.brand,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      a.name,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${a.city}، ${a.line}',
                      style: const TextStyle(
                        color: AppColors.muted,
                        height: 1.6,
                      ),
                    ),
                    Text(
                      a.phone,
                      textDirection: TextDirection.ltr,
                      style: const TextStyle(color: AppColors.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
      const SizedBox(height: 12),
      _Card(
        child: Column(
          children: [
            _row('المجموع الفرعي', formatPrice(order.subtotalCents)),
            _row(
              'الشحن',
              order.shippingCents == 0
                  ? 'مجاني'
                  : formatPrice(order.shippingCents),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Divider(height: 1, color: AppColors.line),
            ),
            _row(
              switch (order.status) {
                OrderStatus.pending => 'المستحق',
                OrderStatus.cancelled => 'الإجمالي',
                _ => 'المدفوع',
              },
              formatPrice(order.totalCents),
              bold: true,
            ),
          ],
        ),
      ),
      if (order.status == OrderStatus.pending) ...[
        const SizedBox(height: 20),
        FilledButton(
          onPressed:
              () => resumePayment(
                context,
                ref.read(ordersRepositoryProvider),
                order.id,
              ),
          child: Text('ادفع ${formatPrice(order.totalCents)}'),
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: () => _cancel(context, ref),
          style: TextButton.styleFrom(
            foregroundColor: const Color(0xFF9B2C2C),
            minimumSize: const Size.fromHeight(48),
          ),
          child: const Text('إلغاء الطلب'),
        ),
      ],
    ];

    return RefreshIndicator(
      onRefresh: () => ref.refresh(orderProvider(order.id).future),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
            children: sections
                .animate(interval: 50.ms)
                .fadeIn(duration: 350.ms)
                .slideY(begin: 0.08, end: 0, curve: AppMotion.curve),
          ),
        ),
      ),
    );
  }

  Future<void> _cancel(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('إلغاء الطلب؟'),
            content: const Text(
              'سيُلغى الطلب ولن تتمكن من دفعه لاحقاً. يمكنك إنشاء طلب جديد في أي وقت.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('تراجع'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xFF9B2C2C),
                ),
                child: const Text('إلغاء الطلب'),
              ),
            ],
          ),
    );
    if (ok != true) return;
    try {
      final status = await ref.read(ordersRepositoryProvider).cancel(order.id);
      ref.invalidate(orderProvider(order.id));
      ref.invalidate(myOrdersProvider);
      if (context.mounted) {
        showAppSnackBar(
          context,
          status == OrderStatus.paid
              ? 'تم دفع هذا الطلب بالفعل، لذا لم يُلغَ.'
              : 'تم إلغاء الطلب',
        );
      }
    } on OrderException catch (e) {
      if (context.mounted) showAppSnackBar(context, e.message, isError: true);
    }
  }

  Widget _row(String label, String value, {bool bold = false}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      children: [
        Text(
          label,
          style: TextStyle(
            color: bold ? AppColors.ink : AppColors.muted,
            fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
          ),
        ),
        const Spacer(),
        Text(
          value,
          textDirection: TextDirection.ltr,
          style: TextStyle(
            fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
            fontSize: bold ? 17 : 14,
          ),
        ),
      ],
    ),
  );
}

/// مسار التتبّع: 3 محطات، والخط بينهم بيتعبّى بحركة لحد الحالة الحالية
class _Tracker extends StatelessWidget {
  const _Tracker({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    if (order.status == OrderStatus.cancelled) {
      return Row(
        children: [
          const Expanded(
            child: Text(
              'تم إلغاء هذا الطلب ولن يُشحن.',
              style: TextStyle(color: AppColors.muted),
            ),
          ),
          OrderStatusPill(status: order.status),
        ],
      );
    }
    final reached = switch (order.status) {
      OrderStatus.pending => 0,
      OrderStatus.paid => 1,
      OrderStatus.shipped => 2,
      OrderStatus.cancelled => 0,
    };
    final steps = [
      ('تم استلام الطلب', formatOrderDateTime(order.createdAt)),
      (
        'تم الدفع',
        order.paidAt == null
            ? 'بانتظار الدفع'
            : formatOrderDateTime(order.paidAt!),
      ),
      ('تم الشحن', reached >= 2 ? 'في الطريق إليك' : 'خلال 1–3 أيام عمل'),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Text(
              'حالة الطلب',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            const Spacer(),
            OrderStatusPill(status: order.status),
          ],
        ),
        const SizedBox(height: 16),
        for (var i = 0; i < steps.length; i++)
          _Step(
            title: steps[i].$1,
            subtitle: steps[i].$2,
            done: i <= reached,
            isLast: i == steps.length - 1,
            lineDone: i < reached,
            delay: (150 * i).ms,
          ),
      ],
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({
    required this.title,
    required this.subtitle,
    required this.done,
    required this.isLast,
    required this.lineDone,
    required this.delay,
  });

  final String title;
  final String subtitle;
  final bool done;
  final bool isLast;
  final bool lineDone;
  final Duration delay;

  @override
  Widget build(BuildContext context) {
    final dot = Container(
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        color: done ? AppColors.brand : Colors.white,
        shape: BoxShape.circle,
        border: Border.all(
          color: done ? AppColors.brand : AppColors.line,
          width: 2,
        ),
      ),
      child:
          done
              ? const Icon(Icons.check_rounded, size: 14, color: Colors.white)
              : null,
    );

    return SizedBox(
      height: isLast ? 44 : 64,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            children: [
              done
                  ? dot
                      .animate(delay: delay)
                      .scaleXY(
                        begin: 0.4,
                        end: 1,
                        duration: 400.ms,
                        curve: Curves.easeOutBack,
                      )
                  : dot,
              if (!isLast)
                Expanded(
                  child: Stack(
                    children: [
                      Container(width: 2, color: AppColors.line),
                      if (lineDone)
                        Container(width: 2, color: AppColors.brand)
                            .animate(delay: delay + 200.ms)
                            .scaleY(
                              begin: 0,
                              end: 1,
                              alignment: Alignment.topCenter,
                              duration: 400.ms,
                              curve: AppMotion.curve,
                            ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: done ? AppColors.ink : AppColors.muted,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(fontSize: 12, color: AppColors.muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ItemRow extends StatelessWidget {
  const _ItemRow({required this.item});

  final OrderItem item;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          SizedBox(
            width: 48,
            height: 60,
            child: ArchFrame(
              bottomRadius: 8,
              child: ProductArtwork(product: item.product),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.product.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 2),
                Text(
                  '${item.quantity} × ${formatPrice(item.unitPriceCents)}',
                  textDirection: TextDirection.ltr,
                  style: const TextStyle(fontSize: 12, color: AppColors.muted),
                ),
              ],
            ),
          ),
          Text(
            formatPrice(item.totalCents),
            textDirection: TextDirection.ltr,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.child, this.padding = const EdgeInsets.all(16)});

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
    ),
    child: child,
  );
}
