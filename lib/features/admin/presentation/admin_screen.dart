import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/app_snackbar.dart';
import '../../auth/application/auth_providers.dart';
import '../../orders/application/orders_realtime.dart';
import '../../orders/domain/order.dart';
import '../../orders/presentation/widgets/order_widgets.dart';
import '../../products/application/products_providers.dart';
import '../../products/domain/product.dart';
import '../../products/presentation/widgets/product_art.dart';
import '../application/admin_providers.dart';
import '../data/admin_repository.dart';

// ============================================================
// لوحة التحكم — للأدمن بس.
// فوق: أرقام سريعة (المبيعات، الطلبات، بانتظار الشحن، مخزون منخفض)
// تحت: تبويبين — الطلبات (تأكيد الشحن) والمنتجات (إضافة/تعديل/إخفاء)
//
// الحماية مش بإخفاء الشاشة! حتى لو حدا فتح /admin بإيده،
// القاعدة (RLS) ما رح تعطيه ولا طلب لغير طلباته.
// ============================================================
class AdminScreen extends ConsumerWidget {
  const AdminScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider);
    return profile.when(
      loading:
          () =>
              const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (_, __) => const _NotAllowed(),
      data:
          (p) =>
              (p?.isAdmin ?? false) ? const _Dashboard() : const _NotAllowed(),
    );
  }
}

class _NotAllowed extends StatelessWidget {
  const _NotAllowed();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.lock_outline_rounded,
                size: 48,
                color: AppColors.muted,
              ),
              const SizedBox(height: 16),
              const Text(
                'هذه الصفحة للمسؤولين فقط',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 16),
              TextButton(
                onPressed: () => context.go('/'),
                child: const Text('العودة إلى المتجر'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

enum _Tab { orders, products }

class _Dashboard extends ConsumerStatefulWidget {
  const _Dashboard();

  @override
  ConsumerState<_Dashboard> createState() => _DashboardState();
}

class _DashboardState extends ConsumerState<_Dashboard> {
  _Tab _tab = _Tab.orders;

  @override
  Widget build(BuildContext context) {
    // طلب جديد انْدفع؟ بيظهر هون فوراً
    ref.watch(ordersRealtimeProvider);
    final orders = ref.watch(adminOrdersProvider);
    final products = ref.watch(adminProductsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'لوحة التحكم',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      floatingActionButton: AnimatedScale(
        scale: _tab == _Tab.products ? 1 : 0,
        duration: AppMotion.medium,
        curve: AppMotion.curve,
        child: FloatingActionButton.extended(
          onPressed: () => context.push('/admin/products/new'),
          backgroundColor: AppColors.ink,
          foregroundColor: Colors.white,
          icon: const Icon(Icons.add_rounded),
          label: const Text('منتج جديد'),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(adminOrdersProvider);
          ref.invalidate(adminProductsProvider);
          await ref.read(adminOrdersProvider.future);
        },
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                  sliver: SliverToBoxAdapter(
                    child: _Stats(
                      orders: orders.value,
                      products: products.value,
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
                  sliver: SliverToBoxAdapter(
                    child: _TabSwitch(
                      tab: _tab,
                      onChanged: (t) => setState(() => _tab = t),
                    ),
                  ),
                ),
                if (_tab == _Tab.orders)
                  _OrdersSliver(orders: orders)
                else
                  _ProductsSliver(products: products),
                const SliverToBoxAdapter(child: SizedBox(height: 110)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────── الأرقام ───────────────────────────

class _Stats extends StatelessWidget {
  const _Stats({required this.orders, required this.products});

  final List<AdminOrder>? orders;
  final List<Product>? products;

  @override
  Widget build(BuildContext context) {
    final paid = [
      for (final o in orders ?? const <AdminOrder>[])
        if (o.order.status == OrderStatus.paid ||
            o.order.status == OrderStatus.shipped)
          o.order,
    ];
    final revenue = paid.fold(0, (s, o) => s + o.totalCents);
    final toShip =
        (orders ?? const [])
            .where((o) => o.order.status == OrderStatus.paid)
            .length;
    final lowStock =
        (products ?? const <Product>[])
            .where((p) => p.isActive && p.stock <= 3)
            .length;

    final tiles = [
      _StatTile(
        label: 'المبيعات',
        value: formatPrice(revenue),
        icon: Icons.payments_outlined,
        dark: true,
      ),
      _StatTile(
        label: 'طلبات مدفوعة',
        value: '${paid.length}',
        icon: Icons.receipt_long_outlined,
      ),
      _StatTile(
        label: 'بانتظار الشحن',
        value: '$toShip',
        icon: Icons.local_shipping_outlined,
        accent: toShip > 0,
      ),
      _StatTile(
        label: 'مخزون منخفض',
        value: '$lowStock',
        icon: Icons.inventory_2_outlined,
      ),
    ];

    return LayoutBuilder(
      builder: (context, box) {
        final cols = box.maxWidth > 560 ? 4 : 2;
        const gap = 10.0;
        final w = (box.maxWidth - gap * (cols - 1)) / cols;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (var i = 0; i < tiles.length; i++)
              SizedBox(width: w, child: tiles[i])
                  .animate(delay: (60 * i).ms)
                  .fadeIn(duration: 350.ms)
                  .slideY(begin: 0.15, end: 0, curve: AppMotion.curve),
          ],
        );
      },
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.label,
    required this.value,
    required this.icon,
    this.dark = false,
    this.accent = false,
  });

  final String label;
  final String value;
  final IconData icon;
  final bool dark;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final fg = dark ? Colors.white : AppColors.ink;
    return Container(
      height: 104,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: dark ? AppColors.ink : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border:
            accent ? Border.all(color: AppColors.saffron, width: 1.5) : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    color: dark ? AppColors.inkSoft : AppColors.muted,
                  ),
                ),
              ),
              Icon(
                icon,
                size: 18,
                color:
                    accent
                        ? AppColors.saffron
                        : (dark ? AppColors.inkSoft : AppColors.muted),
              ),
            ],
          ),
          const Spacer(),
          // الرقم بيبدّل بحركة لما يتغيّر
          AnimatedSwitcher(
            duration: AppMotion.medium,
            transitionBuilder:
                (child, a) => FadeTransition(
                  opacity: a,
                  child: SlideTransition(
                    position: Tween(
                      begin: const Offset(0, 0.4),
                      end: Offset.zero,
                    ).animate(a),
                    child: child,
                  ),
                ),
            child: Text(
              value,
              key: ValueKey(value),
              textDirection: TextDirection.ltr,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: fg,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────── مبدّل التبويب ───────────────────────────

class _TabSwitch extends StatelessWidget {
  const _TabSwitch({required this.tab, required this.onChanged});

  final _Tab tab;
  final ValueChanged<_Tab> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 46,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
      ),
      child: LayoutBuilder(
        builder: (context, box) {
          final half = box.maxWidth / 2;
          return Stack(
            children: [
              AnimatedPositionedDirectional(
                duration: AppMotion.medium,
                curve: AppMotion.curve,
                start: tab == _Tab.orders ? 0 : half,
                top: 0,
                bottom: 0,
                width: half,
                child: Container(
                  decoration: BoxDecoration(
                    color: AppColors.ground,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              Row(
                children: [
                  _option('الطلبات', _Tab.orders),
                  _option('المنتجات', _Tab.products),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _option(String label, _Tab t) => Expanded(
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        if (t != tab) HapticFeedback.selectionClick();
        onChanged(t);
      },
      child: Center(
        // TweenAnimationBuilder ← اللون بيتدرّج بنعومة بين الحالتين
        child: TweenAnimationBuilder<Color?>(
          tween: ColorTween(end: t == tab ? AppColors.ink : AppColors.muted),
          duration: AppMotion.fast,
          builder:
              (_, color, __) => Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
        ),
      ),
    ),
  );
}

// ─────────────────────────── الطلبات ───────────────────────────

class _OrdersSliver extends ConsumerStatefulWidget {
  const _OrdersSliver({required this.orders});

  final AsyncValue<List<AdminOrder>> orders;

  @override
  ConsumerState<_OrdersSliver> createState() => _OrdersSliverState();
}

class _OrdersSliverState extends ConsumerState<_OrdersSliver> {
  OrderStatus? _filter = OrderStatus.paid;

  @override
  Widget build(BuildContext context) {
    return widget.orders.when(
      loading: () => const _SliverLoading(),
      error: (_, __) => const _SliverMessage('تعذّر تحميل الطلبات'),
      data: (all) {
        final list =
            _filter == null
                ? all
                : all.where((o) => o.order.status == _filter).toList();

        return SliverMainAxisGroup(
          slivers: [
            SliverToBoxAdapter(
              child: SizedBox(
                height: 40,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [
                    _chip('بانتظار الشحن', OrderStatus.paid, all),
                    _chip('تم الشحن', OrderStatus.shipped, all),
                    _chip('بانتظار الدفع', OrderStatus.pending, all),
                    _chip('الكل', null, all),
                  ],
                ),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 12)),
            if (list.isEmpty)
              const _SliverMessage('لا توجد طلبات هنا')
            else
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverList.separated(
                  itemCount: list.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder:
                      (context, i) => _AdminOrderCard(
                            key: ValueKey(list[i].order.id),
                            item: list[i],
                          )
                          .animate(delay: (40 * (i % 10)).ms)
                          .fadeIn(duration: 300.ms)
                          .slideY(begin: 0.1, end: 0, curve: AppMotion.curve),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _chip(String label, OrderStatus? s, List<AdminOrder> all) {
    final count =
        s == null ? all.length : all.where((o) => o.order.status == s).length;
    final selected = _filter == s;
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 8),
      child: ChoiceChip(
        label: Text('$label  $count'),
        selected: selected,
        onSelected: (_) => setState(() => _filter = s),
        showCheckmark: false,
        selectedColor: AppColors.ink,
        backgroundColor: Colors.white,
        side: BorderSide.none,
        shape: const StadiumBorder(),
        labelStyle: TextStyle(
          color: selected ? Colors.white : AppColors.ink,
          fontWeight: FontWeight.w600,
          fontSize: 13,
        ),
      ),
    );
  }
}

class _AdminOrderCard extends ConsumerStatefulWidget {
  const _AdminOrderCard({super.key, required this.item});

  final AdminOrder item;

  @override
  ConsumerState<_AdminOrderCard> createState() => _AdminOrderCardState();
}

class _AdminOrderCardState extends ConsumerState<_AdminOrderCard> {
  bool _busy = false;

  Future<void> _ship() async {
    setState(() => _busy = true);
    try {
      await ref
          .read(adminRepositoryProvider)
          .setOrderStatus(widget.item.order.id, OrderStatus.shipped);
      HapticFeedback.mediumImpact();
      ref.invalidate(adminOrdersProvider);
      if (mounted) {
        showAppSnackBar(
          context,
          'تم تحديث الطلب #${widget.item.order.id} إلى "تم الشحن"',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() => _busy = false);
        showAppSnackBar(context, 'تعذّر تحديث الطلب', isError: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final o = widget.item.order;
    final a = o.address;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                '#${o.id}',
                textDirection: TextDirection.ltr,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  widget.item.customerName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              OrderStatusPill(status: o.status),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            [
              formatOrderDateTime(o.createdAt),
              if (a != null) a.city,
            ].join('، '),
            style: const TextStyle(fontSize: 12, color: AppColors.muted),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                  o.items
                      .map((i) => '${i.product.name} × ${i.quantity}')
                      .join('، '),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, height: 1.6),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                formatPrice(o.totalCents),
                textDirection: TextDirection.ltr,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          if (o.status == OrderStatus.paid) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _busy ? null : _ship,
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(44),
                  backgroundColor: AppColors.ink,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon:
                    _busy
                        ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                        : const Icon(Icons.local_shipping_outlined, size: 18),
                label: const Text('تأكيد الشحن'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ─────────────────────────── المنتجات ───────────────────────────

class _ProductsSliver extends StatelessWidget {
  const _ProductsSliver({required this.products});

  final AsyncValue<List<Product>> products;

  @override
  Widget build(BuildContext context) {
    return products.when(
      loading: () => const _SliverLoading(),
      error: (_, __) => const _SliverMessage('تعذّر تحميل المنتجات'),
      data:
          (list) => SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: DecoratedSliver(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
              ),
              sliver: SliverList.separated(
                itemCount: list.length,
                separatorBuilder:
                    (_, __) => const Divider(
                      height: 1,
                      indent: 16,
                      endIndent: 16,
                      color: AppColors.line,
                    ),
                itemBuilder:
                    (context, i) => _AdminProductRow(
                          key: ValueKey(list[i].id),
                          product: list[i],
                        )
                        .animate(delay: (30 * (i % 12)).ms)
                        .fadeIn(duration: 300.ms),
              ),
            ),
          ),
    );
  }
}

class _AdminProductRow extends ConsumerStatefulWidget {
  const _AdminProductRow({super.key, required this.product});

  final Product product;

  @override
  ConsumerState<_AdminProductRow> createState() => _AdminProductRowState();
}

class _AdminProductRowState extends ConsumerState<_AdminProductRow> {
  late bool _active = widget.product.isActive;

  @override
  void didUpdateWidget(_AdminProductRow old) {
    super.didUpdateWidget(old);
    _active = widget.product.isActive;
  }

  Future<void> _toggle(bool v) async {
    setState(() => _active = v); // تحديث فوري (optimistic) — ومنرجع لو فشل
    try {
      await ref
          .read(adminRepositoryProvider)
          .setProductActive(widget.product.id, v);
      ref.invalidate(adminProductsProvider);
      ref.invalidate(productsProvider);
    } catch (_) {
      if (!mounted) return;
      setState(() => _active = !v);
      showAppSnackBar(context, 'تعذّر تحديث المنتج', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.product;
    final stockColor =
        p.stock == 0
            ? const Color(0xFF9B2C2C)
            : p.stock <= 3
            ? const Color(0xFF8A5A12)
            : AppColors.muted;

    return InkWell(
      onTap: () => context.push('/admin/products/${p.id}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: AnimatedOpacity(
          duration: AppMotion.medium,
          opacity: _active ? 1 : 0.5,
          child: Row(
            children: [
              SizedBox(
                width: 44,
                height: 54,
                child: ArchFrame(
                  bottomRadius: 8,
                  child: ProductArtwork(product: p),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Text(
                          formatPrice(p.priceCents),
                          textDirection: TextDirection.ltr,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.brand,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          p.stock == 0 ? 'نفدت الكمية' : 'المخزون: ${p.stock}',
                          style: TextStyle(fontSize: 12, color: stockColor),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Tooltip(
                message: _active ? 'معروض في المتجر' : 'مخفي من المتجر',
                child: Switch(
                  value: _active,
                  onChanged: _toggle,
                  activeTrackColor: AppColors.brand,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────── مساعدات ───────────────────────────

class _SliverLoading extends StatelessWidget {
  const _SliverLoading();

  @override
  Widget build(BuildContext context) => const SliverToBoxAdapter(
    child: Padding(
      padding: EdgeInsets.all(40),
      child: Center(child: CircularProgressIndicator()),
    ),
  );
}

class _SliverMessage extends StatelessWidget {
  const _SliverMessage(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => SliverToBoxAdapter(
    child: Padding(
      padding: const EdgeInsets.all(40),
      child: Center(
        child: Text(text, style: const TextStyle(color: AppColors.muted)),
      ),
    ),
  );
}
