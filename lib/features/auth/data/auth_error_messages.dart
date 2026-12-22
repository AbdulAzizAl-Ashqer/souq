import 'package:supabase_flutter/supabase_flutter.dart';

// ============================================================
// السيرفر بيرجّع أخطاء بالإنجليزي وبأكواد تقنية.
// منترجمها لرسائل بيفهمها المستخدم.
// ============================================================
String authErrorMessage(Object error) {
  if (error is AuthException) {
    switch (error.code) {
      case 'invalid_credentials':
        return 'البريد الإلكتروني أو كلمة المرور غير صحيحة';
      case 'email_not_confirmed':
        return 'يرجى تأكيد بريدك الإلكتروني أولاً';
      case 'user_already_exists':
        return 'يوجد حساب مسجّل بهذا البريد الإلكتروني';
      case 'weak_password':
        return 'كلمة المرور ضعيفة، اختر كلمة أقوى';
      case 'email_address_invalid':
        return 'البريد الإلكتروني غير صحيح';
      case 'over_email_send_rate_limit':
      case 'over_request_rate_limit':
        return 'محاولات كثيرة متتالية، يرجى المحاولة بعد قليل';
    }
    return error.message;
  }
  return 'صار خطأ غير متوقع، تأكد من الإنترنت وإعادة المحاولة';
}
