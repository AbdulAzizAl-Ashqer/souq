import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'core/config/env.dart';

// ============================================================
// نقطة البداية: صارت قصيرة ونظيفة — كل شي تاني بمكانه.
// ============================================================
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // تأكد إن المفاتيح وصلت (من env.json)
  Env.validate();

  // اربط التطبيق بالسيرفر + رجّع جلسة المستخدم لو كان داخل من قبل
  await Supabase.initialize(
    url: Env.supabaseUrl,
    publishableKey: Env.supabasePublishableKey,
  );

  // ProviderScope = "المخزن" اللي بيعيش فيه كل الـ providers
  runApp(const ProviderScope(child: SouqApp()));
}
