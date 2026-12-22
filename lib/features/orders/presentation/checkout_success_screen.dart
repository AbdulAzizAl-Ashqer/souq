import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/money.dart';
import '../../cart/application/cart_controller.dart';
import '../../products/application/products_providers.dart';
import '../application/orders_providers.dart';
import '../data/orders_repository.dart';
import '../domain/order.dart';
import 'widgets/receipt_printer.dart';

// ============================================================
// صفحة الرجوع من Stripe.
// مجرد وصولنا لهون ما بيعني إنه الدفع تم! أي حدا بيقدر يكتب
// الرابط بإيده. عشان هيك منسأل السيرفر، والسيرفر بيسأل Stripe.
//
// طابعة الإيصال:
// عم نتأكد ← الآلة "بتشتغل"
// الدفع تأكد + وصلت تفاصيل الطلب ← الإيصال بيطلع سطر سطر
// خلصت الطباعة ← علامة صح + الأزرار بتظهر
// ============================================================

enum _Phase { checking, paid, pending, failed }

class CheckoutSuccessScreen extends ConsumerStatefulWidget {
  const CheckoutSuccessScreen({super.key, required this.orderId});

  final int orderId;

  @override
  ConsumerState<CheckoutSuccessScreen> createState() =>
      _CheckoutSuccessScreenState();
}

class _CheckoutSuccessScreenState extends ConsumerState<CheckoutSuccessScreen> {
  _Phase _phase = _Phase.checking;
  String? _error;
  bool _printed = false;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    setState(() => _phase = _Phase.checking);
    final repo = ref.read(ordersRepositoryProvider);
    try {
      // Stripe أحياناً بياخد ثانية ليأكّد ← منجرّب كم مرة
      for (var attempt = 0; attempt < 5; attempt++) {
        final status = await repo.confirm(widget.orderId);
        if (!mounted) return;
        if (status != OrderStatus.pending) {
          _onPaid();
          return;
        }
        await Future<void>.delayed(const Duration(milliseconds: 1500));
      }
      if (mounted) setState(() => _phase = _Phase.pending);
    } on OrderException catch (e) {
      if (mounted) {
        setState(() {
          _phase = _Phase.failed;
          _error = e.message;
        });
      }
    }
  }

  void _onPaid() {
    ref.read(cartProvider.notifier).clear();
    // المخزون والطلبات تغيّروا ← خلّي الشاشات تجيب نسخة جديدة
    ref.invalidate(myOrdersProvider);
    ref.invalidate(productsProvider);
    ref.invalidate(orderProvider(widget.orderId));
    setState(() => _phase = _Phase.paid);
  }

  @override
  Widget build(BuildContext context) {
    final failed = _phase == _Phase.pending || _phase == _Phase.failed;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 32, 24, 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 380),
              child: AnimatedSwitcher(
                duration: AppMotion.slow,
                switchInCurve: AppMotion.curve,
                child:
                    failed
                        ? _Retry(
                          key: ValueKey(_phase),
                          title:
                              _phase == _Phase.pending
                                  ? 'لم يصلنا تأكيد الدفع بعد'
                                  : 'تعذّر التحقق من الدفع',
                          message:
                              _phase == _Phase.pending
                                  ? 'إذا أتممت الدفع، سيظهر طلبك كمدفوع خلال لحظات.'
                                  : _error ?? '',
                          onRetry: _check,
                        )
                        : _printerView(),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _printerView() {
    // تفاصيل الطلب للإيصال — منبلّش نطبع بس لما توصل
    final order =
        _phase == _Phase.paid
            ? ref.watch(orderProvider(widget.orderId)).value
            : null;

    final stage =
        order == null
            ? ReceiptStage.processing
            : _printed
            ? ReceiptStage.complete
            : ReceiptStage.printing;

    return Column(
      key: const ValueKey('printer'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ReceiptPrinter(
          stage: stage,
          onPrinted: () => setState(() => _printed = true),
          screen: _MachineScreen(order: order),
          paper:
              order == null
                  ? const SizedBox(height: 320)
                  : _Receipt(order: order),
        ),
        // الأزرار بتظهر بعد ما تخلص الطباعة
        AnimatedSize(
          duration: AppMotion.medium,
          curve: AppMotion.curve,
          child:
              _printed
                  ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                          const SizedBox(height: 12),
                          FilledButton(
                            onPressed:
                                () => context.go('/orders/${widget.orderId}'),
                            child: const Text('تتبّع الطلب'),
                          ),
                          const SizedBox(height: 4),
                          TextButton(
                            onPressed: () => context.go('/'),
                            child: const Text('متابعة التسوّق'),
                          ),
                        ]
                        .animate(interval: 70.ms)
                        .fadeIn(duration: 300.ms)
                        .slideY(begin: 0.3, end: 0, curve: AppMotion.curve),
                  )
                  : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}

/// شاشة الآلة: المبلغ (أو "..." لحد ما يتأكد الدفع)
class _MachineScreen extends StatelessWidget {
  const _MachineScreen({required this.order});

  final Order? order;

  @override
  Widget build(BuildContext context) {
    final mono = GoogleFonts.ibmPlexMono();
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'المبلغ',
                style: TextStyle(fontSize: 11, color: AppColors.inkSoft),
              ),
              const SizedBox(height: 4),
              AnimatedSwitcher(
                duration: AppMotion.medium,
                child: Text(
                  order == null ? '- - . - -' : formatPrice(order!.totalCents),
                  key: ValueKey(order?.totalCents),
                  textDirection: TextDirection.ltr,
                  style: mono.copyWith(
                    fontSize: 26,
                    fontWeight: FontWeight.w600,
                    color: AppColors.saffron,
                    letterSpacing: 1,
                  ),
                ),
              ),
            ],
          ),
        ),
        Text(
          order == null ? '' : '#${order!.id}',
          textDirection: TextDirection.ltr,
          style: mono.copyWith(fontSize: 13, color: AppColors.inkSoft),
        ),
      ],
    );
  }
}

/// محتوى ورقة الإيصال
class _Receipt extends StatelessWidget {
  const _Receipt({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final mono = GoogleFonts.ibmPlexMono(
      fontSize: 13,
      color: AppColors.ink,
      fontWeight: FontWeight.w500,
    );
    const label = TextStyle(fontSize: 13, color: AppColors.ink);
    const muted = TextStyle(fontSize: 12, color: AppColors.muted);

    // التاريخ بأرقام بس: 2026/12/06  21:41
    final d = order.paidAt ?? order.createdAt;
    String two(int n) => n.toString().padLeft(2, '0');
    final date =
        '${d.year}/${two(d.month)}/${two(d.day)}  ${two(d.hour)}:${two(d.minute)}';

    // text = نص عربي (خط التطبيق) بدل أرقام بخط الآلة الكاتبة
    Widget row(String k, String v, {bool bold = false, bool text = false}) =>
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(
            children: [
              Text(
                k,
                style: label.copyWith(
                  fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
                  fontSize: bold ? 15 : 13,
                ),
              ),
              const Spacer(),
              text
                  ? Text(v, style: label.copyWith(fontWeight: FontWeight.w600))
                  : Text(
                    v,
                    textDirection: TextDirection.ltr,
                    style: mono.copyWith(
                      fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
                      fontSize: bold ? 16 : 13,
                    ),
                  ),
            ],
          ),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'سوق',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
        ),
        const Text('إيصال دفع', textAlign: TextAlign.center, style: muted),
        const DashedDivider(),
        row('رقم الطلب', '#${order.id}'),
        row('التاريخ', date),
        const DashedDivider(),
        for (final item in order.items)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.product.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: label.copyWith(fontWeight: FontWeight.w600),
                ),
                Row(
                  children: [
                    Text(
                      '${item.quantity} × ${formatPrice(item.unitPriceCents)}',
                      textDirection: TextDirection.ltr,
                      style: mono.copyWith(
                        color: AppColors.muted,
                        fontSize: 12,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      formatPrice(item.totalCents),
                      textDirection: TextDirection.ltr,
                      style: mono,
                    ),
                  ],
                ),
              ],
            ),
          ),
        const DashedDivider(),
        row('المجموع الفرعي', formatPrice(order.subtotalCents)),
        order.shippingCents == 0
            ? row('الشحن', 'مجاني', text: true)
            : row('الشحن', formatPrice(order.shippingCents)),
        const SizedBox(height: 4),
        row('الإجمالي', formatPrice(order.totalCents), bold: true),
        const DashedDivider(),
        row('طريقة الدفع', 'بطاقة', text: true),
        row('الحالة', 'مدفوع', text: true),
        const SizedBox(height: 16),
        ReceiptBarcode(seed: order.id),
        const SizedBox(height: 10),
        const Text(
          'شكراً لتسوّقك من سوق',
          textAlign: TextAlign.center,
          style: muted,
        ),
      ],
    );
  }
}

class _Retry extends StatelessWidget {
  const _Retry({
    super.key,
    required this.title,
    required this.message,
    required this.onRetry,
  });

  final String title;
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Icon(
          Icons.hourglass_empty_rounded,
          size: 48,
          color: AppColors.muted,
        ),
        const SizedBox(height: 16),
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.muted, height: 1.7),
        ),
        const SizedBox(height: 24),
        FilledButton(onPressed: onRetry, child: const Text('تحقّق مرة أخرى')),
        const SizedBox(height: 8),
        TextButton(
          onPressed: () => context.go('/orders'),
          child: const Text('الذهاب إلى طلباتي'),
        ),
      ],
    );
  }
}
