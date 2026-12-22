import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/profile.dart';

// ============================================================
// Repository = "الموظف" الوحيد اللي بيحكي مع السيرفر بخصوص الحسابات.
// الشاشات ما بتعرف شي عن Supabase — بتقول بس: "سجّلي دخول".
// لو بكرا بدلنا Supabase بـ Firebase، بنغيّر هاد الملف بس.
// ============================================================
class AuthRepository {
  AuthRepository(this._client);

  final SupabaseClient _client;

  /// "نهر" من الأحداث: كل ما حدا يدخل أو يطلع، بيوصلنا خبر.
  Stream<AuthState> authStateChanges() => _client.auth.onAuthStateChange;

  User? get currentUser => _client.auth.currentUser;

  /// إنشاء حساب.
  /// ورا الكواليس:
  /// 1. التطبيق بيبعت الإيميل وكلمة السر للسيرفر (مشفّرين بـ HTTPS)
  /// 2. السيرفر بيخزّن كلمة السر "مخلوطة" (hash) — حتى إحنا ما منعرفها
  /// 3. الـ Trigger اللي عملناه بيعمل سطر بـ profiles أوتوماتيك
  /// 4. إذا تأكيد الإيميل مسكّر: بيرجعلنا "جلسة" (session) فوراً
  /// إذا مفتوح: session = null لحد ما يضغط الرابط بإيميله
  Future<AuthResponse> signUp({
    required String fullName,
    required String email,
    required String password,
  }) {
    return _client.auth.signUp(
      email: email,
      password: password,
      // data = معلومات إضافية، الـ Trigger بيقرا full_name منها
      data: {'full_name': fullName},
    );
  }

  /// تسجيل الدخول.
  /// السيرفر بيرجّع "توكن" (JWT) = بطاقة دخول مختومة فيها رقمك.
  /// المكتبة بتحفظه بالجهاز، وبتبعته مع كل طلب جاي أوتوماتيك.
  /// هيك السيرفر بيعرف مين إنت — وهيك auth.uid() بالـ RLS بيشتغل.
  Future<void> signIn({required String email, required String password}) {
    return _client.auth.signInWithPassword(email: email, password: password);
  }

  /// تسجيل الخروج: بيمسح التوكن من الجهاز.
  Future<void> signOut() => _client.auth.signOut();

  /// جيب بروفايلي. لاحظ: ما في شي بالكود بيمنعني أطلب بروفايل غيري...
  /// الحماية بالسيرفر (RLS): لو طلبت غيري، بيرجعلي null.
  Future<Profile?> fetchProfile(String userId) async {
    final data =
        await _client
            .from('profiles')
            .select('id, full_name, role')
            .eq('id', userId)
            .maybeSingle(); // سطر واحد أو null
    return data == null ? null : Profile.fromJson(data);
  }
}
