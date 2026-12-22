import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// ============================================================
// Provider = "صندوق" بيحمل شي، وأي شاشة بتقدر تطلبه منه.
// بدل ما كل ملف يكتب Supabase.instance.client، بيطلبه من هون.
// الفايدة: بالاختبارات بنقدر نبدّله بنسخة وهمية بسطر واحد.
// ============================================================
final supabaseClientProvider = Provider<SupabaseClient>(
  (ref) => Supabase.instance.client,
);
