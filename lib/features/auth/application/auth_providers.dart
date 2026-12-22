import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase/supabase_providers.dart';
import '../data/auth_repository.dart';
import '../domain/profile.dart';

// ============================================================
// "ذاكرة" التطبيق بخصوص المستخدم. الشاشات بتراقب (watch) هالـ providers،
// ولما يتغير شي، الشاشة بتتحدث لحالها. ما في داعي "نحدّث" بإيدنا.
// ============================================================

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepository(ref.watch(supabaseClientProvider)),
);

/// بيسمع لأحداث الدخول والخروج
final authStateChangesProvider = StreamProvider<AuthState>(
  (ref) => ref.watch(authRepositoryProvider).authStateChanges(),
);

/// المستخدم الحالي (أو null إذا زائر).
/// بيعيد حساب حاله كل ما يصير حدث دخول/خروج.
final currentUserProvider = Provider<User?>((ref) {
  ref.watch(authStateChangesProvider);
  return ref.watch(authRepositoryProvider).currentUser;
});

/// بروفايل المستخدم من جدول profiles
final profileProvider = FutureProvider<Profile?>((ref) async {
  final user = ref.watch(currentUserProvider);
  if (user == null) return null;
  return ref.watch(authRepositoryProvider).fetchProfile(user.id);
});
