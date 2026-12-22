// ============================================================
// فحص المدخلات قبل ما نبعتها للسيرفر.
// ليش؟ نوفّر طلب على الفاضي، ونعطي المستخدم رسالة فورية.
// بس هاد للراحة مش للحماية — السيرفر لازم يفحص كمان،
// لأن أي حدا بيقدر يتجاوز التطبيق ويبعت طلب مباشرة.
// ============================================================
class Validators {
  Validators._();

  static String? name(String? value) {
    if (value == null || value.trim().length < 2) {
      return 'أدخل اسمك (حرفان على الأقل)';
    }
    return null; // null = ما في خطأ
  }

  static String? email(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'أدخل بريدك الإلكتروني';
    final ok = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v);
    return ok ? null : 'البريد الإلكتروني غير صحيح';
  }

  static String? password(String? value) {
    if (value == null || value.length < 8) {
      return 'يجب ألا تقل كلمة المرور عن 8 أحرف';
    }
    return null;
  }
}
