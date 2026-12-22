import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../products/application/products_providers.dart';
import '../../products/domain/product.dart';

// ============================================================
// السلة.
// الحالة (state) = خريطة: رقم المنتج ← الكمية.  مثال: {3: 2, 7: 1}
// ليش بنخزّن الرقم بس مش المنتج كامل؟ لأنه السعر والمخزون ممكن يتغيّروا
// بالقاعدة ← دايماً منجيب أحدث نسخة من productsProvider.
//
// السلة بتنحفظ بالجهاز (SharedPreferences = localStorage بالمتصفح)
// ← لو سكّرت الصفحة ورجعت، بتلاقي سلتك زي ما هي.
// السلة ما بتنحفظ بالقاعدة لحد ما تطلب (الطلب = orders بالقاعدة).
// ============================================================

class CartController extends Notifier<Map<int, int>> {
  static const _storageKey = 'cart_v1';

  @override
  Map<int, int> build() {
    _load(); // بنبلّش فاضيين، وبس تخلص القراءة من الجهاز منعبّي
    return const {};
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw == null) return;
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    state = {for (final e in decoded.entries) int.parse(e.key): e.value as int};
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _storageKey,
      jsonEncode({for (final e in state.entries) '${e.key}': e.value}),
    );
  }

  /// زيد منتج للسلة (ما منتعدّى المخزون)
  void add(Product p, {int qty = 1}) {
    final current = state[p.id] ?? 0;
    final next = (current + qty).clamp(0, p.stock);
    if (next == current) return;
    // لازم نعمل خريطة جديدة (مش نعدّل القديمة) ← هيك Riverpod بيعرف إنه في تغيير
    state = {...state, p.id: next};
    _save();
  }

  void setQty(Product p, int qty) {
    if (qty <= 0) return remove(p.id);
    state = {...state, p.id: qty.clamp(1, p.stock)};
    _save();
  }

  void remove(int productId) {
    state = {...state}..remove(productId);
    _save();
  }

  void clear() {
    state = const {};
    _save();
  }
}

final cartProvider = NotifierProvider<CartController, Map<int, int>>(
  CartController.new,
);

/// سطر بالسلة = منتج + كمية
class CartLine {
  const CartLine(this.product, this.qty);

  final Product product;
  final int qty;

  int get totalCents => product.priceCents * qty;
}

/// أسطر السلة جاهزة للعرض (بندمج الأرقام مع المنتجات الحقيقية)
final cartLinesProvider = Provider<List<CartLine>>((ref) {
  final cart = ref.watch(cartProvider);
  final products = ref.watch(productsProvider).value ?? const [];
  final byId = {for (final p in products) p.id: p};
  return [
    for (final e in cart.entries)
      if (byId[e.key] != null) CartLine(byId[e.key]!, e.value),
  ];
});

/// عدد القطع (للشارة على أيقونة السلة)
final cartCountProvider = Provider<int>(
  (ref) => ref.watch(cartProvider).values.fold(0, (a, b) => a + b),
);

/// الشحن: مجاني فوق 50$، غير هيك 5$
const freeShippingThresholdCents = 5000;
const shippingFeeCents = 500;

final cartTotalsProvider = Provider<({int subtotal, int shipping, int total})>((
  ref,
) {
  final subtotal = ref
      .watch(cartLinesProvider)
      .fold(0, (sum, l) => sum + l.totalCents);
  final shipping =
      subtotal == 0 || subtotal >= freeShippingThresholdCents
          ? 0
          : shippingFeeCents;
  return (subtotal: subtotal, shipping: shipping, total: subtotal + shipping);
});
