import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_theme.dart';

// ============================================================
// قالب مشترك لشاشات الدخول والتسجيل.
// فوق: "باب السوق" — خلفية غامقة وأقواس بتطلع وحدة ورا التانية.
// تحت: ورقة بيضا بتنزلق لفوق وفيها الفورم.
// قاعدة مهمة: إذا كتبت نفس الكود مرتين ← اعمله Widget وحدة.
// ============================================================

enum AuthMode { signIn, signUp }

class AuthScaffold extends StatelessWidget {
  const AuthScaffold({
    super.key,
    required this.mode,
    required this.title,
    required this.subtitle,
    required this.child,
  });

  final AuthMode mode;
  final String title;
  final String subtitle;
  final Widget child;

  /// حركة الأقواس بتنلعب مرة وحدة بس (مش كل ما تبدّل دخول/تسجيل)
  static bool _heroPlayed = false;

  /// الخروج من شاشات الدخول: إذا إجينا من تبويب ← ارجع لمكانك، غير هيك ← الرئيسية
  static void leave(BuildContext context) {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final playHero = !_heroPlayed;
    _heroPlayed = true;

    // الحقول بالورقة البيضا لازم تكون رمادية فاتحة (أبيض على أبيض ما بيبيّن)
    final sheetTheme = theme.copyWith(
      inputDecorationTheme: theme.inputDecorationTheme.copyWith(
        fillColor: AppColors.ground,
      ),
    );

    return Scaffold(
      backgroundColor: AppColors.ink,
      // الخلفية: نص فوق غامق ونص تحت أبيض ← الورقة البيضا بتبيّن
      // إنها مكمّلة لآخر الشاشة حتى لو الفورم قصير
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [AppColors.ink, AppColors.ink, Colors.white, Colors.white],
            stops: [0, 0.5, 0.5, 1],
          ),
        ),
        child: SizedBox.expand(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SafeArea(
                  bottom: false,
                  child: _Hero(
                    title: title,
                    subtitle: subtitle,
                    animate: playHero,
                  ),
                ),
                Container(
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(32),
                        ),
                      ),
                      padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 420),
                          child: Theme(
                            data: sheetTheme,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _ModeToggle(mode: mode),
                                const SizedBox(height: 24),
                                child,
                              ],
                            ),
                          ),
                        ),
                      ),
                    )
                    // الورقة بتنزلق لفوق
                    .animate()
                    .slideY(
                      begin: playHero ? 0.25 : 0,
                      end: 0,
                      duration: 600.ms,
                      curve: AppMotion.curve,
                    )
                    .fadeIn(duration: 300.ms),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({
    required this.title,
    required this.subtitle,
    required this.animate,
  });

  final String title;
  final String subtitle;
  final bool animate;

  @override
  Widget build(BuildContext context) {
    // 3 أقواس بأطوال مختلفة — زي بوابات سوق قديم
    const arches = [
      (h: 96.0, color: AppColors.brand, icon: Icons.watch_outlined),
      (h: 136.0, color: AppColors.saffron, icon: Icons.shopping_bag_outlined),
      (h: 112.0, color: Color(0xFF2B4A46), icon: Icons.local_florist_outlined),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text(
                'سوق',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              IconButton(
                tooltip: 'إغلاق',
                onPressed: () => AuthScaffold.leave(context),
                style: IconButton.styleFrom(
                  backgroundColor: Colors.white.withValues(alpha: 0.08),
                  foregroundColor: Colors.white,
                ),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 26,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: const TextStyle(color: AppColors.inkSoft, fontSize: 14),
          ),
          const SizedBox(height: 22),
          SizedBox(
            height: 136,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < arches.length; i++) ...[
                  if (i > 0) const SizedBox(width: 10),
                  Expanded(
                    child: _arch(
                      arches[i].h,
                      arches[i].color,
                      arches[i].icon,
                      i,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _arch(double h, Color color, IconData icon, int i) {
    final arch = Container(
      height: h,
      decoration: BoxDecoration(
        color: color,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(200)),
      ),
      alignment: const Alignment(0, -0.2),
      child: Icon(
        icon,
        size: 30,
        color: color == AppColors.saffron ? AppColors.ink : Colors.white,
      ),
    );
    if (!animate) return arch;
    // الأقواس بتطلع من تحت وحدة ورا التانية، بنطّة خفيفة
    return arch
        .animate(delay: (150 + 120 * i).ms)
        .slideY(begin: 1, end: 0, duration: 700.ms, curve: Curves.easeOutBack)
        .fadeIn(duration: 300.ms);
  }
}

/// مفتاح "دخول | حساب جديد" — الكبسولة بتنزلق للجهة التانية
class _ModeToggle extends StatelessWidget {
  const _ModeToggle({required this.mode});

  final AuthMode mode;

  void _switch(BuildContext context, AuthMode to) {
    if (to == mode) return;
    // pushReplacement ← بدّل الصفحة بدون ما تكدّسها فوق بعض
    context.pushReplacement(to == AuthMode.signIn ? '/sign-in' : '/sign-up');
  }

  @override
  Widget build(BuildContext context) {
    final target = mode == AuthMode.signIn ? 0.0 : 1.0;
    return Container(
      height: 50,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.ground,
        borderRadius: BorderRadius.circular(16),
      ),
      // الصفحة الجديدة بتبلّش والكبسولة عند الطرف التاني، وبتنزلق لمكانها
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 1 - target, end: target),
        duration: AppMotion.medium,
        curve: AppMotion.curve,
        builder:
            (context, t, _) => LayoutBuilder(
              builder: (context, box) {
                final half = box.maxWidth / 2;
                return Stack(
                  children: [
                    PositionedDirectional(
                      start: t * half,
                      top: 0,
                      bottom: 0,
                      width: half,
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.ink.withValues(alpha: 0.08),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        _option(
                          context,
                          'تسجيل الدخول',
                          AuthMode.signIn,
                          1 - t,
                        ),
                        _option(context, 'حساب جديد', AuthMode.signUp, t),
                      ],
                    ),
                  ],
                );
              },
            ),
      ),
    );
  }

  Widget _option(BuildContext context, String label, AuthMode m, double on) {
    return Expanded(
      child: Semantics(
        button: true,
        selected: m == mode,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _switch(context, m),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Color.lerp(AppColors.muted, AppColors.ink, on),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
