import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/empty_state.dart';
import '../../auth/application/auth_providers.dart';
import '../../products/presentation/widgets/product_art.dart';
import '../application/cart_controller.dart';

// ============================================================
// السلة.
// الأنيميشن هون:
// • الأسطر بتدخل وحدة ورا التانية
// • اسحب السطر لجنب ← بينحذف (Dismissible) مع زر "تراجع"
// • شريط الشحن المجاني بيتعبّى بنعومة كل ما تزيد
// • الأرقام بتعدّ لحد القيمة الجديدة
// ============================================================
class CartScreen extends ConsumerWidget {
  const CartScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lines = ref.watch(cartLinesProvider);
    final count = ref.watch(cartCountProvider);

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const Text('السلة', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(width: 8),
            if (count > 0)
              Text(
                '($count)',
                style: const TextStyle(
                  fontSize: 16,
                  color: AppColors.muted,
                  fontWeight: FontWeight.w400,
                ),
              ),
          ],
        ),
      ),
      body:
          lines.isEmpty
              ? EmptyState(
                icon: Icons.shopping_bag_outlined,
                title: 'سلتك فارغة',
                message: 'أضف منتجات من المتجر وستجدها هنا.',
                actionLabel: 'تصفّح المنتجات',
                onAction: () => context.go('/'),
              )
              : Stack(
                children: [
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 620),
                      child: ListView(
                        // 200 من تحت ← عشان ما يتخبّى شي ورا شريط الدفع والتنقل
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 200),
                        children: [
                          const _ShippingProgress(),
                          const SizedBox(height: 16),
                          for (final (i, line) in lines.indexed)
                            Padding(
                              key: ValueKey(line.product.id),
                              padding: const EdgeInsets.only(bottom: 12),
                              child: _CartLineTile(line: line)
                                  .animate(delay: (60 * i).ms)
                                  .fadeIn(
                                    duration: 350.ms,
                                    curve: AppMotion.curve,
                                  )
                                  .slideX(
                                    begin: 0.08,
                                    end: 0,
                                    curve: AppMotion.curve,
                                  ),
                            ),
                          const SizedBox(height: 4),
                          const _Summary(),
                        ],
                      ),
                    ),
                  ),
                  const Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: _CheckoutBar(),
                  ),
                ],
              ),
    );
  }
}

/// "أضف 12$ للحصول على شحن مجاني" + شريط بيتعبّى
class _ShippingProgress extends ConsumerWidget {
  const _ShippingProgress();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final subtotal = ref.watch(cartTotalsProvider).subtotal;
    final remaining = freeShippingThresholdCents - subtotal;
    final progress = (subtotal / freeShippingThresholdCents).clamp(0.0, 1.0);
    final done = remaining <= 0;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                done
                    ? Icons.check_circle_rounded
                    : Icons.local_shipping_outlined,
                size: 20,
                color: done ? AppColors.brand : AppColors.ink,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  done
                      ? 'طلبك مؤهل للشحن المجاني'
                      : 'أضف ${formatPrice(remaining)} للحصول على شحن مجاني',
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // الشريط بيتعبّى بنعومة لما تتغيّر القيمة
          TweenAnimationBuilder<double>(
            tween: Tween(end: progress),
            duration: AppMotion.slow,
            curve: AppMotion.curve,
            builder:
                (context, v, _) => ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: v,
                    minHeight: 6,
                    backgroundColor: AppColors.ground,
                    color: done ? AppColors.brand : AppColors.saffron,
                  ),
                ),
          ),
        ],
      ),
    );
  }
}

class _CartLineTile extends ConsumerWidget {
  const _CartLineTile({required this.line});

  final CartLine line;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = line.product;
    final cart = ref.read(cartProvider.notifier);

    void removeWithUndo() {
      final qty = line.qty;
      cart.remove(p.id);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('تمت إزالة ${p.name}'),
            action: SnackBarAction(
              label: 'تراجع',
              onPressed: () => cart.add(p, qty: qty),
            ),
          ),
        );
    }

    // Dismissible = اسحب السطر لجنب ← بينحذف
    return Dismissible(
      key: ValueKey('dismiss-${p.id}'),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => removeWithUndo(),
      background: Container(
        alignment: AlignmentDirectional.centerEnd,
        padding: const EdgeInsetsDirectional.only(end: 24),
        decoration: BoxDecoration(
          color: const Color(0xFFF6DEDA),
          borderRadius: BorderRadius.circular(22),
        ),
        child: const Icon(
          Icons.delete_outline_rounded,
          color: Color(0xFFA0331F),
        ),
      ),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Row(
          children: [
            GestureDetector(
              onTap: () => context.go('/product/${p.id}'),
              child: SizedBox(
                width: 78,
                height: 92,
                child: ArchFrame(child: ProductArtwork(product: p)),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          p.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'إزالة',
                        visualDensity: VisualDensity.compact,
                        onPressed: removeWithUndo,
                        icon: const Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: AppColors.muted,
                        ),
                      ),
                    ],
                  ),
                  Text(
                    formatPrice(p.priceCents),
                    textDirection: TextDirection.ltr,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.muted,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      _MiniStepper(
                        qty: line.qty,
                        canAdd: line.qty < p.stock,
                        onMinus:
                            line.qty == 1
                                ? removeWithUndo
                                : () => cart.setQty(p, line.qty - 1),
                        onPlus: () => cart.setQty(p, line.qty + 1),
                      ),
                      const Spacer(),
                      _CountingPrice(
                        cents: line.totalCents,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniStepper extends StatelessWidget {
  const _MiniStepper({
    required this.qty,
    required this.canAdd,
    required this.onMinus,
    required this.onPlus,
  });

  final int qty;
  final bool canAdd;
  final VoidCallback onMinus;
  final VoidCallback onPlus;

  @override
  Widget build(BuildContext context) {
    Widget btn(IconData icon, String tip, VoidCallback? onTap) => IconButton(
      tooltip: tip,
      onPressed: onTap,
      style: IconButton.styleFrom(
        fixedSize: const Size(34, 34),
        minimumSize: const Size(34, 34),
        backgroundColor: Colors.white,
        foregroundColor: AppColors.ink,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      icon: Icon(icon, size: 16),
    );

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppColors.ground,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          // الكمية 1 ← زر الناقص بيصير "حذف"
          btn(
            qty == 1 ? Icons.delete_outline_rounded : Icons.remove_rounded,
            qty == 1 ? 'إزالة' : 'تقليل الكمية',
            onMinus,
          ),
          SizedBox(
            width: 30,
            child: AnimatedSwitcher(
              duration: AppMotion.fast,
              transitionBuilder:
                  (child, a) => ScaleTransition(scale: a, child: child),
              child: Text(
                '$qty',
                key: ValueKey(qty),
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ),
          btn(Icons.add_rounded, 'زيادة الكمية', canAdd ? onPlus : null),
        ],
      ),
    );
  }
}

/// رقم السعر "بيعدّ" للقيمة الجديدة
class _CountingPrice extends StatelessWidget {
  const _CountingPrice({required this.cents, required this.style});

  final int cents;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: cents.toDouble()),
      duration: AppMotion.medium,
      curve: AppMotion.curve,
      builder:
          (_, v, __) => Text(
            formatPrice(v.round()),
            textDirection: TextDirection.ltr,
            style: style,
          ),
    );
  }
}

class _Summary extends ConsumerWidget {
  const _Summary();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(cartTotalsProvider);
    Widget row(String label, Widget value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Text(label, style: const TextStyle(color: AppColors.muted)),
          const Spacer(),
          value,
        ],
      ),
    );

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          row(
            'المجموع الفرعي',
            _CountingPrice(
              cents: t.subtotal,
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
          ),
          row(
            'الشحن',
            t.shipping == 0
                ? const Text(
                  'مجاني',
                  style: TextStyle(
                    color: AppColors.brand,
                    fontWeight: FontWeight.w600,
                  ),
                )
                : _CountingPrice(
                  cents: t.shipping,
                  style: const TextStyle(fontWeight: FontWeight.w500),
                ),
          ),
        ],
      ),
    );
  }
}

/// الشريط تحت: الإجمالي + زر إتمام الطلب (فوق شريط التنقل العائم)
class _CheckoutBar extends ConsumerWidget {
  const _CheckoutBar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final total = ref.watch(cartTotalsProvider).total;
    final loggedIn = ref.watch(currentUserProvider) != null;

    return SafeArea(
      top: false,
      child: Padding(
        // 92 من تحت ← فوق شريط التنقل العائم
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 92),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 588),
            child: Container(
              padding: const EdgeInsetsDirectional.fromSTEB(20, 12, 12, 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(22),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.ink.withValues(alpha: 0.10),
                    blurRadius: 24,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'الإجمالي',
                        style: TextStyle(fontSize: 12, color: AppColors.muted),
                      ),
                      _CountingPrice(
                        cents: total,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: FilledButton(
                      onPressed: () {
                        if (!loggedIn) {
                          // الطلب لازم يكون باسم حدا ← سجّل دخول أول
                          context.push('/sign-in');
                          return;
                        }
                        context.push('/checkout');
                      },
                      child: Text(
                        loggedIn ? 'إتمام الطلب' : 'سجّل الدخول للمتابعة',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
