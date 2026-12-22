import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/money.dart';
import '../../cart/application/cart_controller.dart';
import '../application/products_providers.dart';
import '../domain/product.dart';
import 'widgets/product_art.dart';
import 'widgets/product_card.dart';

// ============================================================
// صفحة تفاصيل المنتج.
// الأنيميشن هون:
// • Hero: صورة البطاقة "بتطير" وبتكبر لتعبّي كل المساحة فوق،
// وزوايا القوس بتتحوّل لمستطيل وهي طايرة (والعكس لما ترجع)
// • تفاصيل المنتج بتطلع من تحت وحدة ورا التانية
// • الكمية: الرقم بينزلق لفوق/لتحت لما تغيّره
// • المجموع: الرقم "بيعدّ" لحد ما يوصل للسعر الجديد
// • زر السلة: بيتحوّل لعلامة لما تضغطه
// ============================================================
class ProductDetailsScreen extends ConsumerWidget {
  const ProductDetailsScreen({super.key, required this.productId});

  final int productId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final products = ref.watch(productsProvider);

    return products.when(
      loading:
          () =>
              const Scaffold(body: Center(child: CircularProgressIndicator())),
      error:
          (_, __) =>
              const Scaffold(body: Center(child: Text('تعذّر تحميل المنتج'))),
      data: (items) {
        final product = items.where((p) => p.id == productId).firstOrNull;
        if (product == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const Center(child: Text('المنتج غير موجود')),
          );
        }
        return _DetailsView(product: product);
      },
    );
  }
}

class _DetailsView extends ConsumerStatefulWidget {
  const _DetailsView({required this.product});

  final Product product;

  @override
  ConsumerState<_DetailsView> createState() => _DetailsViewState();
}

class _DetailsViewState extends ConsumerState<_DetailsView> {
  int _qty = 1;
  int _lastQty = 1; // عشان نعرف الرقم طالع ولا نازل
  bool _added = false;

  Product get p => widget.product;

  void _changeQty(int delta) {
    final next = (_qty + delta).clamp(1, p.stock);
    if (next == _qty) return;
    setState(() {
      _lastQty = _qty;
      _qty = next;
    });
  }

  Future<void> _addToCart() async {
    ref.read(cartProvider.notifier).add(p, qty: _qty);
    setState(() => _added = true);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('تمت إضافة ${p.name} إلى السلة'),
        action: SnackBarAction(
          label: 'عرض السلة',
          onPressed: () => context.go('/cart'),
        ),
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 1600));
    if (mounted) setState(() => _added = false);
  }

  @override
  Widget build(BuildContext context) {
    final art = ProductArt.of(p);

    return Scaffold(
      backgroundColor: art.tint,
      body: Center(
        child: ConstrainedBox(
          // على شاشة الكمبيوتر ما بدنا الصفحة تتمدد لآخر العرض
          constraints: const BoxConstraints(maxWidth: 560),
          child: LayoutBuilder(
            builder: (context, box) {
              // الصورة بتاخد 52% من الطول، والورقة البيضا بتطلع فوقها شوي
              final imageH = box.maxHeight * 0.52;
              return Stack(
                children: [
                  // ---------- فوق: الصورة على كامل المساحة ----------
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: imageH + 28,
                    child: Hero(
                      tag: ProductCard.heroTag(p.id),
                      flightShuttleBuilder: _archToRectShuttle,
                      child: ProductArtwork(product: p),
                    ),
                  ),
                  PositionedDirectional(
                    top: 0,
                    start: 0,
                    child: SafeArea(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: _CircleButton(
                          tooltip: 'رجوع',
                          icon: Icons.arrow_back_rounded,
                          onPressed:
                              () =>
                                  context.canPop()
                                      ? context.pop()
                                      : context.go('/'),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: imageH,
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: _sheet(),
                  ),
                ],
              );
            },
          ),
        ),
      ),

      // ---------- الشريط تحت: المجموع + زر السلة ----------
      bottomNavigationBar: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: _BottomBar(
                product: p,
                qty: _qty,
                added: _added,
                onAdd: _addToCart,
              ),
            ),
          )
          .animate(delay: 250.ms)
          .slideY(begin: 1, end: 0, duration: 500.ms, curve: AppMotion.curve),
    );
  }

  // ---------- تحت: الورقة البيضا ----------
  Widget _sheet() {
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: const EdgeInsets.fromLTRB(22, 26, 22, 0),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        p.name,
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.3,
                        ),
                      ),
                    ),
                    Text(
                      formatPrice(p.priceCents),
                      textDirection: TextDirection.ltr,
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        color: AppColors.brand,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (p.description != null)
                  Text(
                    p.description!,
                    style: const TextStyle(
                      fontSize: 14,
                      height: 1.8,
                      color: Color(0xFF3F4F4C),
                    ),
                  ),
                const SizedBox(height: 14),
                _StockLine(stock: p.stock),
                const SizedBox(height: 14),
                if (p.inStock)
                  _QuantityRow(
                    qty: _qty,
                    goingUp: _qty > _lastQty,
                    onMinus: () => _changeQty(-1),
                    onPlus: () => _changeQty(1),
                  ),
              ]
              // كل سطر بيطلع بعد اللي قبله بـ 70ms
              .animate(interval: 70.ms, delay: 200.ms)
              .fadeIn(duration: 400.ms, curve: AppMotion.curve)
              .slideY(begin: 0.3, end: 0, curve: AppMotion.curve),
        ),
      ),
    );
  }

  /// وهي طايرة: زوايا القوس (فوق نص دائرة) بتصغر لحد ما تصير مستطيل.
  /// animation.value: 0 = شكل البطاقة (قوس) ، 1 = شكل صفحة التفاصيل (مستطيل)
  static Widget _archToRectShuttle(
    BuildContext flightContext,
    Animation<double> animation,
    HeroFlightDirection direction,
    BuildContext fromContext,
    BuildContext toContext,
  ) {
    final hero =
        (direction == HeroFlightDirection.push
                ? toContext.widget
                : fromContext.widget)
            as Hero;
    return AnimatedBuilder(
      animation: animation,
      builder:
          (context, child) => LayoutBuilder(
            builder: (context, box) {
              final t = Curves.easeInOut.transform(animation.value);
              final top = Radius.circular((box.maxWidth / 2) * (1 - t));
              final bottom = Radius.circular(14 * (1 - t));
              return ClipRRect(
                borderRadius: BorderRadius.only(
                  topLeft: top,
                  topRight: top,
                  bottomLeft: bottom,
                  bottomRight: bottom,
                ),
                child: child,
              );
            },
          ),
      child: hero.child,
    );
  }
}

class _StockLine extends StatelessWidget {
  const _StockLine({required this.stock});

  final int stock;

  @override
  Widget build(BuildContext context) {
    final inStock = stock > 0;
    final color = inStock ? AppColors.brand : const Color(0xFFA0331F);
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Text(
          inStock ? 'متوفر في المخزون ($stock)' : 'نفدت الكمية',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: color,
          ),
        ),
      ],
    );
  }
}

class _QuantityRow extends StatelessWidget {
  const _QuantityRow({
    required this.qty,
    required this.goingUp,
    required this.onMinus,
    required this.onPlus,
  });

  final int qty;
  final bool goingUp;
  final VoidCallback onMinus;
  final VoidCallback onPlus;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.only(top: 10),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: AppColors.line)),
      ),
      child: Row(
        children: [
          const Expanded(
            child: Text(
              'الكمية',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
            ),
          ),
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: AppColors.ground,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                _StepButton(
                  tooltip: 'تقليل الكمية',
                  icon: Icons.remove_rounded,
                  dark: false,
                  onPressed: onMinus,
                ),
                SizedBox(
                  width: 40,
                  child: ClipRect(
                    // الرقم الجديد بيدخل من تحت (لو زاد) أو من فوق (لو قلّ)
                    child: AnimatedSwitcher(
                      duration: AppMotion.fast,
                      transitionBuilder: (child, anim) {
                        final isNew = child.key == ValueKey(qty);
                        final from = (goingUp == isNew) ? 1.0 : -1.0;
                        return SlideTransition(
                          position: Tween(
                            begin: Offset(0, from),
                            end: Offset.zero,
                          ).animate(anim),
                          child: FadeTransition(opacity: anim, child: child),
                        );
                      },
                      child: Text(
                        '$qty',
                        key: ValueKey(qty),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
                _StepButton(
                  tooltip: 'زيادة الكمية',
                  icon: Icons.add_rounded,
                  dark: true,
                  onPressed: onPlus,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({
    required this.tooltip,
    required this.icon,
    required this.dark,
    required this.onPressed,
  });

  final String tooltip;
  final IconData icon;
  final bool dark;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        fixedSize: const Size(44, 44),
        backgroundColor: dark ? AppColors.ink : Colors.white,
        foregroundColor: dark ? Colors.white : AppColors.ink,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      icon: Icon(icon, size: 20),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({
    required this.product,
    required this.qty,
    required this.added,
    required this.onAdd,
  });

  final Product product;
  final int qty;
  final bool added;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final total = product.priceCents * qty;

    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(22, 14, 22, 22),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'المجموع',
                  style: TextStyle(fontSize: 12, color: AppColors.muted),
                ),
                // المجموع "بيعدّ" من الرقم القديم للجديد
                TweenAnimationBuilder<double>(
                  tween: Tween(end: total.toDouble()),
                  duration: AppMotion.medium,
                  curve: AppMotion.curve,
                  builder:
                      (_, value, __) => Text(
                        formatPrice(value.round()),
                        textDirection: TextDirection.ltr,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                ),
              ],
            ),
            const SizedBox(width: 16),
            Expanded(
              child: FilledButton(
                onPressed: product.inStock && !added ? onAdd : null,
                style: FilledButton.styleFrom(
                  disabledBackgroundColor:
                      added ? AppColors.ink : const Color(0xFFD3DCD9),
                  disabledForegroundColor:
                      added ? Colors.white : AppColors.muted,
                ),
                // النص بيتبدّل بحركة تكبير ناعمة
                child: AnimatedSwitcher(
                  duration: AppMotion.medium,
                  transitionBuilder:
                      (child, anim) => ScaleTransition(
                        scale: anim,
                        child: FadeTransition(opacity: anim, child: child),
                      ),
                  child:
                      !product.inStock
                          ? const Text('نفدت الكمية', key: ValueKey('out'))
                          : added
                          ? const Row(
                            key: ValueKey('added'),
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.check_rounded),
                              SizedBox(width: 8),
                              Text('تمت الإضافة'),
                            ],
                          )
                          : const Row(
                            key: ValueKey('add'),
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.shopping_bag_outlined),
                              SizedBox(width: 8),
                              Text('أضف إلى السلة'),
                            ],
                          ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CircleButton extends StatelessWidget {
  const _CircleButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        backgroundColor: Colors.white,
        foregroundColor: AppColors.ink,
        fixedSize: const Size(44, 44),
        // ظل خفيف ← الزر بيضل واضح حتى فوق صورة فاتحة
        elevation: 3,
        shadowColor: Colors.black26,
      ),
      icon: Icon(icon, size: 20),
    );
  }
}
