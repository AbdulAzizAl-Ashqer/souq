import 'package:flutter/material.dart';

import '../../domain/product.dart';

// ============================================================
// "القوس" — الشكل اللي بيميّز متجرنا (زي أبواب الأسواق القديمة).
// فوق: نص دائرة كاملة. تحت: زوايا مدوّرة شوي.
// ============================================================
class ArchFrame extends StatelessWidget {
  const ArchFrame({
    super.key,
    required this.child,
    this.color,
    this.bottomRadius = 14,
  });

  final Widget child;
  final Color? color;
  final double bottomRadius;

  @override
  Widget build(BuildContext context) {
    // LayoutBuilder بيعطينا عرض المكان ← نص القطر = نص العرض
    return LayoutBuilder(
      builder: (context, box) {
        final top = Radius.circular(box.maxWidth / 2);
        final bottom = Radius.circular(bottomRadius);
        return ClipRRect(
          borderRadius: BorderRadius.only(
            topLeft: top,
            topRight: top,
            bottomLeft: bottom,
            bottomRight: bottom,
          ),
          child: ColoredBox(color: color ?? Colors.transparent, child: child),
        );
      },
    );
  }
}

/// لون وأيقونة لكل منتج — مؤقت لحد ما نرفع صور حقيقية بالمرحلة 3
class ProductArt {
  const ProductArt(this.tint, this.ink, this.icon);

  final Color tint; // لون الخلفية الفاتح
  final Color ink; // لون الأيقونة
  final IconData icon;

  // كل كلمة بالاسم ← لون وأيقونة. الترتيب مهم: "سماعة بلوتوث" قبل "سماع"
  static const _byKeyword = <String, ProductArt>{
    'ساعة': ProductArt(
      Color(0xFFDCEBE6),
      Color(0xFF0F766E),
      Icons.watch_outlined,
    ),
    'بلوتوث': ProductArt(
      Color(0xFFE3E0F2),
      Color(0xFF4B3F8F),
      Icons.speaker_outlined,
    ),
    'سماع': ProductArt(
      Color(0xFFF5E6CC),
      Color(0xFF8A5A12),
      Icons.headphones_outlined,
    ),
    'شاحن': ProductArt(
      Color(0xFFF7E3C2),
      Color(0xFF9A5B00),
      Icons.bolt_rounded,
    ),
    'كيبورد': ProductArt(
      Color(0xFFE1E6F0),
      Color(0xFF34507A),
      Icons.keyboard_outlined,
    ),
    'ماوس': ProductArt(
      Color(0xFFDDE9EE),
      Color(0xFF2D6170),
      Icons.mouse_outlined,
    ),
    'حقيبة': ProductArt(
      Color(0xFFE1E6F0),
      Color(0xFF34507A),
      Icons.backpack_outlined,
    ),
    'نظارة': ProductArt(
      Color(0xFFF2E0D5),
      Color(0xFF8C4A2B),
      Icons.wb_sunny_outlined,
    ),
    'محفظة': ProductArt(
      Color(0xFFEADFD6),
      Color(0xFF6E4426),
      Icons.account_balance_wallet_outlined,
    ),
    'قبعة': ProductArt(
      Color(0xFFE4ECDD),
      Color(0xFF4D6B32),
      Icons.checkroom_outlined,
    ),
    'كوب': ProductArt(
      Color(0xFFEADFD6),
      Color(0xFF7A4B2A),
      Icons.coffee_outlined,
    ),
    'شمعة': ProductArt(
      Color(0xFFF6E7CF),
      Color(0xFFA0521A),
      Icons.local_fire_department_outlined,
    ),
    'نبتة': ProductArt(
      Color(0xFFDCEBDD),
      Color(0xFF2F6B3A),
      Icons.local_florist_outlined,
    ),
    'إبريق': ProductArt(
      Color(0xFFE6E2D3),
      Color(0xFF6B5A2A),
      Icons.emoji_food_beverage_outlined,
    ),
    'دفتر': ProductArt(
      Color(0xFFE8E7E2),
      Color(0xFF6B6A63),
      Icons.menu_book_outlined,
    ),
    'أقلام': ProductArt(
      Color(0xFFF3E1E1),
      Color(0xFF9B3B3B),
      Icons.edit_outlined,
    ),
    'مخطط': ProductArt(
      Color(0xFFE2EAF0),
      Color(0xFF3B5F7A),
      Icons.event_note_outlined,
    ),
  };

  static ProductArt of(Product p) {
    for (final entry in _byKeyword.entries) {
      if (p.name.contains(entry.key)) return entry.value;
    }
    return const ProductArt(
      Color(0xFFDCEBE6),
      Color(0xFF0F766E),
      Icons.shopping_bag_outlined,
    );
  }
}

/// اسم وأيقونة كل قسم (للعرض بس — القاعدة بتعرف 'tech' مش 'إلكترونيات')
extension ProductCategoryUi on ProductCategory {
  String get label => switch (this) {
    ProductCategory.tech => 'إلكترونيات',
    ProductCategory.accessories => 'إكسسوارات',
    ProductCategory.home => 'المنزل',
    ProductCategory.stationery => 'قرطاسية',
  };

  IconData get icon => switch (this) {
    ProductCategory.tech => Icons.headphones_outlined,
    ProductCategory.accessories => Icons.watch_outlined,
    ProductCategory.home => Icons.chair_outlined,
    ProductCategory.stationery => Icons.edit_outlined,
  };
}

/// صورة المنتج — بنستخدمها بالبطاقة وبصفحة التفاصيل.
/// إذا في صورة حقيقية ← منعرضها بحركة ظهور ناعمة.
/// لحد ما توصل (أو إذا فشلت) ← اللون والأيقونة (ما في مربع فاضي أبداً).
class ProductArtwork extends StatelessWidget {
  const ProductArtwork({super.key, required this.product});

  final Product product;

  @override
  Widget build(BuildContext context) {
    final art = ProductArt.of(product);
    final placeholder = LayoutBuilder(
      // حجم الأيقونة نسبة من المكان ← بتكبر مع الـ Hero بسلاسة
      builder:
          (context, box) => Center(
            child: Icon(
              art.icon,
              size: box.biggest.shortestSide * 0.42,
              color: art.ink,
            ),
          ),
    );

    final url = product.imageUrl;
    return ColoredBox(
      color: art.tint,
      child:
          url == null
              ? placeholder
              : Image.network(
                url,
                fit: BoxFit.cover,
                width: double.infinity,
                height: double.infinity,
                // بالويب: إذا السيرفر ما سمح للـ canvas، بنعرضها كـ <img> عادية
                webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
                // الصورة بتظهر تدريجياً فوق الأيقونة
                frameBuilder: (context, child, frame, wasSync) {
                  if (wasSync) return child; // كانت محفوظة ← بلا حركة
                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      placeholder,
                      AnimatedOpacity(
                        opacity: frame == null ? 0 : 1,
                        duration: const Duration(milliseconds: 400),
                        curve: Curves.easeOut,
                        child: child,
                      ),
                    ],
                  );
                },
                errorBuilder: (_, __, ___) => placeholder,
              ),
    );
  }
}
