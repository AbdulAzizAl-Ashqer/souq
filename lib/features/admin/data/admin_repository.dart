import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../orders/data/orders_repository.dart';
import '../../orders/domain/order.dart';
import '../../products/domain/product.dart';

// ============================================================
// عمليات الأدمن. لاحظ: الكود هون "عادي" — نفس from().select() و update().
// الحماية الحقيقية مش هون، هي بسياسات RLS (is_admin()).
// لو زبون عادي نادى هالدوال، القاعدة بترجّع ولا إشي / بترفض.
// ============================================================
class AdminRepository {
  AdminRepository(this._client);

  final SupabaseClient _client;

  static const _bucket = 'product-images';

  Future<List<Product>> fetchAllProducts() async {
    final rows = await _client
        .from('products')
        .select(
          'id, name, description, price_cents, image_url, stock, category, is_active',
        )
        .order('created_at', ascending: false);
    return rows.map(Product.fromJson).toList();
  }

  Future<List<AdminOrder>> fetchAllOrders() async {
    final rows = await _client
        .from('orders')
        .select('${OrdersRepository.orderSelect}, profiles(full_name)')
        .order('created_at', ascending: false);
    return [
      for (final r in rows)
        AdminOrder(
          order: Order.fromJson(r),
          customerName:
              (r['profiles'] as Map<String, dynamic>?)?['full_name']
                  as String? ??
              'عميل',
        ),
    ];
  }

  /// الأدمن بيغيّر "الحالة" بس — القاعدة مانعة تعديل أي عمود تاني
  Future<void> setOrderStatus(int orderId, OrderStatus status) =>
      _client.from('orders').update({'status': status.name}).eq('id', orderId);

  Future<void> setProductActive(int productId, bool active) => _client
      .from('products')
      .update({'is_active': active})
      .eq('id', productId);

  /// إضافة (id = null) أو تعديل منتج
  Future<void> saveProduct({
    int? id,
    required String name,
    required String? description,
    required int priceCents,
    required int stock,
    required ProductCategory category,
    required bool isActive,
    required String? imageUrl,
  }) async {
    final data = {
      'name': name,
      'description': description,
      'price_cents': priceCents,
      'stock': stock,
      'category': category.name,
      'is_active': isActive,
      'image_url': imageUrl,
    };
    if (id == null) {
      await _client.from('products').insert(data);
    } else {
      await _client.from('products').update(data).eq('id', id);
    }
  }

  /// ارفع صورة لرف الصور (Storage) ورجّع رابطها العام
  Future<String> uploadImage(Uint8List bytes, String mimeType) async {
    final ext = switch (mimeType) {
      'image/png' => 'png',
      'image/webp' => 'webp',
      _ => 'jpg',
    };
    // اسم فريد: الوقت بالميكروثانية ← ما في صورتين بنفس الاسم
    final path = 'products/${DateTime.now().microsecondsSinceEpoch}.$ext';
    await _client.storage
        .from(_bucket)
        .uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(
            contentType: mimeType,
            cacheControl: '31536000',
          ),
        );
    return _client.storage.from(_bucket).getPublicUrl(path);
  }
}

/// طلب + اسم صاحبه (للأدمن)
class AdminOrder {
  const AdminOrder({required this.order, required this.customerName});

  final Order order;
  final String customerName;
}
