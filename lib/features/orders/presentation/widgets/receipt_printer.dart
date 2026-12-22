import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';

// ============================================================
// طابعة الإيصال
// آلة غامقة، وبعد ما يتأكد الدفع بتطلع منها ورقة الإيصال "سطر سطر"
// (تتحرك، توقف، تتحرك...) زي طابعات الكاشير الحقيقية.
//
// 3 مراحل:
// processing ← الآلة بتشتغل (عم نتأكد من الدفع)، الورقة مخفية
// printing   ← الورقة بتطلع من الشق
// complete   ← خلصت الطباعة، وعلامة الصح بتظهر
// ============================================================

enum ReceiptStage { processing, printing, complete }

class ReceiptPrinter extends StatefulWidget {
  const ReceiptPrinter({
    super.key,
    required this.stage,
    required this.paper,
    this.screen,
    this.onPrinted,
  });

  final ReceiptStage stage;

  /// محتوى الورقة (الإيصال نفسه)
  final Widget paper;

  /// اللي بيظهر على شاشة الآلة (مثلاً المبلغ)
  final Widget? screen;

  /// بتنادى لما الورقة تخلص طلوع
  final VoidCallback? onPrinted;

  @override
  State<ReceiptPrinter> createState() => _ReceiptPrinterState();
}

class _ReceiptPrinterState extends State<ReceiptPrinter>
    with SingleTickerProviderStateMixin {
  late final AnimationController _feed = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1750),
  );

  // الطباعة "متقطّعة": كل زوج = حركة ثم وقفة قصيرة.
  // القيمة = قديش طالع من الورقة (0 = ولا إشي، 1 = كلها).
  static const _stops = [
    0.0, 0.09, 0.09, 0.19, 0.19, 0.30, 0.30, 0.42, 0.42, 0.55, //
    0.55, 0.68, 0.68, 0.80, 0.80, 0.90, 0.90, 0.97, 0.97, 1.0,
  ];
  static const _times = [
    0.0, 0.075, 0.105, 0.18, 0.21, 0.285, 0.315, 0.39, 0.42, 0.495, //
    0.525, 0.6, 0.63, 0.705, 0.735, 0.81, 0.84, 0.915, 0.945, 1.0,
  ];

  double _stepped(double t) {
    for (var i = 1; i < _times.length; i++) {
      if (t <= _times[i]) {
        final span = _times[i] - _times[i - 1];
        final local = span == 0 ? 1.0 : (t - _times[i - 1]) / span;
        return _stops[i - 1] + (_stops[i] - _stops[i - 1]) * local;
      }
    }
    return 1;
  }

  @override
  void initState() {
    super.initState();
    if (widget.stage == ReceiptStage.complete) _feed.value = 1;
    // لو البيانات كانت جاهزة من أول لحظة ← ابدأ الطباعة بعد أول رسمة
    if (widget.stage == ReceiptStage.printing) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _print();
      });
    }
  }

  void _print() {
    // اللي مفعّل "تقليل الحركة" بجهازه ← الورقة بتظهر فوراً
    if (MediaQuery.of(context).disableAnimations) {
      _feed.value = 1;
      widget.onPrinted?.call();
    } else {
      _feed.forward(from: 0).whenComplete(() {
        if (mounted) widget.onPrinted?.call();
      });
    }
  }

  @override
  void didUpdateWidget(ReceiptPrinter old) {
    super.didUpdateWidget(old);
    if (widget.stage == ReceiptStage.printing &&
        old.stage != ReceiptStage.printing) {
      _print();
    }
  }

  @override
  void dispose() {
    _feed.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'طابعة الإيصال',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _Machine(stage: widget.stage, screen: widget.screen),
          // الورقة بتطلع من تحت الشق (فوقها بـ 14 بكسل عشان تبيّن طالعة منه)
          Transform.translate(
            offset: const Offset(0, -14),
            child: FractionallySizedBox(
              widthFactor: 0.86,
              child: Stack(
                children: [
                  AnimatedBuilder(
                    animation: _feed,
                    builder: (context, child) {
                      final shown = _stepped(_feed.value);
                      // Align + heightFactor = بنعرض "الجزء الطالع" بس من الورقة
                      return ClipRect(
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          heightFactor: shown,
                          child: child,
                        ),
                      );
                    },
                    child: Padding(
                      // مساحة صغيرة للظل تحت الورقة
                      padding: const EdgeInsets.only(bottom: 14),
                      child: _Paper(child: widget.paper),
                    ),
                  ),
                  // ظل الشق فوق الورقة ← كأنها طالعة من جوّا الآلة
                  if (widget.stage != ReceiptStage.processing)
                    Positioned(
                      left: 0,
                      right: 0,
                      top: 0,
                      height: 10,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              AppColors.ink.withValues(alpha: 0.35),
                              AppColors.ink.withValues(alpha: 0),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// جسم الآلة: لوحة الحالة + الشاشة + الشق
class _Machine extends StatelessWidget {
  const _Machine({required this.stage, required this.screen});

  final ReceiptStage stage;
  final Widget? screen;

  static const _body = Color(0xFF173834);
  static const _panel = Color(0xFF0A1F1D);

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: _body,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.ink),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF1E443F), _body],
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.ink.withValues(alpha: 0.35),
            blurRadius: 36,
            spreadRadius: -12,
            offset: const Offset(0, 20),
          ),
          BoxShadow(
            color: AppColors.ink.withValues(alpha: 0.15),
            blurRadius: 14,
            spreadRadius: -6,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 32),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: 40,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: _Status(stage: stage)),
                      const Text(
                        'سوق',
                        style: TextStyle(
                          color: AppColors.inkSoft,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: _panel,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: Colors.black.withValues(alpha: 0.4),
                  ),
                  gradient: RadialGradient(
                    radius: 1.4,
                    colors: [const Color(0xFF0F2926), _panel],
                  ),
                ),
                child: DefaultTextStyle.merge(
                  style: const TextStyle(color: Colors.white),
                  child: screen ?? const SizedBox(height: 40),
                ),
              ),
            ],
          ),
          // الشق اللي بتطلع منه الورقة
          Positioned(
            left: 12,
            right: 12,
            bottom: -20,
            height: 8,
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xFF050F0E),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// أيقونة + نص الحالة، بيتبدّلوا بنعومة مع كل مرحلة
class _Status extends StatelessWidget {
  const _Status({required this.stage});

  final ReceiptStage stage;

  static const _labels = {
    ReceiptStage.processing: 'جارٍ تأكيد الدفع',
    ReceiptStage.printing: 'جارٍ طباعة الإيصال',
    ReceiptStage.complete: 'اكتمل الطلب',
  };

  @override
  Widget build(BuildContext context) {
    final done = stage == ReceiptStage.complete;
    return Semantics(
      liveRegion: true,
      child: Row(
        children: [
          SizedBox(
            width: 18,
            height: 18,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 160),
              transitionBuilder:
                  (child, a) => FadeTransition(
                    opacity: a,
                    child: ScaleTransition(
                      scale: Tween(begin: 0.94, end: 1.0).animate(a),
                      child: child,
                    ),
                  ),
              child:
                  done
                      ? const Icon(
                        Icons.check_circle_rounded,
                        key: ValueKey('done'),
                        size: 18,
                        color: Color(0xFF5FD3BF),
                      )
                      : const Padding(
                        key: ValueKey('working'),
                        padding: EdgeInsets.all(2),
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.inkSoft,
                        ),
                      ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              layoutBuilder:
                  (current, previous) => Stack(
                    alignment: AlignmentDirectional.centerStart,
                    children: [...previous, if (current != null) current],
                  ),
              transitionBuilder:
                  (child, a) => FadeTransition(
                    opacity: a,
                    child: SlideTransition(
                      position: Tween(
                        begin: const Offset(0, 0.3),
                        end: Offset.zero,
                      ).animate(a),
                      child: child,
                    ),
                  ),
              child: Text(
                _labels[stage]!,
                key: ValueKey(stage),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.inkSoft,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// ورقة الإيصال: لون ورق حراري + حافة مسنّنة تحت
class _Paper extends StatelessWidget {
  const _Paper({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return PhysicalShape(
      clipper: const _ZigZagClipper(),
      color: const Color(0xFFFBFAF6),
      elevation: 6,
      shadowColor: AppColors.ink.withValues(alpha: 0.4),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 26, 22, 30),
        child: child,
      ),
    );
  }
}

class _ZigZagClipper extends CustomClipper<Path> {
  const _ZigZagClipper();

  static const _teeth = 32;
  static const _depth = 5.0;

  @override
  Path getClip(Size size) {
    final path =
        Path()
          ..moveTo(0, 0)
          ..lineTo(size.width, 0)
          ..lineTo(size.width, size.height - _depth);
    final step = size.width / (_teeth * 2);
    for (var i = 1; i <= _teeth * 2; i++) {
      final x = size.width - i * step;
      final y = i.isOdd ? size.height : size.height - _depth;
      path.lineTo(math.max(0, x), y);
    }
    return path..close();
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

/// خط متقطّع (- - - -) زي فواصل الإيصالات
class DashedDivider extends StatelessWidget {
  const DashedDivider({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: SizedBox(
        height: 1,
        width: double.infinity,
        child: CustomPaint(painter: _DashPainter()),
      ),
    );
  }
}

class _DashPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint =
        Paint()
          ..color = AppColors.ink.withValues(alpha: 0.35)
          ..strokeWidth = 1;
    for (double x = 0; x < size.width; x += 7) {
      canvas.drawLine(
        Offset(x, 0),
        Offset(math.min(x + 3.5, size.width), 0),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// باركود شكلي (مش حقيقي) — مبني من رقم الطلب عشان يضل نفسه كل مرة
class ReceiptBarcode extends StatelessWidget {
  const ReceiptBarcode({super.key, required this.seed});

  final int seed;

  @override
  Widget build(BuildContext context) {
    final rnd = math.Random(seed);
    return SizedBox(
      height: 40,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < 42; i++)
            Container(
              width: [1.0, 1.0, 2.0, 3.0][rnd.nextInt(4)],
              margin: EdgeInsets.only(right: [1.0, 2.0][rnd.nextInt(2)]),
              color: AppColors.ink,
            ),
        ],
      ),
    );
  }
}
