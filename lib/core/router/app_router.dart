import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/account/presentation/account_screen.dart';
import '../../features/admin/presentation/admin_screen.dart';
import '../../features/admin/presentation/product_form_screen.dart';
import '../../features/auth/application/auth_providers.dart';
import '../../features/auth/presentation/sign_in_screen.dart';
import '../../features/auth/presentation/sign_up_screen.dart';
import '../../features/products/presentation/home_screen.dart';
import '../../features/products/presentation/product_details_screen.dart';
import '../../features/cart/presentation/cart_screen.dart';
import '../../features/orders/presentation/checkout_screen.dart';
import '../../features/orders/presentation/checkout_success_screen.dart';
import '../../features/orders/presentation/order_details_screen.dart';
import '../../features/orders/presentation/orders_screen.dart';
import '../widgets/app_shell.dart';

// ============================================================
// الـ Router = "البوّاب" تبع التطبيق.
// كل شاشة إلها عنوان (زي المواقع): / ، /sign-in ، /account
// وقبل ما يفتح أي شاشة، البوّاب بيسأل: "مسموحلك تدخل هون؟"
// ============================================================

/// الصفحات اللي بدها تسجيل دخول.
/// "طلباتي" و"حسابي" صاروا مفتوحين: بيعرضوا للزائر زر "سجّل دخول" جواتهم
/// (عشان السحب بين التبويبات ما ينقطع). والبيانات نفسها محمية بـ RLS أصلاً.
/// صفحة الدفع ونتيجته لازم يكون الزبون مسجّل.
const _protectedRoutes = ['/checkout', '/checkout/success', '/admin'];

/// صفحات الدخول والتسجيل
const _authRoutes = ['/sign-in', '/sign-up'];

final routerProvider = Provider<GoRouter>((ref) {
  final authRepo = ref.watch(authRepositoryProvider);

  // كل ما حدا يدخل أو يطلع، منخبّر البوّاب يعيد الفحص
  final refresh = _StreamListenable(authRepo.authStateChanges());
  ref.onDispose(refresh.dispose);

  return GoRouter(
    initialLocation: '/',
    refreshListenable: refresh,
    redirect: (context, state) {
      final loggedIn = authRepo.currentUser != null;
      final path = state.matchedLocation;

      // زائر بيحاول يدخل صفحة محمية ← على تسجيل الدخول
      if (!loggedIn && _protectedRoutes.any(path.startsWith)) return '/sign-in';

      // مسجل دخول وواقف على صفحة الدخول ← على الرئيسية
      if (loggedIn && _authRoutes.contains(path)) return '/';

      return null; // null = خليه يكمل عادي
    },
    routes: [
      // صفحات الدخول: برا الهيكل ← بتغطي الشاشة كلها بدون شريط تنقل
      // بتظهر بتلاشي ناعم (والتبديل بين دخول/تسجيل بيبيّن سلس)
      GoRoute(
        path: '/sign-in',
        pageBuilder: (_, state) => _fadePage(state, const SignInScreen()),
      ),
      GoRoute(
        path: '/sign-up',
        pageBuilder: (_, state) => _fadePage(state, const SignUpScreen()),
      ),

      // لوحة التحكم (الأدمن). الشاشة نفسها بتتأكد إنك أدمن،
      // والقاعدة (RLS) بتتأكد كمان — حماية على طبقتين.
      GoRoute(
        path: '/admin',
        pageBuilder:
            (_, state) =>
                CupertinoPage(key: state.pageKey, child: const AdminScreen()),
        routes: [
          // 'new' لازم يجي قبل ':id' — وإلا "new" بينقرا كأنه رقم منتج
          GoRoute(
            path: 'products/new',
            pageBuilder:
                (_, state) => CupertinoPage(
                  key: state.pageKey,
                  child: const ProductFormScreen(),
                ),
          ),
          GoRoute(
            path: 'products/:id',
            pageBuilder:
                (_, state) => CupertinoPage(
                  key: state.pageKey,
                  child: ProductFormScreen(
                    productId: int.tryParse(state.pathParameters['id'] ?? ''),
                  ),
                ),
          ),
        ],
      ),

      // الدفع: برا الهيكل (شاشة كاملة بدون شريط تنقل)
      GoRoute(
        path: '/checkout',
        pageBuilder:
            (_, state) => CupertinoPage(
              key: state.pageKey,
              child: const CheckoutScreen(),
            ),
        routes: [
          // Stripe بيرجّع الزبون هون: /checkout/success?order=12
          GoRoute(
            path: 'success',
            pageBuilder:
                (_, state) => _fadePage(
                  state,
                  CheckoutSuccessScreen(
                    orderId:
                        int.tryParse(
                          state.uri.queryParameters['order'] ?? '',
                        ) ??
                        -1,
                  ),
                ),
          ),
        ],
      ),

      // الهيكل مع شريط التنقل تحت — كل branch = تبويب
      // StatefulShellRoute (مش indexedStack) ← لأنه بدنا نبني الحاوية بإيدنا:
      // PageView بتنسحب بالإصبع زي تلجرام (شوف app_shell.dart)
      StatefulShellRoute(
        builder:
            (context, state, shell) => NavVisibility(
              hidden:
                  state.uri.path.startsWith('/product') ||
                  state.uri.path.startsWith('/orders/'),
              child: shell,
            ),
        navigatorContainerBuilder:
            (context, shell, children) =>
                AppShell(shell: shell, children: children),
        branches: [
          // تبويب 1: الرئيسية + صفحة المنتج (بنفس الفرع عشان الـ Hero يطير بيناتهم)
          StatefulShellBranch(
            preload: true,
            routes: [
              GoRoute(path: '/', builder: (_, __) => const HomeScreen()),
              // صفحة المنتج: CupertinoPage = انتقال الآيفون:
              // الصفحة بتنزلق من الجنب، وفيك تسحبها من طرف الشاشة لترجع
              // (والصورة "بتطير" من البطاقة بالـ Hero).
              // :id = رقم المنتج من الرابط (/product/3)
              GoRoute(
                path: '/product/:id',
                pageBuilder:
                    (context, state) => CupertinoPage(
                      key: state.pageKey,
                      child: ProductDetailsScreen(
                        productId:
                            int.tryParse(state.pathParameters['id'] ?? '') ??
                            -1,
                      ),
                    ),
              ),
            ],
          ),
          // تبويب 2: السلة
          StatefulShellBranch(
            preload: true,
            routes: [
              GoRoute(path: '/cart', builder: (_, __) => const CartScreen()),
            ],
          ),
          // تبويب 3: طلباتي
          StatefulShellBranch(
            preload: true,
            routes: [
              GoRoute(
                path: '/orders',
                builder: (_, __) => const OrdersScreen(),
                routes: [
                  GoRoute(
                    path: ':id',
                    pageBuilder:
                        (context, state) => CupertinoPage(
                          key: state.pageKey,
                          child: OrderDetailsScreen(
                            orderId:
                                int.tryParse(
                                  state.pathParameters['id'] ?? '',
                                ) ??
                                -1,
                          ),
                        ),
                  ),
                ],
              ),
            ],
          ),
          // تبويب 4: حسابي
          StatefulShellBranch(
            preload: true,
            routes: [
              GoRoute(
                path: '/account',
                builder: (_, __) => const AccountScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
});

/// صفحة بتظهر بتلاشي (fade)
CustomTransitionPage<void> _fadePage(GoRouterState state, Widget child) =>
    CustomTransitionPage(
      key: state.pageKey,
      transitionDuration: const Duration(milliseconds: 300),
      child: child,
      transitionsBuilder:
          (_, animation, __, child) => FadeTransition(
            opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
            child: child,
          ),
    );

/// بيحوّل Stream (نهر أحداث) لـ Listenable (جرس) بيفهمه GoRouter
class _StreamListenable extends ChangeNotifier {
  _StreamListenable(Stream<dynamic> stream) {
    _sub = stream.listen((_) => notifyListeners());
  }

  late final StreamSubscription<dynamic> _sub;

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }
}
