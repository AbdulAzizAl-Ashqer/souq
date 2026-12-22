import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

// ============================================================
// الثيم: كل الألوان والخطوط والأشكال بمكان واحد.
// هاد تطبيق للتصميم A ("أقواس السوق") اللي اخترته.
// بدك تغيّر لون التطبيق كله؟ بتغيّر سطر واحد هون.
// ============================================================

/// ألوان المتجر — كل لون إله وظيفة واحدة
class AppColors {
  AppColors._();

  static const ground = Color(0xFFF1F4F2); // خلفية الشاشات (رمادي مخضرّ فاتح)
  static const ink = Color(0xFF0E2A27); // النصوص والأشياء الغامقة
  static const brand = Color(0xFF0F766E); // الأزرار والأسعار
  static const saffron = Color(0xFFE9A23B); // للأشياء المهمة بس (زي عدد السلة)
  static const muted = Color(0xFF566663); // النصوص الثانوية
  static const line = Color(0xFFE5EBE9); // الخطوط الفاصلة
  static const inkSoft = Color(0xFFB9CCC8); // نص فاتح فوق الغامق
}

/// أوقات وحركات الأنيميشن — موحّدة عشان التطبيق كله "يتنفّس" بنفس الإيقاع
class AppMotion {
  AppMotion._();

  static const fast = Duration(milliseconds: 180);
  static const medium = Duration(milliseconds: 350);
  static const slow = Duration(milliseconds: 550);

  /// منحنى "بيبطّئ بالآخر" — بيخلي الحركة تحس إنها طبيعية مش آلية
  static const curve = Curves.easeOutCubic;
}

class AppTheme {
  AppTheme._();

  static const double radius = 18;

  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.brand,
      primary: AppColors.brand,
      surface: AppColors.ground,
      onSurface: AppColors.ink,
    );

    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.ground,
    );

    final outline = OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide.none,
    );

    return base.copyWith(
      // خط Readex Pro: عربي عصري ونظيف
      textTheme: GoogleFonts.readexProTextTheme(
        base.textTheme,
      ).apply(bodyColor: AppColors.ink, displayColor: AppColors.ink),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.ground,
        surfaceTintColor: Colors.transparent,
        foregroundColor: AppColors.ink,
        centerTitle: false,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        hintStyle: const TextStyle(color: AppColors.muted),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        border: outline,
        enabledBorder: outline,
        focusedBorder: outline.copyWith(
          borderSide: const BorderSide(color: AppColors.brand, width: 1.5),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(56),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radius),
          ),
          textStyle: GoogleFonts.readexPro(
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.ink,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }
}
