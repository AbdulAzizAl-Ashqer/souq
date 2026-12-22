import 'package:supabase_flutter/supabase_flutter.dart';

import '../../cart/application/cart_controller.dart';
import '../domain/order.dart';

// ============================================================
// كل التعامل مع الطلبات بالسيرفر بمكان واحد.
//
// placeOrder   ← دالة place_order بالقاعدة (بتحسب الأسعار بنفسها)
// startPayment ← Edge Function "checkout" ← بترجّع رابط صفحة دفع Stripe
// confirm      ← بعد الرجوع من Stripe: "الدفع تم فعلاً؟"
// ============================================================
class OrdersRepository {
  OrdersRepository(this._client);

  final SupabaseClient _client;

  static const orderSelect =
      'id, status, total_cents, shipping_cents, created_at, paid_at, '
      'shipping_address, order_items(quantity, unit_price_cents, '
      'products(id, name, description, price_cents, image_url, stock, category))';

  /// طلباتي — RLS بيرجّع طلبات المستخدم الحالي بس
  Future<List<Order>> fetchMyOrders() async {
    final rows = await _client
        .from('orders')
        .select(orderSelect)
        .order('created_at', ascending: false);
    return rows.map(Order.fromJson).toList();
  }

  Future<Order?> fetchOrder(int id) async {
    final row =
        await _client
            .from('orders')
            .select(orderSelect)
            .eq('id', id)
            .maybeSingle();
    return row == null ? null : Order.fromJson(row);
  }

  /// بنبعت "شو بدي" بس (رقم المنتج + الكمية) — السعر بتحسبه القاعدة
  Future<int> placeOrder(List<CartLine> lines, ShippingAddress address) async {
    try {
      final id = await _client.rpc(
        'place_order',
        params: {
          'p_items': [
            for (final l in lines) {'product_id': l.product.id, 'qty': l.qty},
          ],
          'p_address': address.toJson(),
        },
      );
      return id as int;
    } on PostgrestException catch (e) {
      throw OrderException(_placeOrderMessage(e.message));
    }
  }

  /// بترجّع رابط صفحة الدفع عند Stripe
  Future<Uri> startPayment(int orderId) async {
    final data = await _invoke({
      'action': 'create',
      'order_id': orderId,
      'origin': _appBaseUrl(),
    });
    return Uri.parse(data['url'] as String);
  }

  /// رابط التطبيق بدون الـ # (مثلاً https://site.io/souq) عشان Stripe يرجعنا عليه
  static String _appBaseUrl() {
    final path = Uri.base.path
        .replaceFirst(RegExp(r'index\.html$'), '')
        .replaceFirst(RegExp(r'/+$'), '');
    return '${Uri.base.origin}$path';
  }

  /// بترجّع حالة الطلب بعد ما سألنا Stripe
  Future<OrderStatus> confirm(int orderId) async {
    final data = await _invoke({'action': 'confirm', 'order_id': orderId});
    return OrderStatus.fromKey(data['status'] as String?);
  }

  /// إلغاء طلب ما اندفع (السيرفر بيسكّر صفحة الدفع عند Stripe كمان)
  Future<OrderStatus> cancel(int orderId) async {
    final data = await _invoke({'action': 'cancel', 'order_id': orderId});
    return OrderStatus.fromKey(data['status'] as String?);
  }

  Future<Map<String, dynamic>> _invoke(Map<String, dynamic> body) async {
    try {
      final res = await _client.functions.invoke('checkout', body: body);
      return Map<String, dynamic>.from(res.data as Map);
    } on FunctionException catch (e) {
      final details = e.details;
      final code = details is Map ? details['error'] : null;
      throw OrderException(switch (code) {
        'stripe_not_configured' =>
          'الدفع غير مفعّل بعد: مفتاح Stripe غير مضاف على الخادم.',
        'already_paid' => 'تم دفع هذا الطلب مسبقاً.',
        'order_not_found' => 'الطلب غير موجود.',
        _ => 'تعذّر الاتصال بخدمة الدفع. حاول مرة أخرى.',
      });
    }
  }

  String _placeOrderMessage(String raw) {
    if (raw.startsWith('out_of_stock:')) {
      return 'الكمية المطلوبة من "${raw.substring(13)}" غير متوفرة. عدّل السلة.';
    }
    return switch (raw) {
      'empty_cart' => 'السلة فارغة.',
      'invalid_address' => 'أكمل بيانات التوصيل.',
      'product_unavailable' => 'أحد المنتجات لم يعد متاحاً. حدّث السلة.',
      'not_authenticated' => 'سجّل الدخول لإتمام الطلب.',
      _ => 'تعذّر إنشاء الطلب. حاول مرة أخرى.',
    };
  }
}

/// خطأ برسالة جاهزة للعرض
class OrderException implements Exception {
  const OrderException(this.message);
  final String message;

  @override
  String toString() => message;
}
