import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/cart/application/cart_controller.dart';

import '../theme/app_theme.dart';

// ============================================================
// "الهيكل" اللي حوالين الشاشات الرئيسية — تنقّل زي تلجرام:
// • اسحب الشاشة يمين/شمال ← بتنتقل للتبويب الجنبه
// • الكبسولة الزعفرانية بالشريط "بتمشي" مع إصبعك وأنت عم تسحب
// • وكمان فيك تسحب الكبسولة نفسها على الشريط، والشاشات بتلحقها
// كل تبويب إله "فرع" خاص فيه ← بيتذكّر وين كنت (السكرول، البحث...).
// ============================================================

/// بيخبّر الهيكل إذا لازم يخبّي الشريط (بصفحة المنتج)
class NavVisibility extends InheritedWidget {
  const NavVisibility({super.key, required this.hidden, required super.child});

  final bool hidden;

  static bool hiddenOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<NavVisibility>()?.hidden ??
      false;

  @override
  bool updateShouldNotify(NavVisibility old) => old.hidden != hidden;
}

class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.shell, required this.children});

  /// navigationShell = اللي بيعرف أي تبويب مفتوح وبينقلنا بينهم
  final StatefulNavigationShell shell;

  /// شاشة كل تبويب (كل وحدة Navigator خاص فيها)
  final List<Widget> children;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  static const _tabs = [
    (icon: Icons.home_outlined, active: Icons.home_rounded, label: 'الرئيسية'),
    (
      icon: Icons.shopping_bag_outlined,
      active: Icons.shopping_bag_rounded,
      label: 'السلة',
    ),
    (
      icon: Icons.receipt_long_outlined,
      active: Icons.receipt_long_rounded,
      label: 'طلباتي',
    ),
    (
      icon: Icons.person_outline_rounded,
      active: Icons.person_rounded,
      label: 'حسابي',
    ),
  ];

  // PageController = "الريموت" تبع الشاشات اللي بتنسحب
  late final PageController _pages = PageController(
    initialPage: widget.shell.currentIndex,
  );

  /// true ← إحنا اللي عم نحرّك الصفحات (مش إصبع المستخدم)
  bool _programmatic = false;

  /// true ← المستخدم ماسك الكبسولة وعم يسحبها على الشريط
  bool _barDragging = false;

  int get _current => widget.shell.currentIndex;

  @override
  void didUpdateWidget(AppShell old) {
    super.didUpdateWidget(old);
    // التبويب تغيّر من برا (كبسة على الشريط، أو زر السلة بالرئيسية)
    // ← حرّك الصفحات لعنده
    final shown = _pages.hasClients ? _pages.page?.round() : null;
    if (shown != null && shown != _current && !_programmatic && !_barDragging) {
      _animateTo(_current);
    }
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Future<void> _animateTo(int i) async {
    if (!_pages.hasClients) return;
    _programmatic = true;
    await _pages.animateToPage(
      i,
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
    );
    _programmatic = false;
  }

  /// خبّر الـ Router إنه التبويب تغيّر (عشان الرابط والتاريخ)
  void _select(int i) {
    if (i == _current) return;
    HapticFeedback.selectionClick(); // رجّة خفيفة بالموبايل
    widget.shell.goBranch(i);
  }

  void _onTap(int i) {
    if (i == _current) {
      // كبسة على نفس التبويب ← ارجع لأوله
      widget.shell.goBranch(i, initialLocation: true);
    } else {
      _select(i); // didUpdateWidget رح يحرّك الصفحات
    }
  }

  // ── سحب الكبسولة على الشريط ──────────────────────────────
  /// بيحوّل مكان الإصبع على الشريط ← رقم صفحة (ممكن يكون كسر: 1.4)
  double _pageAt(double dx, double width, TextDirection dir) {
    final slot = width / _tabs.length;
    // بالعربي (RTL) أول تبويب عاليمين ← منقلب المسافة
    final fromStart = dir == TextDirection.rtl ? width - dx : dx;
    return (fromStart / slot - 0.5).clamp(0.0, _tabs.length - 1.0);
  }

  void _dragBar(double dx, double width, TextDirection dir) {
    if (!_pages.hasClients) return;
    final page = _pageAt(dx, width, dir);
    // الشاشات بتلحق الكبسولة مباشرة
    _pages.jumpTo(page * _pages.position.viewportDimension);
  }

  void _endBarDrag() {
    final target = (_pages.page ?? _current.toDouble()).round();
    setState(() => _barDragging = false);
    _programmatic = true;
    _select(target);
    _animateTo(target);
  }

  @override
  Widget build(BuildContext context) {
    final hideNav = NavVisibility.hiddenOf(context);

    return Scaffold(
      // extendBody ← المحتوى بيكمّل ورا الشريط العائم (شكل أحلى)
      extendBody: true,
      body: PageView(
        controller: _pages,
        // بصفحة المنتج: ما في سحب بين التبويبات (السحب هناك = رجوع)
        physics:
            hideNav
                ? const NeverScrollableScrollPhysics()
                : const BouncingScrollPhysics(),
        onPageChanged: (i) {
          // بيتنادى لما السحب يقطع نص الشاشة
          if (!_programmatic && !_barDragging) _select(i);
        },
        children: [
          for (final child in widget.children) _KeepAlive(child: child),
        ],
      ),
      bottomNavigationBar: AnimatedSlide(
            // الشريط بينزل لتحت ويختفي لما تفتح منتج، وبيرجع لما تطلع
            offset: hideNav ? const Offset(0, 1.6) : Offset.zero,
            duration: AppMotion.medium,
            curve: AppMotion.curve,
            child: SafeArea(
              child: Center(
                heightFactor: 1,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: Container(
                    height: 68,
                    margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: AppColors.ink,
                      borderRadius: BorderRadius.circular(26),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.ink.withValues(alpha: 0.25),
                          blurRadius: 24,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: _buildBar(context),
                  ),
                ),
              ),
            ),
          )
          // أول ما يفتح التطبيق، الشريط بيطلع من تحت
          .animate()
          .slideY(begin: 1.5, end: 0, duration: 600.ms, curve: AppMotion.curve),
    );
  }

  Widget _buildBar(BuildContext context) {
    final dir = Directionality.of(context);
    return LayoutBuilder(
      builder: (context, box) {
        final width = box.maxWidth;
        final slot = width / _tabs.length;
        return GestureDetector(
          // سحب أفقي على الشريط ← بيحرّك الكبسولة والشاشات
          onHorizontalDragStart: (d) {
            setState(() => _barDragging = true);
            _dragBar(d.localPosition.dx, width, dir);
          },
          onHorizontalDragUpdate:
              (d) => _dragBar(d.localPosition.dx, width, dir),
          onHorizontalDragEnd: (_) => _endBarDrag(),
          onHorizontalDragCancel: _endBarDrag,
          // AnimatedBuilder ← بيعيد رسم الشريط مع كل حركة للصفحات
          child: AnimatedBuilder(
            animation: _pages,
            builder: (context, _) {
              final page =
                  _pages.hasClients && _pages.position.haveDimensions
                      ? _pages.page ?? _current.toDouble()
                      : _current.toDouble();
              return Consumer(
                builder: (context, ref, _) {
                  final cartCount = ref.watch(cartCountProvider);
                  return Stack(
                    children: [
                      // الكبسولة الزعفرانية — مكانها = رقم الصفحة × عرض الخانة
                      PositionedDirectional(
                        start: page * slot,
                        top: 0,
                        bottom: 0,
                        width: slot,
                        child: AnimatedScale(
                          // لما تمسكها بتكبر شوي (زي العدسة بتلجرام)
                          scale: _barDragging ? 1.08 : 1,
                          duration: AppMotion.fast,
                          curve: AppMotion.curve,
                          child: Container(
                            decoration: BoxDecoration(
                              color: AppColors.saffron,
                              borderRadius: BorderRadius.circular(20),
                            ),
                          ),
                        ),
                      ),
                      Row(
                        children: [
                          for (var i = 0; i < _tabs.length; i++)
                            Expanded(
                              child: _NavItem(
                                icon: _tabs[i].icon,
                                activeIcon: _tabs[i].active,
                                label: _tabs[i].label,
                                // 1 = الكبسولة فوقه تماماً، 0 = بعيدة
                                focus: (1 - (page - i).abs()).clamp(0.0, 1.0),
                                selected: i == _current,
                                badge: i == 1 ? cartCount : 0,
                                onTap: () => _onTap(i),
                              ),
                            ),
                        ],
                      ),
                    ],
                  );
                },
              );
            },
          ),
        );
      },
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.focus,
    required this.selected,
    required this.onTap,
    this.badge = 0,
  });

  /// عدد صغير فوق الأيقونة (عدد القطع بالسلة)
  final int badge;
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final double focus;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // اللون بيتدرّج حسب قديش الكبسولة قريبة ← تحوّل ناعم مش قفزة
    final color = Color.lerp(AppColors.inkSoft, AppColors.ink, focus)!;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Badge = الرقم الصغير فوق الأيقونة، وبيبيّن/بيختفي بحركة
            Badge(
              isLabelVisible: badge > 0,
              backgroundColor: AppColors.saffron,
              textColor: AppColors.ink,
              offset: const Offset(-6, -4),
              label: Text('$badge'),
              child: Transform.scale(
                scale: 1 + 0.1 * focus,
                child: Icon(
                  focus > 0.5 ? activeIcon : icon,
                  size: 22,
                  color: color,
                ),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: focus > 0.5 ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// بيخلي الشاشة "عايشة" حتى لو انسحبت برا العرض (ما تنمسح وترجع من الصفر)
class _KeepAlive extends StatefulWidget {
  const _KeepAlive({required this.child});

  final Widget child;

  @override
  State<_KeepAlive> createState() => _KeepAliveState();
}

class _KeepAliveState extends State<_KeepAlive>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
