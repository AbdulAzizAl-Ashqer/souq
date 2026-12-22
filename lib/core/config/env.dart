// ============================================================
// إعدادات البيئة (Environment)
// ============================================================
// المفاتيح صارت برا الكود، بملف env.json اللي ما بينرفع على GitHub
// (موجود بـ .gitignore). منمررها للتطبيق وقت التشغيل:
// flutter run --dart-define-from-file=env.json
// وملف env.example.json بيوضّح لأي حدا بياخد المشروع شو لازم يعبّي.
// ============================================================

class Env {
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabasePublishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
  );

  /// بيوقف التطبيق برسالة واضحة إذا نسينا نمرر env.json
  static void validate() {
    if (supabaseUrl.isEmpty || supabasePublishableKey.isEmpty) {
      throw StateError(
        'Missing environment. Run with: --dart-define-from-file=env.json',
      );
    }
  }
}
