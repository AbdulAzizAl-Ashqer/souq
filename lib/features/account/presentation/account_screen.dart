import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/theme/app_theme.dart';
import '../../auth/application/auth_providers.dart';
import '../../auth/domain/profile.dart';

// ============================================================
// صفحة الحساب.
// زائر ← "باب السوق" مع زرّين: دخول / حساب جديد
// مسجّل ← بطاقة غامقة فيها اسمك بقوس زعفراني + اختصارات + معلوماتك
// المعلومات جاية من جدولين:
// الإيميل ← auth.users (من التوكن)
// الاسم والدور ← profiles (طلب لقاعدة البيانات، محمي بـ RLS)
// ============================================================
class AccountScreen extends ConsumerWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    if (user == null) return const _GuestView();

    final profile = ref.watch(profileProvider);
    return Scaffold(
      body: profile.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error:
            (_, __) => Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('تعذّر تحميل معلوماتك'),
                  const SizedBox(height: 12),
                  OutlinedButton(
                    onPressed: () => ref.invalidate(profileProvider),
                    child: const Text('إعادة المحاولة'),
                  ),
                ],
              ),
            ),
        data: (p) => _MemberView(user: user, profile: p),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// المسجّل
// ─────────────────────────────────────────────────────────────
class _MemberView extends ConsumerWidget {
  const _MemberView({required this.user, required this.profile});

  final User user;
  final Profile? profile;

  Future<void> _confirmSignOut(BuildContext context, WidgetRef ref) async {
    // نسأل قبل ما نطلّعه — كبسة غلط ما لازم تكلّفه إعادة تسجيل
    final ok = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('تسجيل الخروج؟'),
            content: const Text('يمكنك تسجيل الدخول مجدداً في أي وقت.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('إلغاء'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('تسجيل الخروج'),
              ),
            ],
          ),
    );
    if (ok == true) await ref.read(authRepositoryProvider).signOut();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name =
        (profile?.fullName?.trim().isNotEmpty ?? false)
            ? profile!.fullName!.trim()
            : 'مستخدم';
    final isAdmin = profile?.isAdmin ?? false;

    final sections = <Widget>[
      // مدخل لوحة التحكم — بيظهر للأدمن بس
      if (isAdmin) ...[const _AdminEntry(), const SizedBox(height: 12)],
      // اختصارات: كبستين وبتوصل لأهم مكانين
      Row(
        children: [
          Expanded(
            child: _QuickTile(
              icon: Icons.receipt_long_rounded,
              tint: const Color(0xFFDCEBE6),
              ink: AppColors.brand,
              title: 'طلباتي',
              subtitle: 'تتبّع طلباتك',
              onTap: () => context.go('/orders'),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _QuickTile(
              icon: Icons.shopping_bag_rounded,
              tint: const Color(0xFFF5E6CC),
              ink: const Color(0xFF8A5A12),
              title: 'السلة',
              subtitle: 'راجع مشترياتك',
              onTap: () => context.go('/cart'),
            ),
          ),
        ],
      ),
      const _GroupLabel('معلوماتي'),
      _Group(
        children: [
          _InfoRow(
            icon: Icons.person_outline_rounded,
            label: 'الاسم',
            value: name,
          ),
          _InfoRow(
            icon: Icons.alternate_email_rounded,
            label: 'البريد الإلكتروني',
            value: user.email ?? '',
            ltr: true,
          ),
          _InfoRow(
            icon:
                isAdmin
                    ? Icons.admin_panel_settings_outlined
                    : Icons.verified_user_outlined,
            label: 'نوع الحساب',
            value: isAdmin ? 'مسؤول' : 'عميل',
          ),
        ],
      ),
      const _GroupLabel('التطبيق'),
      _Group(
        children: [
          _ActionRow(
            icon: Icons.info_outline_rounded,
            label: 'عن سوق',
            onTap:
                () => showAboutDialog(
                  context: context,
                  applicationName: 'سوق',
                  applicationVersion: 'الإصدار 0.1',
                  children: const [
                    Text(
                      'متجر مبني بـ Flutter و Supabase و Stripe (وضع التجربة).',
                    ),
                  ],
                ),
          ),
          _ActionRow(
            icon: Icons.logout_rounded,
            label: 'تسجيل الخروج',
            danger: true,
            onTap: () => _confirmSignOut(context, ref),
          ),
        ],
      ),
    ];

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: _MemberHeader(
            name: name,
            email: user.email ?? '',
            isAdmin: isAdmin,
          ),
        ),
        SliverPadding(
          // 120 من تحت ← عشان ما يتخبّى شي ورا شريط التنقل
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 120),
          sliver: SliverToBoxAdapter(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  // الأقسام بتدخل بالترتيب
                  children: sections
                      .animate(interval: 70.ms, delay: 250.ms)
                      .fadeIn(duration: 400.ms, curve: AppMotion.curve)
                      .slideY(begin: 0.15, end: 0, curve: AppMotion.curve),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _MemberHeader extends StatelessWidget {
  const _MemberHeader({
    required this.name,
    required this.email,
    required this.isAdmin,
  });

  final String name;
  final String email;
  final bool isAdmin;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.ink,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(32)),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'حسابي',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 22),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  // القوس الزعفراني فيه أول حرف من اسمك
                  Container(
                        width: 76,
                        height: 92,
                        decoration: const BoxDecoration(
                          color: AppColors.saffron,
                          borderRadius: BorderRadius.vertical(
                            top: Radius.circular(38),
                            bottom: Radius.circular(14),
                          ),
                        ),
                        alignment: const Alignment(0, 0.15),
                        child: Text(
                          name.characters.first,
                          style: const TextStyle(
                            color: AppColors.ink,
                            fontSize: 32,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      )
                      // القوس بيطلع بنطّة
                      .animate()
                      .slideY(
                        begin: 0.5,
                        end: 0,
                        duration: 650.ms,
                        curve: Curves.easeOutBack,
                      )
                      .fadeIn(duration: 300.ms),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                isAdmin ? 'مسؤول' : 'عميل',
                                style: const TextStyle(
                                  color: AppColors.saffron,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              email,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textDirection: TextDirection.ltr,
                              style: const TextStyle(
                                color: AppColors.inkSoft,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        )
                        .animate(delay: 120.ms)
                        .fadeIn(duration: 400.ms)
                        .slideX(begin: 0.1, end: 0, curve: AppMotion.curve),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickTile extends StatefulWidget {
  const _QuickTile({
    required this.icon,
    required this.tint,
    required this.ink,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color tint;
  final Color ink;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  State<_QuickTile> createState() => _QuickTileState();
}

class _QuickTileState extends State<_QuickTile> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: widget.title,
      child: GestureDetector(
        onTapDown: (_) => setState(() => _pressed = true),
        onTapCancel: () => setState(() => _pressed = false),
        onTapUp: (_) => setState(() => _pressed = false),
        onTap: widget.onTap,
        // بتنضغط لجوّا شوي لما تكبسها
        child: AnimatedScale(
          scale: _pressed ? 0.96 : 1,
          duration: AppMotion.fast,
          curve: AppMotion.curve,
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 44,
                  height: 52,
                  decoration: BoxDecoration(
                    color: widget.tint,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(22),
                      bottom: Radius.circular(10),
                    ),
                  ),
                  child: Icon(widget.icon, color: widget.ink, size: 22),
                ),
                const SizedBox(height: 14),
                Text(
                  widget.title,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  widget.subtitle,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppColors.muted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GroupLabel extends StatelessWidget {
  const _GroupLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(6, 26, 6, 10),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: AppColors.muted,
        ),
      ),
    );
  }
}

/// مجموعة صفوف بكرت أبيض واحد، بينهم خطوط رفيعة
class _Group extends StatelessWidget {
  const _Group({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Material(
        color: Colors.transparent,
        child: Column(
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0)
                const Divider(height: 1, indent: 60, color: AppColors.line),
              children[i],
            ],
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
    this.ltr = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool ltr;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      child: Row(
        children: [
          Icon(icon, size: 22, color: AppColors.brand),
          const SizedBox(width: 20),
          Text(label, style: const TextStyle(color: AppColors.muted)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textDirection: ltr ? TextDirection.ltr : null,
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.icon,
    required this.label,
    required this.onTap,
    this.danger = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final color = danger ? const Color(0xFFB3261E) : AppColors.ink;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        child: Row(
          children: [
            Icon(icon, size: 22, color: danger ? color : AppColors.brand),
            const SizedBox(width: 20),
            Expanded(
              child: Text(
                label,
                style: TextStyle(color: color, fontWeight: FontWeight.w500),
              ),
            ),
            if (!danger)
              const Icon(Icons.chevron_left_rounded, color: AppColors.inkSoft),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// الزائر
// ─────────────────────────────────────────────────────────────
class _GuestView extends StatelessWidget {
  const _GuestView();

  @override
  Widget build(BuildContext context) {
    const perks = [
      (
        icon: Icons.local_shipping_outlined,
        text: 'شحن مجاني على كل طلب فوق \$50',
      ),
      (icon: Icons.receipt_long_outlined, text: 'تتبّع طلبك خطوة بخطوة'),
      (icon: Icons.lock_outline_rounded, text: 'دفع آمن وحماية كاملة لبياناتك'),
    ];
    const arches = [
      (h: 104.0, color: AppColors.brand),
      (h: 150.0, color: AppColors.saffron),
      (h: 122.0, color: Color(0xFF2B4A46)),
    ];

    return Scaffold(
      backgroundColor: AppColors.ink,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 120),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 3 أقواس — نفس "باب السوق" بصفحة الدخول
                  SizedBox(
                    height: 150,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        for (var i = 0; i < arches.length; i++) ...[
                          if (i > 0) const SizedBox(width: 10),
                          Expanded(
                            child: Container(
                                  height: arches[i].h,
                                  decoration: BoxDecoration(
                                    color: arches[i].color,
                                    borderRadius: const BorderRadius.vertical(
                                      top: Radius.circular(200),
                                    ),
                                  ),
                                  child:
                                      i == 1
                                          ? const Icon(
                                            Icons.person_rounded,
                                            size: 40,
                                            color: AppColors.ink,
                                          )
                                          : null,
                                )
                                // الأقواس بتطلع وحدة ورا التانية
                                .animate(delay: (100 + 120 * i).ms)
                                .slideY(
                                  begin: 1,
                                  end: 0,
                                  duration: 700.ms,
                                  curve: Curves.easeOutBack,
                                )
                                .fadeIn(duration: 300.ms),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 28),
                  ...<Widget>[
                        const Text(
                          'مرحباً بك في سوق',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 26,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'سجّل دخولك عشان تطلب وتتتبّع طلباتك.',
                          style: TextStyle(
                            color: AppColors.inkSoft,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: 24),
                        for (final p in perks)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Row(
                              children: [
                                Container(
                                  width: 36,
                                  height: 36,
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.08),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    p.icon,
                                    size: 18,
                                    color: AppColors.saffron,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    p.text,
                                    style: const TextStyle(color: Colors.white),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        const SizedBox(height: 20),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.saffron,
                            foregroundColor: AppColors.ink,
                          ),
                          onPressed: () => context.push('/sign-in'),
                          child: const Text('تسجيل الدخول'),
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(56),
                            foregroundColor: Colors.white,
                            side: BorderSide(
                              color: Colors.white.withValues(alpha: 0.25),
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(
                                AppTheme.radius,
                              ),
                            ),
                          ),
                          onPressed: () => context.push('/sign-up'),
                          child: const Text('حساب جديد'),
                        ),
                      ]
                      // النص والمزايا والأزرار بيدخلوا بالترتيب
                      .animate(interval: 60.ms, delay: 400.ms)
                      .fadeIn(duration: 400.ms, curve: AppMotion.curve)
                      .slideY(begin: 0.2, end: 0, curve: AppMotion.curve),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// بطاقة "لوحة التحكم" للأدمن
class _AdminEntry extends StatelessWidget {
  const _AdminEntry();

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.ink,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/admin'),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 52,
                decoration: const BoxDecoration(
                  color: AppColors.saffron,
                  borderRadius: BorderRadius.vertical(
                    top: Radius.circular(22),
                    bottom: Radius.circular(8),
                  ),
                ),
                child: const Icon(
                  Icons.dashboard_customize_outlined,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(width: 14),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'لوحة التحكم',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'المنتجات والطلبات والمبيعات',
                      style: TextStyle(color: AppColors.inkSoft, fontSize: 12),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_left_rounded, color: AppColors.inkSoft),
            ],
          ),
        ),
      ),
    );
  }
}
