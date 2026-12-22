import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/money.dart';
import '../../auth/application/auth_providers.dart';
import '../application/products_providers.dart';
import '../domain/product.dart';
import 'widgets/product_art.dart';
import 'widgets/product_card.dart';

// ============================================================
// الصفحة الرئيسية — مفتوحة للكل (بتتفرج بدون حساب).
// الأنيميشن هون:
// • الترحيب والبحث والبانر بيدخلوا بالترتيب (fade + slide)
// • البطاقات بتوصل وحدة ورا التانية (stagger) — زي ما بيترتبوا عالرف
// ============================================================
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  String _query = '';

  /// القسم المختار. null = "الكل"
  ProductCategory? _category;

  String get _greeting {
    final h = DateTime.now().hour;
    if (h < 12) return 'صباح الخير';
    if (h < 18) return 'طاب يومك';
    return 'مساء الخير';
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    final products = ref.watch(productsProvider);

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () => ref.refresh(productsProvider.future),
          child: CustomScrollView(
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                sliver: SliverToBoxAdapter(
                  child: _Header(
                    greeting: _greeting,
                    loggedIn: user != null,
                    onQuery: (q) => setState(() => _query = q.trim()),
                  ),
                ),
              ),
              ...products.when(
                // هياكل البطاقات بدل الدائرة اللي بتلف ← الصفحة بتبيّن
                // جاهزة من أول لحظة، والمنتجات "بتتعبّى" مكانها
                loading: () => const [_SkeletonGrid()],
                error:
                    (_, __) => [
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: _ErrorView(
                          onRetry: () => ref.invalidate(productsProvider),
                        ),
                      ),
                    ],
                data: (items) => _productSlivers(context, items),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _productSlivers(BuildContext context, List<Product> all) {
    // الفلترة بتصير بالجهاز (المنتجات قليلة). لما يكتروا ← منفلتر بالسيرفر
    final items =
        all
            .where((p) => _category == null || p.category == _category)
            .where((p) => _query.isEmpty || p.name.contains(_query))
            .toList();
    final browsing = _query.isEmpty && _category == null;

    // "مختارات": أغلى المنتجات المتوفرة (لحد ما يصير عنا مبيعات حقيقية)
    final featured =
        all.where((p) => p.inStock).toList()
          ..sort((a, b) => b.priceCents.compareTo(a.priceCents));

    return [
      if (browsing && featured.isNotEmpty) ...[
        const _SectionTitle('مختارات'),
        SliverToBoxAdapter(
          child: _FeaturedCarousel(products: featured.take(5).toList()),
        ),
      ],
      SliverPadding(
        padding: const EdgeInsets.only(top: 22),
        sliver: SliverToBoxAdapter(
          child: _CategoryBar(
            selected: _category,
            onSelect: (c) => setState(() => _category = c),
          ),
        ),
      ),
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
        sliver: SliverToBoxAdapter(
          child: Row(
            children: [
              Text(
                _query.isNotEmpty
                    ? 'نتائج البحث'
                    : (_category?.label ?? 'كل المنتجات'),
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              // العدد بيتبدّل بحركة لما تغيّر القسم
              AnimatedSwitcher(
                duration: AppMotion.fast,
                child: Text(
                  '${items.length} منتج',
                  key: ValueKey(items.length),
                  style: const TextStyle(fontSize: 13, color: AppColors.muted),
                ),
              ),
            ],
          ),
        ),
      ),
      if (items.isEmpty)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(40),
            child: Text(
              _query.isEmpty
                  ? 'لا توجد منتجات في هذا القسم حالياً.'
                  : 'لا توجد نتائج لـ "$_query". جرّب كلمة أخرى.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.muted),
            ),
          ),
        )
      else
        SliverPadding(
          // 120 من تحت ← عشان آخر بطاقة ما تتخبى ورا شريط التنقل العائم
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 120),
          sliver: SliverGrid.builder(
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 240,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 0.74,
            ),
            itemCount: items.length,
            itemBuilder: (context, i) {
              final p = items[i];
              return ProductCard(
                    // key بالـ id ← لما تبحث، كل بطاقة بتضل "هي نفسها"
                    key: ValueKey(p.id),
                    product: p,
                    onTap: () => context.push('/product/${p.id}'),
                  )
                  // كل بطاقة بتتأخر 60ms عن اللي قبلها (أول 8 بس، الباقي ما بيستنى كتير)
                  // key بالقسم ← لما تغيّر القسم، البطاقات بترجع تدخل من جديد
                  .animate(
                    key: ValueKey('${_category?.name}-${p.id}'),
                    delay: (60 * (i % 8)).ms,
                  )
                  .fadeIn(duration: 450.ms, curve: AppMotion.curve)
                  .slideY(begin: 0.12, end: 0, curve: AppMotion.curve)
                  .scaleXY(begin: 0.96, end: 1, curve: AppMotion.curve);
            },
          ),
        ),
    ];
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.greeting,
    required this.loggedIn,
    required this.onQuery,
  });

  final String greeting;
  final bool loggedIn;
  final ValueChanged<String> onQuery;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        greeting,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.muted,
                        ),
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        'ماذا تبحث عنه اليوم؟',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.3,
                        ),
                      ),
                    ],
                  ),
                ),
                // الحساب صار بشريط التنقل ← هون منخلي زر السلة (زي التصميم)
                _RoundButton(
                  tooltip: 'السلة',
                  icon: Icons.shopping_bag_outlined,
                  onPressed: () => context.go('/cart'),
                ),
              ],
            ),
            const SizedBox(height: 18),
            TextField(
              onChanged: onQuery,
              textInputAction: TextInputAction.search,
              decoration: const InputDecoration(
                hintText: 'ابحث عن منتج',
                prefixIcon: Icon(Icons.search_rounded, color: AppColors.muted),
              ),
            ),
            const SizedBox(height: 18),
            const _ShippingBanner(),
          ]
          // الأجزاء بتدخل بالترتيب: الترحيب ← البحث ← البانر
          .animate(interval: 90.ms)
          .fadeIn(duration: 400.ms, curve: AppMotion.curve)
          .slideY(begin: 0.25, end: 0, curve: AppMotion.curve),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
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
        backgroundColor: AppColors.ink,
        foregroundColor: Colors.white,
        fixedSize: const Size(46, 46),
      ),
      icon: Icon(icon, size: 21),
    );
  }
}

/// بانر الشحن — فيه "قوس" زعفراني بيطلع من تحت لفوق
class _ShippingBanner extends StatelessWidget {
  const _ShippingBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 112,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.ink,
        borderRadius: BorderRadius.circular(22),
      ),
      padding: const EdgeInsetsDirectional.only(start: 22, end: 22),
      child: Row(
        children: [
          const Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'شحن مجاني',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 19,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'على كل طلب فوق \$50',
                  style: TextStyle(color: AppColors.inkSoft, fontSize: 13),
                ),
              ],
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: Transform.translate(
              offset: const Offset(0, 30),
              child: Container(
                    width: 92,
                    height: 120,
                    decoration: const BoxDecoration(
                      color: AppColors.saffron,
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(46),
                      ),
                    ),
                    alignment: const Alignment(0, -0.35),
                    child: const Icon(
                      Icons.local_shipping_outlined,
                      size: 38,
                      color: AppColors.ink,
                    ),
                  )
                  // القوس بيطلع من تحت بعد ما يبيّن البانر
                  .animate(delay: 450.ms)
                  .slideY(
                    begin: 0.6,
                    end: 0,
                    duration: 600.ms,
                    curve: Curves.easeOutBack,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.wifi_off_rounded, size: 56, color: AppColors.muted),
          const SizedBox(height: 12),
          const Text('تعذّر تحميل المنتجات'),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: onRetry,
            child: const Text('إعادة المحاولة'),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 12),
      sliver: SliverToBoxAdapter(
        child: Text(
          text,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}

/// شريط أفقي فيه بطاقات عريضة — بتسحبه يمين وشمال
class _FeaturedCarousel extends StatelessWidget {
  const _FeaturedCarousel({required this.products});

  final List<Product> products;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 150,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        // BouncingScrollPhysics ← "النطّة" تبعت الآيفون بآخر الشريط
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: products.length,
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder:
            (context, i) => _FeaturedCard(product: products[i])
                .animate(delay: (300 + 90 * i).ms)
                .fadeIn(duration: 450.ms, curve: AppMotion.curve)
                .slideX(begin: -0.15, end: 0, curve: AppMotion.curve),
      ),
    );
  }
}

class _FeaturedCard extends StatefulWidget {
  const _FeaturedCard({required this.product});

  final Product product;

  @override
  State<_FeaturedCard> createState() => _FeaturedCardState();
}

class _FeaturedCardState extends State<_FeaturedCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final p = widget.product;
    final art = ProductArt.of(p);
    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapCancel: () => setState(() => _pressed = false),
      onTapUp: (_) => setState(() => _pressed = false),
      onTap: () => context.push('/product/${p.id}'),
      child: AnimatedScale(
        scale: _pressed ? 0.96 : 1,
        duration: AppMotion.fast,
        curve: AppMotion.curve,
        child: Container(
          width: 270,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: art.tint,
            borderRadius: BorderRadius.circular(22),
          ),
          child: Row(
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(18, 18, 8, 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        p.category.label,
                        style: TextStyle(fontSize: 12, color: art.ink),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        p.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          height: 1.3,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        formatPrice(p.priceCents),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              // القوس طالع من تحت البطاقة، وفيه صورة المنتج
              Align(
                alignment: Alignment.bottomCenter,
                child: Container(
                  width: 104,
                  height: 132,
                  margin: const EdgeInsetsDirectional.only(end: 14),
                  child: ArchFrame(
                    bottomRadius: 0,
                    child: ProductArtwork(product: p),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// شريط الأقسام — الكبسولة المختارة غامقة، والباقي أبيض
class _CategoryBar extends StatelessWidget {
  const _CategoryBar({required this.selected, required this.onSelect});

  final ProductCategory? selected;
  final ValueChanged<ProductCategory?> onSelect;

  @override
  Widget build(BuildContext context) {
    final options = <ProductCategory?>[null, ...ProductCategory.values];
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: options.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final c = options[i];
          final isOn = c == selected;
          return Semantics(
            button: true,
            selected: isOn,
            child: InkWell(
              onTap: () => onSelect(c),
              borderRadius: BorderRadius.circular(22),
              // الكبسولة بتتلوّن بنعومة لما تختارها
              child: AnimatedContainer(
                duration: AppMotion.medium,
                curve: AppMotion.curve,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  color: isOn ? AppColors.ink : Colors.white,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      c?.icon ?? Icons.apps_rounded,
                      size: 18,
                      color: isOn ? AppColors.saffron : AppColors.muted,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      c?.label ?? 'الكل',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w500,
                        color: isOn ? Colors.white : AppColors.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// بطاقات "هيكل" رمادية بلمعة بتمشي عليها لحد ما توصل المنتجات
class _SkeletonGrid extends StatelessWidget {
  const _SkeletonGrid();

  @override
  Widget build(BuildContext context) {
    Widget bar(double widthFactor, double h) => FractionallySizedBox(
      widthFactor: widthFactor,
      alignment: AlignmentDirectional.centerStart,
      child: Container(
        height: h,
        decoration: BoxDecoration(
          color: AppColors.ground,
          borderRadius: BorderRadius.circular(6),
        ),
      ),
    );

    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 120),
      sliver: SliverGrid.builder(
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 240,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 0.74,
        ),
        itemCount: 6,
        itemBuilder:
            (context, i) => Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(AppTheme.radius),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Expanded(
                        child: ArchFrame(
                          color: AppColors.ground,
                          child: SizedBox.expand(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      bar(0.8, 12),
                      const SizedBox(height: 8),
                      bar(0.4, 12),
                      const SizedBox(height: 4),
                    ],
                  ),
                )
                .animate(onPlay: (c) => c.repeat())
                .shimmer(
                  delay: (80 * i).ms,
                  duration: 1200.ms,
                  color: Colors.white.withValues(alpha: 0.7),
                ),
      ),
    );
  }
}
